import 'dart:async';
import 'dart:io';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/drive_telemetry_analyzer.dart';
// Gene - Dec, 23, 2026: surface friendly errors for GPX export failures
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/core/utils/speed_color_ramp.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/kpi_card.dart';
// Gene - Dec, 6, 2026: import NeuSurface for sunken map bezel and neumorphic buttons
import 'package:vaya/core/widgets/neu_surface.dart';
// Gene - Dec, 6, 2026: import VayaMapTileLayer for pure OpenStreetMap replay tiles
import 'package:vaya/core/widgets/vaya_map_tile_layer.dart';
import 'package:vaya/core/widgets/status_badge.dart';
// Gene - Dec, 24, 2026: resolve private drive photos with Supabase auth headers
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/data/remote/supabase_media_helper.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
import 'package:vaya/data/services/media_service.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/drives/providers/drives_providers.dart';
import 'package:vaya/features/drives/widgets/speed_zones_bar.dart';
import 'package:vaya/features/drives/widgets/telemetry_chart.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';

class DriveDetailScreen extends ConsumerStatefulWidget {
  const DriveDetailScreen({super.key, required this.driveId});

  final String driveId;

  @override
  ConsumerState<DriveDetailScreen> createState() => _DriveDetailScreenState();
}

class _DriveDetailScreenState extends ConsumerState<DriveDetailScreen> {
  final MapController _mapController = MapController();
  Timer? _replayTimer;
  int? _scrubIndex;
  bool _replaying = false;
  bool _exportingGpx = false;

  @override
  void dispose() {
    _replayTimer?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _toggleReplay(List<TelemetrySample> samples) {
    if (samples.length < 2) return;
    if (_replaying) {
      _replayTimer?.cancel();
      _replayTimer = null;
      setState(() => _replaying = false);
      return;
    }

    var idx = (_scrubIndex == null || _scrubIndex! >= samples.length - 1)
        ? 0
        : _scrubIndex!;
    setState(() {
      _replaying = true;
      _scrubIndex = idx;
    });

    _replayTimer = Timer.periodic(const Duration(milliseconds: 120), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      idx++;
      if (idx >= samples.length) {
        timer.cancel();
        _replayTimer = null;
        setState(() => _replaying = false);
        return;
      }
      setState(() => _scrubIndex = idx);
    });
  }

