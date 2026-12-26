// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'dart:math' as math;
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
import 'package:vaya/data/services/location_tracker_service.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';
// Gene - Dec, 26, 2026: import G-Ball, Lean Angle, Lap Delta, and Landscape Mount HUD widgets
import 'package:vaya/features/recorder/widgets/g_force_ball_gauge.dart';
import 'package:vaya/features/recorder/widgets/landscape_mount_hud.dart';
import 'package:vaya/features/recorder/widgets/lap_timer_hud_strip.dart';
import 'package:vaya/features/recorder/widgets/lean_angle_gauge.dart';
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
  // Gene - Dec, 26, 2026: track manual G-Ball/Lean toggle and landscape auto-HUD dismissal
  bool? _preferLeanOverride;
  bool _dismissedAutoLandscape = false;

  @override
  void initState() {
    super.initState();
    // Gene - Dec, 20, 2026: fetch initial GPS position when opening Record tab
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(recorderProvider.notifier).fetchCurrentLocation();
      }
    });
  }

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

  // Gene - Dec, 26, 2026: support Canyon Twisties and 3-lap Track Day Circuit simulator picker
  /*
  Future<void> _start({required bool simulated}) async {
    if (!simulated) {
      final ok = await _ensureSafetyPrompt();
      if (!ok) return;
    }
    await ref
        .read(recorderProvider.notifier)
        .startRecording(simulated: simulated);
  }
  */
  Future<void> _start({
    required bool simulated,
    bool simulatedCircuit = false,
  }) async {
    if (!simulated) {
      final ok = await _ensureSafetyPrompt();
      if (!ok) return;
    }
    setState(() => _dismissedAutoLandscape = false);
    await ref.read(recorderProvider.notifier).startRecording(
          simulated: simulated,
          simulatedCircuit: simulatedCircuit,
        );
  }

  Future<void> _pickDemoScenario() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Choose Demo Simulator',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text('Test live telemetry indoors without driving'),
            ),
            ListTile(
              leading: const Icon(Icons.alt_route_rounded),
              title: const Text('Canyon Twisties Run'),
              subtitle: const Text(
                'Angeles Crest hairpins, speed zones, elevation climb, and G-forces',
              ),
              onTap: () => Navigator.pop(ctx, 'canyon'),
            ),
            ListTile(
              leading: const Icon(Icons.flag_rounded),
              title: const Text('Track Day Circuit (3 Laps)'),
              subtitle: const Text(
                'Closed circuit with auto lap timing, live delta bar, sectors, and lean',
              ),
              onTap: () => Navigator.pop(ctx, 'circuit'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    await _start(simulated: true, simulatedCircuit: choice == 'circuit');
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

    // Gene - Dec, 20, 2026: recenter map when initial idle fix arrives
    ref.listen(
      recorderProvider.select((s) => (s.initialLat, s.initialLng)),
      (_, coords) {
        final s = ref.read(recorderProvider);
        if (_followLocation &&
            s.livePoints.isEmpty &&
            coords.$1 != null &&
            coords.$2 != null) {
          try {
            _mapController.move(LatLng(coords.$1!, coords.$2!), 15.0);
          } catch (_) {}
        }
      },
    );

    final selectedVehicle = garage.cast<VehicleWithStats?>().firstWhere(
          (v) => v?.vehicle.id == state.selectedVehicleId,
          orElse: () => garage.isNotEmpty ? garage.first : null,
        );

    // Gene - Dec, 26, 2026: auto-select Lean gauge for motorcycles and show Landscape Mount HUD when active in landscape or fullscreen
    final isMotorcycle = selectedVehicle?.vehicle.type == VehicleType.motorcycle;
    final showLeanGauge = _preferLeanOverride ?? isMotorcycle;
    final isLandscapeActive = state.isActive &&
        !_dismissedAutoLandscape &&
        MediaQuery.orientationOf(context) == Orientation.landscape &&
        MediaQuery.sizeOf(context).height < 520;

    if (state.cockpitFullscreen || isLandscapeActive) {
      return LandscapeMountHud(
        state: state,
        unit: settings.unitSystem,
        showLeanGauge: showLeanGauge,
        vehicle: selectedVehicle?.vehicle,
        onToggleGauge: () => setState(() => _preferLeanOverride = !showLeanGauge),
        onCalibrateMount: () {
          ref.read(recorderProvider.notifier).calibrateMount();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Mount orientation zeroed.')),
          );
        },
        onDropGate: () =>
            ref.read(recorderProvider.notifier).dropManualTimingGate(),
        onToggleMute: () =>
            ref.read(recorderProvider.notifier).toggleCoPilotMute(),
        onTogglePause: () {
          final notifier = ref.read(recorderProvider.notifier);
          if (state.status == RecorderStatus.recording) {
            notifier.pauseRecording();
          } else {
            notifier.resumeRecording();
          }
        },
        onFinish: _openSaveSheet,
        onExitCockpit: () {
          setState(() => _dismissedAutoLandscape = true);
          ref.read(recorderProvider.notifier).setCockpitFullscreen(false);
        },
      );
    }

    final hasPosition = state.livePoints.isNotEmpty ||
        (state.initialLat != null && state.initialLng != null);
    final latestPos = state.livePoints.isNotEmpty
        ? LatLng(state.livePoints.last.lat, state.livePoints.last.lng)
        : (state.initialLat != null && state.initialLng != null)
            ? LatLng(state.initialLat!, state.initialLng!)
            : const LatLng(34.2368, -118.1765);

    final polylines = SpeedColorRamp.buildColoredPolylines(
      state.liveSamples,
      strokeWidth: 5.5,
    );

    return Scaffold(
      body: Stack(
        children: [
          // Gene - Dec, 25, 2026: give FlutterMap a clean summary label and exclude internal tile/marker semantics
          Semantics(
            label: state.isActive
                ? 'Live GPS route map, ${state.livePoints.length} points recorded'
                : 'Live GPS map',
            child: ExcludeSemantics(
              child: FlutterMap(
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
                  VayaMapTileLayer(
                    style: settings.mapTileStyle,
                    tileProvider: tileProvider,
                  ),
                  if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
                  if (hasPosition)
                    MarkerLayer(
                      markers: [
                        if (state.timingGate != null)
                          Marker(
                            point: LatLng(
                              state.timingGate!.lat,
                              state.timingGate!.lng,
                            ),
                            width: 28,
                            height: 28,
                            child: Container(
                              decoration: BoxDecoration(
                                color: VayaColors.solarGold,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.flag_rounded,
                                size: 14,
                                color: Color(0xFF1D222B),
                              ),
                            ),
                          ),
                        Marker(
                          point: latestPos,
                          width: 28,
                          height: 28,
                          child: Transform.rotate(
                            angle: state.livePoints.isNotEmpty
                                ? state.currentHeadingDeg * math.pi / 180.0
                                : 0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: VayaColors.electricEmerald,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: VayaColors.electricEmerald
                                        .withValues(alpha: 0.45),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: state.livePoints.isNotEmpty
                                  ? const Icon(
                                      Icons.navigation_rounded,
                                      size: 14,
                                      color: Color(0xFF04241B),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Gene - Dec, 23, 2026: wrap top controls so large text doesn't overflow
                  /*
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
                  */
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ActionChip(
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
                          ActionChip(
                            avatar: Icon(state.driveMode.icon, size: 16),
                            label: Text(state.driveMode.label),
                            onPressed: state.isActive ? null : _pickMode,
                          ),
                        ],
                      ),
                      _GpsAccuracyChip(state: state),
                    ],
                  ),
                  if (state.recoverableDrive != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: Card(
                        color: scheme.surfaceContainerHigh,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              // Gene - Dec, 25, 2026: use light-safe warning color on restore icon
                              Icon(
                                Icons.restore_rounded,
                                color: VayaSemanticColors.of(context).warning,
                              ),
                              const Text('Interrupted drive found'),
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
                    ),
                  ],
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: Card(
                        color: scheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  state.errorMessage!,
                                  style:
                                      TextStyle(color: scheme.onErrorContainer),
                                ),
                              ),
                              const SizedBox(width: 8),
                              // Gene - Dec, 20, 2026: action button for GPS settings or retry
                              TextButton(
                                onPressed: () {
                                  final notifier =
                                      ref.read(recorderProvider.notifier);
                                  if (state.errorKind ==
                                      LocationErrorKind.serviceDisabled) {
                                    notifier.openLocationSettings();
                                  } else if (state.errorKind ==
                                      LocationErrorKind
                                          .permissionDeniedForever) {
                                    notifier.openAppSettings();
                                  } else {
                                    notifier.resumeRecording();
                                  }
                                },
                                child: Text(
                                  switch (state.errorKind) {
                                    LocationErrorKind.serviceDisabled =>
                                      'Enable GPS',
                                    LocationErrorKind.permissionDeniedForever =>
                                      'Open Settings',
                                    _ => 'Retry',
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  // Gene - Dec, 20, 2026: show live auto-pause, speed alert, and driving event pills
                  // Gene - Dec, 25, 2026: also announce manual pause state in live region
                  if (state.status == RecorderStatus.paused ||
                      state.isAutoPaused ||
                      state.isSpeedAlertActive ||
                      state.latestDrivingEvent != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      container: true,
                      liveRegion: true,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (state.status == RecorderStatus.paused &&
                              !state.isAutoPaused)
                            const StatusBadge(
                              label: 'PAUSED',
                              color: VayaColors.warning,
                              icon: Icons.pause_rounded,
                              compact: true,
                            ),
                          if (state.isAutoPaused)
                            const StatusBadge(
                              label: 'AUTO-PAUSED',
                              color: VayaColors.warning,
                              icon: Icons.pause_circle_outline_rounded,
                              compact: true,
                            ),
                          if (state.isSpeedAlertActive)
                            const StatusBadge(
                              label: 'SPEED ALERT',
                              color: VayaColors.redlineRose,
                              icon: Icons.warning_amber_rounded,
                              compact: true,
                            ),
                          if (state.latestDrivingEvent != null)
                            StatusBadge(
                              label:
                                  '${state.latestDrivingEvent!.label} · ${UnitsFormatter.formatGForce(state.latestDrivingEvent!.value)}',
                              color: VayaColors.electricCobalt,
                              icon: Icons.analytics_outlined,
                              compact: true,
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Gene - Dec, 20, 2026: anchor attribution and recenter button above cockpit dock instead of hardcoded offsets
          /*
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
          */
          // Gene - Dec, 6, 2026: use sculpted NeuSurface cockpit dock and NeuButton controls
          // Gene - Dec, 23, 2026: add recenter tooltip, 48dp FAB, semantic colors, and scrollable dock at large text scales
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Builder(
                builder: (context) {
                  final semantic = VayaSemanticColors.of(context);
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final compactDock =
                      MediaQuery.sizeOf(context).width < 360 || textScale >= 1.4;
                  final maxDockHeight =
                      MediaQuery.sizeOf(context).height * 0.48;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: VayaMapAttribution(
                              style: settings.mapTileStyle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Gene - Dec, 26, 2026: quick cockpit mount HUD, co-pilot mute, and G/Lean toggle controls
                          if (state.isActive) ...[
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: FloatingActionButton(
                                heroTag: 'copilot_mute_fab',
                                tooltip: state.isCoPilotMuted
                                    ? 'Unmute co-pilot'
                                    : 'Mute co-pilot',
                                elevation: 2,
                                onPressed: () => ref
                                    .read(recorderProvider.notifier)
                                    .toggleCoPilotMute(),
                                backgroundColor: scheme.surfaceContainerHigh,
                                child: Icon(
                                  state.isCoPilotMuted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  color: state.isCoPilotMuted
                                      ? scheme.onSurfaceVariant
                                      : scheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: FloatingActionButton(
                                heroTag: 'cockpit_hud_fab',
                                tooltip: 'Open fullscreen cockpit mount HUD',
                                elevation: 2,
                                onPressed: () => ref
                                    .read(recorderProvider.notifier)
                                    .setCockpitFullscreen(true),
                                backgroundColor: scheme.surfaceContainerHigh,
                                child: Icon(
                                  Icons.open_in_full_rounded,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: FloatingActionButton(
                              heroTag: 'recenter_fab',
                              tooltip: _followLocation
                                  ? 'Following GPS location'
                                  : 'Recenter map on current location',
                              elevation: 2,
                              onPressed: () async {
                                setState(() => _followLocation = true);
                                if (!state.isActive &&
                                    state.initialLat == null) {
                                  await ref
                                      .read(recorderProvider.notifier)
                                      .fetchCurrentLocation(
                                        requestPermission: true,
                                      );
                                }
                                final s = ref.read(recorderProvider);
                                final target = s.livePoints.isNotEmpty
                                    ? LatLng(
                                        s.livePoints.last.lat,
                                        s.livePoints.last.lng,
                                      )
                                    : (s.initialLat != null &&
                                            s.initialLng != null)
                                        ? LatLng(s.initialLat!, s.initialLng!)
                                        : latestPos;
                                _mapController.move(target, 15.5);
                              },
                              backgroundColor: scheme.surfaceContainerHigh,
                              child: Icon(
                                _followLocation
                                    ? Icons.my_location_rounded
                                    : Icons.location_searching_rounded,
                                color: _followLocation
                                    ? scheme.primary
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: maxDockHeight),
                        child: NeuSurface(
                          style: NeuStyle.raised,
                          borderRadius: 24,
                          padding: const EdgeInsets.all(14),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (compactDock) ...[
                                  Center(
                                    child: SpeedometerGauge(
                                      speedMps: state.currentSpeedMps,
                                      maxSpeedMps: state.maxSpeedMps,
                                      unit: settings.unitSystem,
                                      size: 118,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  NeuSurface(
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
                                              accent: semantic.peak,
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
                                        const SizedBox(height: 10),
                                        Row(
                                          children: [
                                            _HudCell(
                                              label: 'DISTANCE',
                                              value:
                                                  UnitsFormatter.formatDistance(
                                                state.distanceM,
                                                settings.unitSystem,
                                              ),
                                              accent: scheme.secondary,
                                            ),
                                            _HudCell(
                                              label: 'TIME',
                                              value:
                                                  UnitsFormatter.formatDuration(
                                                state.elapsedSec,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else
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
                                                    value: UnitsFormatter
                                                        .formatSpeed(
                                                      state.maxSpeedMps,
                                                      settings.unitSystem,
                                                    ),
                                                    accent: semantic.peak,
                                                  ),
                                                  _HudCell(
                                                    label: 'AVG SPEED',
                                                    value: UnitsFormatter
                                                        .formatSpeed(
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
                                                    value: UnitsFormatter
                                                        .formatDistance(
                                                      state.distanceM,
                                                      settings.unitSystem,
                                                    ),
                                                    accent: scheme.secondary,
                                                  ),
                                                  _HudCell(
                                                    label: 'TIME',
                                                    value: UnitsFormatter
                                                        .formatDuration(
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
                                const SizedBox(height: 10),
                                // Gene - Dec, 26, 2026: show Track Day lap/delta bar and live G-Ball / Lean dynamics strip
                                if (state.isActive &&
                                    (state.driveMode == DriveMode.trackDay ||
                                        state.hasTimingGate)) ...[
                                  LapTimerHudStrip(
                                    lapNumber: state.currentLapNumber,
                                    currentLapElapsedSec:
                                        state.currentLapElapsedSec,
                                    liveDeltaSec: state.liveLapDeltaSec,
                                    bestLap: state.bestLap,
                                    hasGate: state.hasTimingGate,
                                    onDropGate: () => ref
                                        .read(recorderProvider.notifier)
                                        .dropManualTimingGate(),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                if (state.isActive) ...[
                                  NeuSurface(
                                    style: NeuStyle.inset,
                                    borderRadius: 14,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        if (showLeanGauge)
                                          LeanAngleGauge(
                                            leanDeg: state.currentLeanDeg,
                                            peakLeftDeg: state.peakLeftLeanDeg,
                                            peakRightDeg: state.peakRightLeanDeg,
                                            size: 76,
                                          )
                                        else
                                          GForceBallGauge(
                                            latG: state.currentLatG,
                                            lonG: state.currentLonG,
                                            peakG: state.peakCombinedG,
                                            trail: state.gTrail,
                                            size: 76,
                                          ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                showLeanGauge
                                                    ? 'LEAN ANGLE'
                                                    : 'G-FORCE LIVE',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                      fontSize: 10,
                                                      letterSpacing: 0.6,
                                                    ),
                                              ),
                                              const SizedBox(height: 4),
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 4,
                                                children: [
                                                  ActionChip(
                                                    label: Text(
                                                      showLeanGauge
                                                          ? 'G-Ball'
                                                          : 'Lean',
                                                    ),
                                                    onPressed: () => setState(
                                                      () =>
                                                          _preferLeanOverride =
                                                              !showLeanGauge,
                                                    ),
                                                  ),
                                                  ActionChip(
                                                    label: const Text('Zero'),
                                                    onPressed: () {
                                                      ref
                                                          .read(recorderProvider
                                                              .notifier)
                                                          .calibrateMount();
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        const SnackBar(
                                                          content: Text(
                                                            'Mount zeroed.',
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                NeuSurface(
                                  style: NeuStyle.inset,
                                  borderRadius: 12,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Wrap(
                                    spacing: 12,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.spaceEvenly,
                                    children: [
                                      _StripMetric(
                                        label: 'ELEV GAIN',
                                        semanticsName: 'Elevation gain',
                                        value: UnitsFormatter.formatAltitude(
                                          state.elevationGainM,
                                          settings.unitSystem,
                                        ),
                                      ),
                                      _StripMetric(
                                        label: 'ALT',
                                        semanticsName: 'Altitude',
                                        value: UnitsFormatter.formatAltitude(
                                          state.currentAltitudeM,
                                          settings.unitSystem,
                                        ),
                                      ),
                                      _StripMetric(
                                        label: 'HDG',
                                        semanticsName: 'Heading',
                                        value: state.livePoints.isNotEmpty
                                            ? UnitsFormatter
                                                .formatCompassHeading(
                                                state.currentHeadingDeg,
                                              )
                                            : '--',
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (!state.isActive)
                                  textScale >= 1.5
                                      ? Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            NeuButton(
                                              onPressed: () =>
                                                  _start(simulated: false),
                                              icon: Icons.play_arrow_rounded,
                                              label: 'Start Drive',
                                            ),
                                            const SizedBox(height: 8),
                                            NeuButton(
                                              onPressed: _pickDemoScenario,
                                              icon: Icons.auto_awesome_rounded,
                                              label: 'Demo',
                                              isPrimary: false,
                                            ),
                                          ],
                                        )
                                      : Row(
                                          children: [
                                            Expanded(
                                              flex: 2,
                                              child: NeuButton(
                                                onPressed: () =>
                                                    _start(simulated: false),
                                                icon: Icons.play_arrow_rounded,
                                                label: 'Start Drive',
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: NeuButton(
                                                onPressed: _pickDemoScenario,
                                                icon:
                                                    Icons.auto_awesome_rounded,
                                                label: 'Demo',
                                                isPrimary: false,
                                              ),
                                            ),
                                          ],
                                        )
                                else if (textScale >= 1.5)
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      NeuButton(
                                        isPrimary: false,
                                        onPressed: () {
                                          if (state.status ==
                                              RecorderStatus.recording) {
                                            ref
                                                .read(recorderProvider.notifier)
                                                .pauseRecording();
                                          } else {
                                            ref
                                                .read(recorderProvider.notifier)
                                                .resumeRecording();
                                          }
                                        },
                                        icon: state.status ==
                                                RecorderStatus.recording
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        label: state.status ==
                                                RecorderStatus.recording
                                            ? 'Pause'
                                            : 'Resume',
                                      ),
                                      const SizedBox(height: 8),
                                      NeuButton(
                                        onPressed: _openSaveSheet,
                                        icon: Icons.stop_rounded,
                                        label: 'Finish',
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
                                            if (state.status ==
                                                RecorderStatus.recording) {
                                              ref
                                                  .read(
                                                    recorderProvider.notifier,
                                                  )
                                                  .pauseRecording();
                                            } else {
                                              ref
                                                  .read(
                                                    recorderProvider.notifier,
                                                  )
                                                  .resumeRecording();
                                            }
                                          },
                                          icon: state.status ==
                                                  RecorderStatus.recording
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          label: state.status ==
                                                  RecorderStatus.recording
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
                  );
                },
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
    return Semantics(
      label: 'GPS accuracy plus or minus ${acc.round()} meters',
      excludeSemantics: true,
      child: StatusBadge(
        label: '±${acc.round()}m',
        color: color,
        icon: Icons.gps_fixed_rounded,
      ),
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
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: VayaTypography.tabularStyle(
                textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: accent ?? scheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StripMetric extends StatelessWidget {
  const _StripMetric({
    required this.label,
    required this.value,
    this.semanticsName,
  });

  final String label;
  final String value;
  final String? semanticsName;

  // Gene - Dec, 23, 2026: stop wrapping _StripMetric in Expanded when inside Wrap
  // Gene - Dec, 25, 2026: read expanded metric names for screen readers
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: '${semanticsName ?? label} $value',
      excludeSemantics: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              letterSpacing: 0.5,
            ),
          ),
          Text(
            value,
            style: VayaTypography.tabularStyle(
              textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
  /*
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              '$label ',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontSize: 9.5,
                letterSpacing: 0.5,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VayaTypography.tabularStyle(
                textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  */
}
