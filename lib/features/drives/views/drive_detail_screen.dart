import 'dart:io';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/geo_math.dart';
import 'package:vaya/core/utils/speed_color_ramp.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/kpi_card.dart';
// Gene - Dec, 6, 2026: import NeuSurface for sunken map bezel and neumorphic buttons
import 'package:vaya/core/widgets/neu_surface.dart';
// Gene - Dec, 6, 2026: import VayaMapTileLayer for pure OpenStreetMap replay tiles
import 'package:vaya/core/widgets/vaya_map_tile_layer.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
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
  int? _scrubIndex;
  bool _exportingGpx = false;

  Future<void> _exportGpx(DriveRecord drive) async {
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
        ),
      );
    } finally {
      if (mounted) setState(() => _exportingGpx = false);
    }
  }

  Future<void> _editMetadata(DriveRecord drive) async {
    final titleCtrl = TextEditingController(text: drive.title);
    final notesCtrl = TextEditingController(text: drive.notes ?? '');
    var visibility = drive.visibility;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit Drive'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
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
            title: titleCtrl.text.trim().isEmpty ? drive.title : titleCtrl.text,
            notes: notesCtrl.text,
            visibility: visibility,
          );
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
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error: $err')),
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
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'gpx') _exportGpx(drive);
                  if (value == 'edit') _editMetadata(drive);
                  if (value == 'delete') _deleteDrive(drive);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'gpx', child: Text('Export GPX')),
                  PopupMenuItem(value: 'edit', child: Text('Edit Details')),
                  PopupMenuItem(value: 'delete', child: Text('Delete Drive')),
                ],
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
                        FlutterMap(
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
                            // Gene - Dec, 6, 2026: use pure OpenStreetMap tile layer
                            /*
                            TileLayer(
                              urlTemplate: settings.mapTileStyle.urlTemplate,
                              subdomains: settings.mapTileStyle.subdomains,
                              userAgentPackageName: 'com.vaya.vaya',
                              tileProvider: tileProvider,
                            ),
                            */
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
                                    point: LatLng(samples.first.lat, samples.first.lng),
                                    width: 18,
                                    height: 18,
                                    child: _MapPin(color: VayaColors.success),
                                  ),
                                  Marker(
                                    point: LatLng(samples.last.lat, samples.last.lng),
                                    width: 18,
                                    height: 18,
                                    // Gene - Dec, 6, 2026: switch end marker from orange to electricEmerald
                                    // child: _MapPin(color: VayaColors.racingOrange),
                                    child: _MapPin(color: VayaColors.electricEmerald),
                                  ),
                                  if (peakSample != null)
                                    Marker(
                                      point: LatLng(peakSample.lat, peakSample.lng),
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
                                      point:
                                          LatLng(scrubSample.lat, scrubSample.lng),
                                      width: 22,
                                      height: 22,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          // Gene - Dec, 6, 2026: replace telemetryCyan with electricCobalt
                                          // color: VayaColors.telemetryCyan,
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
                      accentColor: VayaColors.speedPeak,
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
                      accentColor: VayaColors.success,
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
                      accentColor: VayaColors.warning,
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
              const SizedBox(height: 14),
              SpeedZonesBar(samples: samples),
              const SizedBox(height: 14),
              TelemetryChart(
                samples: samples,
                unit: unit,
                scrubIndex: _scrubIndex,
                onScrubIndex: (idx) => setState(() => _scrubIndex = idx),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _exportingGpx ? null : () => _exportGpx(drive),
                icon: const Icon(Icons.download_rounded),
                label: Text(_exportingGpx ? 'Exporting...' : 'Export GPX File'),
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