  void _fitRoute(List<LatLng> points) {
    if (points.length < 2) return;
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(36),
          maxZoom: 16.0,
        ),
      );
    } catch (_) {}
  }

  // Gene - Dec, 25, 2026: enforce 20-photo cap, catch permission errors, and sync photo removals
  static const int _maxDrivePhotos = 20;

  Future<void> _addPhoto(DriveRecord drive, ImageSource source) async {
    final totalExisting =
        {...drive.photoPaths.map(p.basename), ...drive.photoUrls.map((u) => p.basename(Uri.tryParse(u)?.path ?? u))}.length;
    if (totalExisting >= _maxDrivePhotos) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You can attach up to 20 photos per drive.'),
          ),
        );
      }
      return;
    }
    try {
      final path = await ref.read(mediaServiceProvider).pickAndPersistImage(
            source: source,
            folder: 'drives',
          );
      if (path == null) return;
      await ref.read(driveRepositoryProvider).updateMetadata(
            drive,
            title: drive.title,
            notes: drive.notes,
            visibility: drive.visibility,
            photoPaths: [...drive.photoPaths, path],
          );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    }
  }

  Future<void> _removeLocalPhoto(DriveRecord drive, String path) async {
    final removedName = p.basename(path);
    final nextPaths = drive.photoPaths.where((item) => item != path).toList();
    final nextUrls = drive.photoUrls.where((u) {
      final name = p.basename(Uri.tryParse(u)?.path ?? u);
      return name != removedName;
    }).toList();
    await ref.read(driveRepositoryProvider).updateMetadata(
          drive,
          title: drive.title,
          notes: drive.notes,
          visibility: drive.visibility,
          photoPaths: nextPaths,
          photoUrls: nextUrls,
        );
    await MediaService.deleteLocalFile(path);
  }

  Future<void> _removeRemotePhoto(DriveRecord drive, String url) async {
    final removedName = p.basename(Uri.tryParse(url)?.path ?? url);
    final nextUrls = drive.photoUrls.where((u) => u != url).toList();
    final nextPaths = drive.photoPaths
        .where((item) => p.basename(item) != removedName)
        .toList();
    await ref.read(driveRepositoryProvider).updateMetadata(
          drive,
          title: drive.title,
          notes: drive.notes,
          visibility: drive.visibility,
          photoPaths: nextPaths,
          photoUrls: nextUrls,
        );
  }

  void _previewPhoto({String? filePath, String? imageUrl}) {
    // Gene - Dec, 24, 2026: resolve private bucket paths before rendering preview
    final resolvedRemote = (filePath == null && imageUrl != null)
        ? SupabaseMediaHelper.resolveForClient(
            bucket: 'drive-photos',
            rawRef: imageUrl,
            client: ref.read(supabaseClientProvider),
          )
        : null;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              child: filePath != null
                  ? Image.file(
                      File(filePath),
                      fit: BoxFit.contain,
                      semanticLabel: 'Full-screen drive photo',
                    )
                  : (resolvedRemote != null
                      ? Image.network(
                          resolvedRemote.url,
                          headers: resolvedRemote.headers,
                          fit: BoxFit.contain,
                          semanticLabel: 'Full-screen synced drive photo',
                          errorBuilder: (_, _, _) => Center(
                            child: Semantics(
                              label: 'Could not load photo',
                              child: const Icon(
                                Icons.broken_image_outlined,
                                color: Colors.white70,
                                size: 48,
                              ),
                            ),
                          ),
                        )
                      : Center(
                          child: Semantics(
                            label: 'Sign in required to view private photo',
                            child: const Icon(
                              Icons.lock_outline_rounded,
                              color: Colors.white70,
                              size: 48,
                            ),
                          ),
                        )),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Close photo preview',
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Rect _shareOrigin(BuildContext originContext) {
    final box = originContext.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      return box.localToGlobal(Offset.zero) & box.size;
    }
    return const Rect.fromLTWH(0, 0, 1, 1);
  }

  Future<void> _exportGpx(DriveRecord drive, BuildContext originContext) async {
    final shareOrigin = _shareOrigin(originContext);
    setState(() => _exportingGpx = true);
    try {
      final rawPoints =
          await ref.read(driveRepositoryProvider).getRawPoints(drive.id);
      final gpx = GeoMath.exportDriveToGpx(drive, rawPoints);
      final dir = await getTemporaryDirectory();
      final safeName = drive.title
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final file = File(p.join(
        dir.path,
        '${safeName.isEmpty ? 'vaya_drive' : safeName}.gpx',
      ));
      await file.writeAsString(gpx);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/gpx+xml')],
          text: '${drive.title} — Vaya GPX Telemetry',
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingGpx = false);
    }
  }

  Future<void> _editMetadata(
    DriveRecord drive,
    List<VehicleWithStats> garage,
  ) async {
    final titleCtrl = TextEditingController(text: drive.title);
    final notesCtrl = TextEditingController(text: drive.notes ?? '');
    var visibility = drive.visibility;
    var mode = drive.mode;
    String? vehicleId = drive.vehicleId;

    bool? saved;
    try {
      saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Edit Drive'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: titleCtrl,
                    maxLength: 120,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    maxLength: 2000,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<DriveMode>(
                    initialValue: mode,
                    decoration: const InputDecoration(labelText: 'Drive Mode'),
                    items: [
                      for (final m in DriveMode.values)
                        DropdownMenuItem(value: m, child: Text(m.label)),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => mode = v);
                    },
                  ),
                  if (garage.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: garage.any((g) => g.vehicle.id == vehicleId)
                          ? vehicleId
                          : null,
                      decoration: const InputDecoration(labelText: 'Vehicle'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('None'),
                        ),
                        for (final g in garage)
                          DropdownMenuItem<String?>(
                            value: g.vehicle.id,
                            child: Text(g.vehicle.displayName),
                          ),
                      ],
                      onChanged: (v) => setDialogState(() => vehicleId = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SegmentedButton<DriveVisibility>(
                    segments: const [
                      ButtonSegment(
                        value: DriveVisibility.private,
                        label: Text('Private'),
                      ),
                      ButtonSegment(
                        value: DriveVisibility.unlisted,
                        label: Text('Unlisted'),
                      ),
                      ButtonSegment(
                        value: DriveVisibility.public,
                        label: Text('Public'),
                      ),
                    ],
                    selected: {visibility},
                    onSelectionChanged: (set) =>
                        setDialogState(() => visibility = set.first),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );

      if (saved == true) {
        await ref.read(driveRepositoryProvider).updateMetadata(
              drive,
              title: titleCtrl.text.trim().isEmpty
                  ? drive.title
                  : titleCtrl.text,
              notes: notesCtrl.text,
              visibility: visibility,
              mode: mode,
              vehicleId: vehicleId,
              updateVehicleId: true,
            );
      }
    } finally {
      titleCtrl.dispose();
      notesCtrl.dispose();
    }
  }

  Future<void> _deleteDrive(DriveRecord drive) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete drive?'),
        content: const Text('This removes the drive from your history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await ref.read(driveRepositoryProvider).deleteDrive(drive.id);
    if (mounted) context.go('/drives');
  }

  @override
  Widget build(BuildContext context) {
    final driveAsync = ref.watch(driveDetailProvider(widget.driveId));
    final settings = ref.watch(appSettingsProvider);
    final tileProvider = ref.watch(mapTileProviderProvider);
    final garage = ref.watch(garageVehiclesProvider).value ?? const [];

    return driveAsync.when(
      loading: () => Scaffold(
        body: Center(
          child: Semantics(
            label: 'Loading drive details',
            child: const CircularProgressIndicator(),
          ),
        ),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                ErrorMapper.friendlyMessage(err),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
      data: (drive) {
        if (drive == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Drive not found')),
          );
        }

        final vehicle = garage.cast<VehicleWithStats?>().firstWhere(
              (v) => v?.vehicle.id == drive.vehicleId,
              orElse: () => null,
            );
        final unit = settings.unitSystem;
        final scheme = Theme.of(context).colorScheme;
        final semantic = VayaSemanticColors.of(context);
        final samples = drive.telemetrySamples;
        final polylines =
            SpeedColorRamp.buildColoredPolylines(samples, strokeWidth: 5.0);
        final peakSample = samples.isEmpty
            ? null
            : samples.reduce((a, b) => a.speedMps >= b.speedMps ? a : b);
        final scrubSample = _scrubIndex != null &&
                _scrubIndex! >= 0 &&
                _scrubIndex! < samples.length
            ? samples[_scrubIndex!]
            : null;

        final points = [for (final s in samples) LatLng(s.lat, s.lng)];
        final hasBounds = points.length >= 2;

        return Scaffold(
          appBar: AppBar(
            title: Text(drive.title),
            actions: [
              IconButton(
                tooltip: 'Share Brag Card',
                onPressed: () => context.push('/drives/${drive.id}/share'),
                icon: const Icon(Icons.ios_share_rounded),
              ),
              Builder(
                builder: (menuCtx) => PopupMenuButton<String>(
                  tooltip: 'Drive options',
                  onSelected: (value) {
                    if (value == 'gpx') _exportGpx(drive, menuCtx);
                    if (value == 'edit') _editMetadata(drive, garage);
                    if (value == 'delete') _deleteDrive(drive);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'gpx', child: Text('Export GPX')),
                    PopupMenuItem(value: 'edit', child: Text('Edit Details')),
                    PopupMenuItem(value: 'delete', child: Text('Delete Drive')),
                  ],
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Gene - Dec, 6, 2026: frame replay map in raised neumorphic bezel
              NeuSurface(
                style: NeuStyle.raised,
                borderRadius: 20,
                padding: const EdgeInsets.all(6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: SizedBox(
                    height: 244,
                    child: Stack(
                      children: [
                        Semantics(
                          label:
                              'Route replay map for ${drive.title}, ${UnitsFormatter.formatDistance(drive.distanceMeters, unit)}',
                          child: ExcludeSemantics(
                            child: FlutterMap(
                              mapController: _mapController,
                              options: MapOptions(
                                initialCenter: points.isNotEmpty
                                    ? points.first
                                    : const LatLng(34.2368, -118.1765),
                                initialZoom: 13.5,
                                initialCameraFit: hasBounds
                                    ? CameraFit.bounds(
                                        bounds: LatLngBounds.fromPoints(points),
                                        padding: const EdgeInsets.all(36),
                                        maxZoom: 16.0,
                                      )
                                    : null,
                              ),
                              children: [
                                VayaMapTileLayer(
                                  style: settings.mapTileStyle,
                                  tileProvider: tileProvider,
                                ),
                                if (polylines.isNotEmpty)
                                  PolylineLayer(polylines: polylines),
                                if (samples.isNotEmpty)
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point: LatLng(
                                          samples.first.lat,
                                          samples.first.lng,
                                        ),
                                        width: 18,
                                        height: 18,
                                        child: _MapPin(
                                          color: VayaColors.success,
                                        ),
                                      ),
                                      Marker(
                                        point: LatLng(
                                          samples.last.lat,
                                          samples.last.lng,
                                        ),
                                        width: 18,
                                        height: 18,
                                        child: _MapPin(
                                          color: VayaColors.electricEmerald,
                                        ),
                                      ),
                                      if (peakSample != null)
                                        Marker(
                                          point: LatLng(
                                            peakSample.lat,
                                            peakSample.lng,
                                          ),
                                          width: 26,
                                          height: 26,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: VayaColors.speedPeak,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 2,
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.bolt_rounded,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      if (scrubSample != null)
                                        Marker(
                                          point: LatLng(
                                            scrubSample.lat,
                                            scrubSample.lng,
                                          ),
                                          width: 22,
                                          height: 22,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: VayaColors.electricCobalt,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (hasBounds)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Gene - Dec, 23, 2026: keep full 48dp hit targets on map overlay buttons
                                IconButton.filledTonal(
                                  tooltip: _replaying
                                      ? 'Pause replay'
                                      : 'Replay route',
                                  onPressed: () => _toggleReplay(samples),
                                  icon: Icon(
                                    _replaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IconButton.filledTonal(
                                  tooltip: 'Fit route',
                                  onPressed: () => _fitRoute(points),
                                  icon: const Icon(
                                    Icons.fit_screen_rounded,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: VayaMapAttribution(style: settings.mapTileStyle),
                        ),
                      ],
                    ),
                  ),
              ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(
                    label: drive.mode.label,
                    // Gene - Dec, 6, 2026: replace racingOrange with electricEmerald
                    // color: VayaColors.racingOrange,
                    color: VayaColors.electricEmerald,
                    icon: drive.mode.icon,
                  ),
                  if (vehicle != null)
                    StatusBadge(
                      label: vehicle.vehicle.displayName,
                      color: scheme.secondary,
                      icon: vehicle.vehicle.type.icon,
                    ),
                  StatusBadge(
                    label: drive.visibility.label,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                DateFormat('EEEE, MMM d, y • h:mm a')
                    .format(drive.startedAt.toLocal()),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (drive.notes != null && drive.notes!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(drive.notes!),
              ],
              const SizedBox(height: 14),
              // Gene - Dec, 6, 2026: use tactile NeuButton for Brag Card CTA
              NeuButton(
                onPressed: () => context.push('/drives/${drive.id}/share'),
                icon: Icons.auto_awesome_mosaic_rounded,
                label: 'Create & Share Brag Card',
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      label: 'Top Speed',
                      value: UnitsFormatter.formatSpeed(
                        drive.maxSpeedMps,
                        unit,
                        includeUnit: false,
                      ),
                      unit: UnitsFormatter.speedUnit(unit),
                      icon: Icons.bolt_rounded,
                      // Gene - Dec, 23, 2026: use light-safe semantic accents on drive detail KPIs
                      // accentColor: VayaColors.speedPeak,
                      accentColor: semantic.peak,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiCard(
                      label: 'Avg Speed',
                      value: UnitsFormatter.formatSpeed(
                        drive.avgSpeedMps,
                        unit,
                        includeUnit: false,
                      ),
                      unit: UnitsFormatter.speedUnit(unit),
                      icon: Icons.speed_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      label: 'Distance',
                      value: UnitsFormatter.formatDistance(
                        drive.distanceMeters,
                        unit,
                        includeUnit: false,
                      ),
                      unit: UnitsFormatter.distanceUnit(unit),
                      icon: Icons.straighten_rounded,
                      accentColor: scheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiCard(
                      label: 'Moving Time',
                      value: UnitsFormatter.formatDuration(
                        drive.movingDurationSec > 0
                            ? drive.movingDurationSec
                            : drive.durationSec,
                      ),
                      icon: Icons.timer_rounded,
                      // accentColor: VayaColors.success,
                      accentColor: semantic.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      label: 'Elev Gain',
                      value: UnitsFormatter.formatAltitude(
                        drive.elevationGainM,
                        unit,
                        includeUnit: false,
                      ),
                      unit: UnitsFormatter.altitudeUnit(unit),
                      icon: Icons.terrain_rounded,
                      // accentColor: VayaColors.warning,
                      accentColor: semantic.warning,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: KpiCard(
                      label: 'Max Altitude',
                      value: UnitsFormatter.formatAltitude(
                        drive.maxAltitudeM,
                        unit,
                        includeUnit: false,
                      ),
                      unit: UnitsFormatter.altitudeUnit(unit),
                      icon: Icons.landscape_rounded,
                    ),
                  ),
                ],
              ),
              if (drive.durationSec > drive.movingDurationSec &&
                  drive.movingDurationSec > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'Total ${UnitsFormatter.formatDuration(drive.durationSec)} • Stopped ${UnitsFormatter.formatDuration(drive.durationSec - drive.movingDurationSec)}',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 14),
              // Gene - Dec, 20, 2026: performance launches, G-forces, smoothness, and splits
              _DriveAnalyticsSection(
                drive: drive,
                unit: unit,
              ),
              const SizedBox(height: 14),
              // Gene - Dec, 25, 2026: pass active unit to SpeedZonesBar and support removing synced remote photos
              SpeedZonesBar(samples: samples, unit: unit),
              const SizedBox(height: 14),
              TelemetryChart(
                samples: samples,
                unit: unit,
                scrubIndex: _scrubIndex,
                onScrubIndex: (idx) => setState(() => _scrubIndex = idx),
              ),
              const SizedBox(height: 14),
              // Gene - Dec, 20, 2026: drive photo gallery with camera, gallery, preview, and delete
              _DrivePhotosSection(
                drive: drive,
                onAddCamera: () => _addPhoto(drive, ImageSource.camera),
                onAddGallery: () => _addPhoto(drive, ImageSource.gallery),
                onRemoveLocal: (path) => _removeLocalPhoto(drive, path),
                onRemoveRemote: (url) => _removeRemotePhoto(drive, url),
                onPreviewFile: (path) => _previewPhoto(filePath: path),
                onPreviewUrl: (url) => _previewPhoto(imageUrl: url),
              ),
              const SizedBox(height: 14),
              Builder(
                builder: (btnCtx) => OutlinedButton.icon(
                  onPressed:
                      _exportingGpx ? null : () => _exportGpx(drive, btnCtx),
                  icon: const Icon(Icons.download_rounded),
                  label:
                      Text(_exportingGpx ? 'Exporting...' : 'Export GPX File'),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
      ),
    );
  }
}

class _DriveAnalyticsSection extends ConsumerWidget {
  const _DriveAnalyticsSection({
    required this.drive,
    required this.unit,
  });

  final DriveRecord drive;
  final UnitSystem unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rawPoints =
        ref.watch(driveRawPointsProvider(drive.id)).value ?? const [];
    final analytics = DriveTelemetryAnalyzer.analyze(
      rawPoints: rawPoints,
      fallbackSamples: drive.telemetrySamples,
      unit: unit,
    );
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) >= 1.4;
    final sprint = unit == UnitSystem.metric
        ? analytics.zeroToHundredKmh
        : analytics.zeroToSixtyMph;
    final splitUnit = UnitsFormatter.distanceUnit(unit);

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Performance & Dynamics',
                style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              StatusBadge(
                label: 'Smooth ${analytics.smoothnessScore}/100',
                color: analytics.smoothnessScore >= 80
                    ? VayaColors.success
                    : analytics.smoothnessScore >= 55
                        ? VayaColors.warning
                        : VayaColors.error,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Gene - Dec, 23, 2026: wrap analytics into 2x2 on large text scales and use light-safe accents
          if (isLargeText) ...[
            Row(
              children: [
                _AnalyticsCell(
                  label: unit == UnitSystem.metric ? '0-100 KM/H' : '0-60 MPH',
                  value: sprint != null
                      ? '${sprint.durationSec.toStringAsFixed(1)}s'
                      : '--',
                  accent: semantic.emerald,
                ),
                _AnalyticsCell(
                  label: '1/4 MILE',
                  value: analytics.quarterMile != null
                      ? '${analytics.quarterMile!.durationSec.toStringAsFixed(1)}s'
                      : '--',
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _AnalyticsCell(
                  label: 'PEAK ACCEL',
                  value: UnitsFormatter.formatGForce(analytics.maxAccelG),
                  accent: semantic.cobalt,
                ),
                _AnalyticsCell(
                  label: 'PEAK BRAKE',
                  value: UnitsFormatter.formatGForce(analytics.maxBrakingG),
                  accent: semantic.peak,
                ),
              ],
            ),
          ] else
            Row(
              children: [
                _AnalyticsCell(
                  label: unit == UnitSystem.metric ? '0-100 KM/H' : '0-60 MPH',
                  value: sprint != null
                      ? '${sprint.durationSec.toStringAsFixed(1)}s'
                      : '--',
                  accent: semantic.emerald,
                ),
                _AnalyticsCell(
                  label: '1/4 MILE',
                  value: analytics.quarterMile != null
                      ? '${analytics.quarterMile!.durationSec.toStringAsFixed(1)}s'
                      : '--',
                ),
                _AnalyticsCell(
                  label: 'PEAK ACCEL',
                  value: UnitsFormatter.formatGForce(analytics.maxAccelG),
                  accent: semantic.cobalt,
                ),
                _AnalyticsCell(
                  label: 'PEAK BRAKE',
                  value: UnitsFormatter.formatGForce(analytics.maxBrakingG),
                  accent: semantic.peak,
                ),
              ],
            ),
          if (analytics.totalHarshEvents > 0) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (analytics.harshAccelCount > 0)
                  StatusBadge(
                    label: '${analytics.harshAccelCount} Hard Pulls',
                    color: VayaColors.electricCobalt,
                    compact: true,
                  ),
                if (analytics.harshBrakeCount > 0)
                  StatusBadge(
                    label: '${analytics.harshBrakeCount} Hard Brakes',
                    color: VayaColors.speedPeak,
                    compact: true,
                  ),
                if (analytics.sharpCornerCount > 0)
                  StatusBadge(
                    label: '${analytics.sharpCornerCount} Sharp Corners',
                    color: VayaColors.warning,
                    compact: true,
                  ),
              ],
            ),
          ],
          if (analytics.splits.isNotEmpty) ...[
            const Divider(height: 22),
            Text(
              'Splits (per $splitUnit)',
              style: textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            for (final split in analytics.splits.take(10))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: isLargeText
                    ? Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '$splitUnit ${split.splitNumber}',
                            style: textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${UnitsFormatter.formatSpeed(split.avgSpeedMps, unit)} avg',
                            style:
                                VayaTypography.tabularStyle(textTheme.bodySmall),
                          ),
                          Text(
                            '${UnitsFormatter.formatSpeed(split.maxSpeedMps, unit)} max',
                            style: VayaTypography.tabularStyle(
                              textTheme.bodySmall?.copyWith(
                                color: semantic.peak,
                              ),
                            ),
                          ),
                          Text(
                            '${split.elevationDeltaM >= 0 ? '+' : ''}${UnitsFormatter.formatAltitude(split.elevationDeltaM, unit)}',
                            style: VayaTypography.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          SizedBox(
                            width: 54,
                            child: Text(
                              '$splitUnit ${split.splitNumber}',
                              style: textTheme.labelMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${UnitsFormatter.formatSpeed(split.avgSpeedMps, unit)} avg',
                              style: VayaTypography.tabularStyle(
                                textTheme.bodySmall,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${UnitsFormatter.formatSpeed(split.maxSpeedMps, unit)} max',
                              style: VayaTypography.tabularStyle(
                                textTheme.bodySmall?.copyWith(
                                  color: semantic.peak,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            '${split.elevationDeltaM >= 0 ? '+' : ''}${UnitsFormatter.formatAltitude(split.elevationDeltaM, unit)}',
                            style: VayaTypography.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AnalyticsCell extends StatelessWidget {
  const _AnalyticsCell({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 9.5,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VayaTypography.tabularStyle(
              textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent ?? scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Gene - Dec, 24, 2026: switch to ConsumerWidget to resolve private drive photos with auth headers
/*
class _DrivePhotosSection extends StatelessWidget {
  const _DrivePhotosSection({
    required this.drive,
    required this.onAddCamera,
    required this.onAddGallery,
    required this.onRemoveLocal,
    required this.onPreviewFile,
    required this.onPreviewUrl,
  });

  final DriveRecord drive;
  final VoidCallback onAddCamera;
  final VoidCallback onAddGallery;
  final ValueChanged<String> onRemoveLocal;
  final ValueChanged<String> onPreviewFile;
  final ValueChanged<String> onPreviewUrl;

  // Gene - Dec, 23, 2026: dedupe remote photo URLs matching local filenames and fix tap targets
  @override
  Widget build(BuildContext context) {
    final localFiles = drive.photoPaths
        .where((path) => File(path).existsSync())
        .toList();
    final localNames = {for (final path in localFiles) p.basename(path)};
    final remoteUrls = drive.photoUrls.where((u) {
      if (u.isEmpty) return false;
      final name = p.basename(Uri.tryParse(u)?.path ?? u);
      return !localNames.contains(name);
    }).toList();
    final scheme = Theme.of(context).colorScheme;
*/
class _DrivePhotosSection extends ConsumerWidget {
  const _DrivePhotosSection({
    required this.drive,
    required this.onAddCamera,
    required this.onAddGallery,
    required this.onRemoveLocal,
    required this.onRemoveRemote,
    required this.onPreviewFile,
    required this.onPreviewUrl,
  });

  final DriveRecord drive;
  final VoidCallback onAddCamera;
  final VoidCallback onAddGallery;
  final ValueChanged<String> onRemoveLocal;
  final ValueChanged<String> onRemoveRemote;
  final ValueChanged<String> onPreviewFile;
  final ValueChanged<String> onPreviewUrl;

  // Gene - Dec, 23, 2026: dedupe remote photo URLs matching local filenames and fix tap targets
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supabase = ref.watch(supabaseClientProvider);
    final localFiles = drive.photoPaths
        .where((path) => File(path).existsSync())
        .toList();
    final localNames = {for (final path in localFiles) p.basename(path)};
    final remoteEntries = <(String, ResolvedRemoteImage)>[];
    for (final u in drive.photoUrls) {
      if (u.isEmpty) continue;
      final name = p.basename(Uri.tryParse(u)?.path ?? u);
      if (localNames.contains(name)) continue;
      final resolved = SupabaseMediaHelper.resolveForClient(
        bucket: 'drive-photos',
        rawRef: u,
        client: supabase,
      );
      if (resolved != null) {
        remoteEntries.add((u, resolved));
      }
    }
    final scheme = Theme.of(context).colorScheme;

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Photos',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: onAddCamera,
                    icon: const Icon(Icons.photo_camera_rounded, size: 18),
                    label: const Text('Camera'),
                  ),
                  TextButton.icon(
                    onPressed: onAddGallery,
                    icon: const Icon(Icons.add_photo_alternate_rounded, size: 18),
                    label: const Text('Gallery'),
                  ),
                ],
              ),
            ],
          ),
          if (localFiles.isEmpty && remoteEntries.isEmpty)
            Text(
              'No photos attached to this drive yet.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            )
          else
            SizedBox(
              height: 100,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final path in localFiles)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Stack(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Preview drive photo',
                            excludeSemantics: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => onPreviewFile(path),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  File(path),
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Drive photo',
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -4,
                            right: -4,
                            child: IconButton(
                              tooltip: 'Remove photo',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () => onRemoveLocal(path),
                              icon: Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(
                                  color: Colors.black87,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final entry in remoteEntries)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Stack(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Preview synced drive photo',
                            excludeSemantics: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => onPreviewUrl(entry.$1),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  entry.$2.url,
                                  headers: entry.$2.headers,
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Synced drive photo',
                                  errorBuilder: (_, _, _) => Container(
                                    width: 96,
                                    height: 96,
                                    color: scheme.surfaceContainerHighest,
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -4,
                            right: -4,
                            child: IconButton(
                              tooltip: 'Remove synced photo',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () => onRemoveRemote(entry.$1),
                              icon: Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(
                                  color: Colors.black87,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  /*
  @override
  Widget build(BuildContext context) {
    final localFiles = drive.photoPaths
        .where((path) => File(path).existsSync())
        .toList();
    final remoteUrls = drive.photoUrls.where((u) => u.isNotEmpty).toList();
    final scheme = Theme.of(context).colorScheme;

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Photos',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onAddCamera,
                icon: const Icon(Icons.photo_camera_rounded, size: 18),
                label: const Text('Camera'),
              ),
              TextButton.icon(
                onPressed: onAddGallery,
                icon: const Icon(Icons.add_photo_alternate_rounded, size: 18),
                label: const Text('Gallery'),
              ),
            ],
          ),
          if (localFiles.isEmpty && remoteUrls.isEmpty)
            Text(
              'No photos attached to this drive yet.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            )
          else
            SizedBox(
              height: 92,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final path in localFiles)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Stack(
                        children: [
                          GestureDetector(
                            onTap: () => onPreviewFile(path),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(
                                File(path),
                                width: 92,
                                height: 92,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => onRemoveLocal(path),
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: const BoxDecoration(
                                  color: Colors.black87,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final url in remoteUrls)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GestureDetector(
                        onTap: () => onPreviewUrl(url),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            url,
                            width: 92,
                            height: 92,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  */
}
