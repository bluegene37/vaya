// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/speed_color_ramp.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/status_badge.dart';
// Gene - Dec, 6, 2026: import NeuSurface and NeuButton for sculpted recorder cockpit
import 'package:vaya/core/widgets/neu_surface.dart';
// Gene - Dec, 6, 2026: import VayaMapTileLayer for pure OpenStreetMap tiles
import 'package:vaya/core/widgets/vaya_map_tile_layer.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';
import 'package:vaya/features/recorder/widgets/save_drive_sheet.dart';
import 'package:vaya/features/recorder/widgets/speedometer_gauge.dart';

class LiveRecorderScreen extends ConsumerStatefulWidget {
  const LiveRecorderScreen({super.key});

  @override
  ConsumerState<LiveRecorderScreen> createState() => _LiveRecorderScreenState();
}

class _LiveRecorderScreenState extends ConsumerState<LiveRecorderScreen> {
  final MapController _mapController = MapController();
  bool _followLocation = true;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<bool> _ensureSafetyPrompt() async {
    final settings = ref.read(appSettingsProvider);
    if (settings.hasAcceptedSafetyPrompt) return true;

    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Drive Safely'),
        content: const Text(
          'Mount your phone before driving, keep your eyes on the road, and obey local traffic laws. Use Track Day mode only on closed circuits.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('I Understand'),
          ),
        ],
      ),
    );

    if (accepted == true) {
      await ref.read(appSettingsProvider.notifier).setSafetyAccepted(true);
      return true;
    }
    return false;
  }

  Future<void> _start({required bool simulated}) async {
    if (!simulated) {
      final ok = await _ensureSafetyPrompt();
      if (!ok) return;
    }
    await ref
        .read(recorderProvider.notifier)
        .startRecording(simulated: simulated);
  }

  Future<void> _openSaveSheet() async {
    ref.read(recorderProvider.notifier).pauseRecording();
    final saved = await showModalBottomSheet<DriveRecord>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const SaveDriveSheet(),
    );
    if (saved != null && mounted) {
      context.push('/drives/${saved.id}');
    }
  }

  Future<void> _pickVehicle(List<VehicleWithStats> garage) async {
    if (garage.isEmpty) {
      context.push('/garage/new');
      return;
    }

    final current = ref.read(recorderProvider).selectedVehicleId;
    final picked = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Select Vehicle',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final item in garage)
              ListTile(
                leading: Icon(item.vehicle.type.icon),
                title: Text(item.vehicle.displayName),
                subtitle: Text(item.vehicle.fullModelName),
                trailing: item.vehicle.id == current
                    ? const Icon(
                        Icons.check_circle_rounded,
                        // Gene - Dec, 6, 2026: replace racingOrange with electricEmerald
                        // color: VayaColors.racingOrange,
                        color: VayaColors.electricEmerald,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, item.vehicle.id),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) {
      ref.read(recorderProvider.notifier).selectVehicle(picked);
    }
  }

  Future<void> _pickMode() async {
    final current = ref.read(recorderProvider).driveMode;
    final picked = await showModalBottomSheet<DriveMode>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Drive Mode',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final mode in DriveMode.values)
              ListTile(
                leading: Icon(mode.icon),
                title: Text(mode.label),
                trailing: mode == current
                    ? const Icon(
                        Icons.check_circle_rounded,
                        // Gene - Dec, 6, 2026: replace racingOrange with electricEmerald
                        // color: VayaColors.racingOrange,
                        color: VayaColors.electricEmerald,
                      )
                    : null,
                onTap: () => Navigator.pop(ctx, mode),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) {
      ref.read(recorderProvider.notifier).setDriveMode(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recorderProvider);
    final settings = ref.watch(appSettingsProvider);
    final tileProvider = ref.watch(mapTileProviderProvider);
    final garage = ref.watch(garageVehiclesProvider).value ?? const [];
    final scheme = Theme.of(context).colorScheme;

    ref.listen(recorderProvider.select((s) => s.livePoints.length), (_, len) {
      if (_followLocation && len > 0) {
        final pt = ref.read(recorderProvider).livePoints.last;
        try {
          _mapController.move(LatLng(pt.lat, pt.lng), 15.5);
        } catch (_) {
          // Map controller may not be attached yet.
        }
      }
    });

    final selectedVehicle = garage.cast<VehicleWithStats?>().firstWhere(
          (v) => v?.vehicle.id == state.selectedVehicleId,
          orElse: () => garage.isNotEmpty ? garage.first : null,
        );

    final latestPos = state.livePoints.isNotEmpty
        ? LatLng(state.livePoints.last.lat, state.livePoints.last.lng)
        : const LatLng(34.2368, -118.1765);

    final polylines = SpeedColorRamp.buildColoredPolylines(
      state.liveSamples,
      strokeWidth: 5.5,
    );

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: latestPos,
              initialZoom: 13.5,
              onPositionChanged: (_, hasGesture) {
                if (hasGesture && _followLocation) {
                  setState(() => _followLocation = false);
                }
              },
            ),
            children: [
              // Gene - Dec, 6, 2026: use pure OpenStreetMap tile layer with optional dark filter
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
              if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
              if (state.livePoints.isNotEmpty)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: latestPos,
                      width: 22,
                      height: 22,
                      child: Container(
                        decoration: BoxDecoration(
                          // Gene - Dec, 6, 2026: use electricEmerald live tracker dot
                          // color: VayaColors.racingOrange,
                          color: VayaColors.electricEmerald,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: VayaColors.electricEmerald
                                  .withValues(alpha: 0.45),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: ActionChip(
                          avatar: Icon(
                            selectedVehicle?.vehicle.type.icon ??
                                Icons.directions_car_rounded,
                            size: 16,
                          ),
                          label: Text(
                            selectedVehicle?.vehicle.displayName ??
                                'Add Vehicle',
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: state.isActive
                              ? null
                              : () => _pickVehicle(garage),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: Icon(state.driveMode.icon, size: 16),
                        label: Text(state.driveMode.label),
                        onPressed: state.isActive ? null : _pickMode,
                      ),
                      const Spacer(),
                      _GpsAccuracyChip(state: state),
                    ],
                  ),
                  if (state.recoverableDrive != null) ...[
                    const SizedBox(height: 8),
                    Card(
                      color: scheme.surfaceContainerHigh,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.restore_rounded,
                              color: VayaColors.warning,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text('Interrupted drive found'),
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(recorderProvider.notifier)
                                  .discardRecoverableDrive(),
                              child: const Text('Discard'),
                            ),
                            FilledButton(
                              onPressed: () async {
                                final saved = await ref
                                    .read(recorderProvider.notifier)
                                    .recoverInterruptedDrive();
                                if (saved != null && context.mounted) {
                                  context.push('/drives/${saved.id}');
                                }
                              },
                              child: const Text('Recover'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Card(
                      color: scheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          state.errorMessage!,
                          style: TextStyle(color: scheme.onErrorContainer),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            left: 12,
            bottom: 248,
            child: VayaMapAttribution(style: settings.mapTileStyle),
          ),
          Positioned(
            right: 12,
            bottom: 300,
            child: FloatingActionButton.small(
              heroTag: 'recenter_fab',
              onPressed: () {
                setState(() => _followLocation = true);
                _mapController.move(latestPos, 15.5);
              },
              backgroundColor: scheme.surfaceContainerHigh,
              child: Icon(
                _followLocation
                    ? Icons.my_location_rounded
                    : Icons.location_searching_rounded,
                color: _followLocation ? scheme.primary : scheme.onSurface,
              ),
            ),
          ),
          // Gene - Dec, 6, 2026: use sculpted NeuSurface cockpit dock and NeuButton controls
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: NeuSurface(
                style: NeuStyle.raised,
                borderRadius: 24,
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SpeedometerGauge(
                          speedMps: state.currentSpeedMps,
                          maxSpeedMps: state.maxSpeedMps,
                          unit: settings.unitSystem,
                          size: 134,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: NeuSurface(
                            style: NeuStyle.inset,
                            borderRadius: 16,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    _HudCell(
                                      label: 'TOP SPEED',
                                      value: UnitsFormatter.formatSpeed(
                                        state.maxSpeedMps,
                                        settings.unitSystem,
                                      ),
                                      accent: VayaColors.speedPeak,
                                    ),
                                    _HudCell(
                                      label: 'AVG SPEED',
                                      value: UnitsFormatter.formatSpeed(
                                        state.avgSpeedMps,
                                        settings.unitSystem,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    _HudCell(
                                      label: 'DISTANCE',
                                      value: UnitsFormatter.formatDistance(
                                        state.distanceM,
                                        settings.unitSystem,
                                      ),
                                      accent: scheme.secondary,
                                    ),
                                    _HudCell(
                                      label: 'TIME',
                                      value: UnitsFormatter.formatDuration(
                                        state.elapsedSec,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!state.isActive)
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: NeuButton(
                              onPressed: () => _start(simulated: false),
                              icon: Icons.play_arrow_rounded,
                              label: 'Start Drive',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: NeuButton(
                              onPressed: () => _start(simulated: true),
                              icon: Icons.auto_awesome_rounded,
                              label: 'Demo',
                              isPrimary: false,
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: NeuButton(
                              isPrimary: false,
                              onPressed: () {
                                if (state.status == RecorderStatus.recording) {
                                  ref
                                      .read(recorderProvider.notifier)
                                      .pauseRecording();
                                } else {
                                  ref
                                      .read(recorderProvider.notifier)
                                      .resumeRecording();
                                }
                              },
                              icon: state.status == RecorderStatus.recording
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              label: state.status == RecorderStatus.recording
                                  ? 'Pause'
                                  : 'Resume',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: NeuButton(
                              onPressed: _openSaveSheet,
                              icon: Icons.stop_rounded,
                              label: 'Finish',
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GpsAccuracyChip extends StatelessWidget {
  const _GpsAccuracyChip({required this.state});

  final RecorderState state;

  @override
  Widget build(BuildContext context) {
    if (state.isSimulated) {
      return const StatusBadge(
        label: 'DEMO SIM',
        // Gene - Dec, 6, 2026: replace telemetryCyan with electricCobalt
        // color: VayaColors.telemetryCyan,
        color: VayaColors.electricCobalt,
        icon: Icons.sensors_rounded,
      );
    }
    final acc = state.gpsAccuracyM;
    if (acc == null) {
      return const StatusBadge(
        label: 'GPS READY',
        color: VayaColors.success,
        icon: Icons.gps_fixed_rounded,
      );
    }
    final color = acc <= 12
        ? VayaColors.success
        : acc <= 30
            ? VayaColors.warning
            : VayaColors.error;
    return StatusBadge(
      label: '±${acc.round()}m',
      color: color,
      icon: Icons.gps_fixed_rounded,
    );
  }
}

class _HudCell extends StatelessWidget {
  const _HudCell({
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
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: VayaTypography.tabularStyle(
              textTheme.titleMedium?.copyWith(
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
