import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/drive_telemetry_analyzer.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/vaya_map_tile_layer.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 26, 2026: Replay 2.0 map card with variable speed, camera follow, live G/lean HUD overlay, and event pins
class DriveReplayMapCard extends StatelessWidget {
  const DriveReplayMapCard({
    super.key,
    required this.title,
    required this.distanceMeters,
    required this.unit,
    required this.mapStyle,
    required this.tileProvider,
    required this.mapController,
    required this.samples,
    required this.points,
    required this.polylines,
    this.highlightedLapPoints = const [],
    this.events = const [],
    required this.scrubIndexListenable,
    required this.replaying,
    required this.playbackSpeed,
    required this.cameraFollow,
    required this.onToggleReplay,
    required this.onCycleSpeed,
    required this.onToggleFollow,
    required this.onFitRoute,
  });

  final String title;
  final double distanceMeters;
  final UnitSystem unit;
  final MapTileStyle mapStyle;
  final TileProvider tileProvider;
  final MapController mapController;
  final List<TelemetrySample> samples;
  final List<LatLng> points;
  final List<Polyline> polylines;
  final List<LatLng> highlightedLapPoints;
  final List<TelemetryEventPin> events;
  final ValueListenable<int?> scrubIndexListenable;
  final bool replaying;
  final double playbackSpeed;
  final bool cameraFollow;
  final VoidCallback onToggleReplay;
  final VoidCallback onCycleSpeed;
  final VoidCallback onToggleFollow;
  final VoidCallback onFitRoute;

  @override
  Widget build(BuildContext context) {
    final hasBounds = points.length >= 2;
    final peakSample = samples.isEmpty
        ? null
        : samples.reduce((a, b) => a.speedMps >= b.speedMps ? a : b);
    final speedLabel = playbackSpeed == playbackSpeed.roundToDouble()
        ? '${playbackSpeed.round()}x'
        : '${playbackSpeed}x';

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 20,
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              height: 256,
              child: Stack(
                children: [
                  ValueListenableBuilder<int?>(
                    valueListenable: scrubIndexListenable,
                    builder: (context, scrubIndex, _) {
                      final scrubSample = scrubIndex != null &&
                              scrubIndex >= 0 &&
                              scrubIndex < samples.length
                          ? samples[scrubIndex]
                          : null;
                      return Semantics(
                        label:
                            'Route replay map for $title, ${UnitsFormatter.formatDistance(distanceMeters, unit)}',
                        child: ExcludeSemantics(
                          child: FlutterMap(
                            mapController: mapController,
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
                                style: mapStyle,
                                tileProvider: tileProvider,
                              ),
                              if (polylines.isNotEmpty)
                                PolylineLayer(polylines: polylines),
                              if (highlightedLapPoints.length >= 2)
                                PolylineLayer(
                                  polylines: [
                                    Polyline(
                                      points: highlightedLapPoints,
                                      strokeWidth: 7.5,
                                      color: VayaColors.solarGold
                                          .withValues(alpha: 0.9),
                                    ),
                                  ],
                                ),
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
                                      child: const _PinDot(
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
                                      child: const _PinDot(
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
                                    for (final pin in events.where(
                                      (e) =>
                                          e.kind != TelemetryEventKind.peakSpeed,
                                    ))
                                      Marker(
                                        point: LatLng(pin.lat, pin.lng),
                                        width: 22,
                                        height: 22,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: _pinColor(pin.kind),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 1.8,
                                            ),
                                          ),
                                          child: Icon(
                                            _pinIcon(pin.kind),
                                            size: 12,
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
                                        width: 24,
                                        height: 24,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: VayaColors.electricCobalt,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 3,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: VayaColors.electricCobalt
                                                    .withValues(alpha: 0.55),
                                                blurRadius: 8,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  // Synchronized live telemetry mini-overlay while scrubbing or replaying.
                  Positioned(
                    top: 8,
                    left: 8,
                    child: ValueListenableBuilder<int?>(
                      valueListenable: scrubIndexListenable,
                      builder: (context, scrubIndex, _) {
                        if (scrubIndex == null ||
                            scrubIndex < 0 ||
                            scrubIndex >= samples.length) {
                          return const SizedBox.shrink();
                        }
                        final s = samples[scrubIndex];
                        final g = (s.latG != null || s.lonG != null)
                            ? math.sqrt(
                                (s.latG ?? 0.0) * (s.latG ?? 0.0) +
                                    (s.lonG ?? 0.0) * (s.lonG ?? 0.0),
                              )
                            : null;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: VayaColors.darkCanvas.withValues(alpha: 0.86),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                UnitsFormatter.formatSpeed(s.speedMps, unit),
                                style: VayaTypography.tabularStyle(
                                  const TextStyle(
                                    color: VayaColors.electricEmerald,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Text(
                                [
                                  if (g != null) UnitsFormatter.formatGForce(g),
                                  if (s.leanDeg != null)
                                    'Lean ${UnitsFormatter.formatLeanAngle(s.leanDeg!)}',
                                  if (s.lapIndex != null) 'L${s.lapIndex}',
                                ].join(' · '),
                                style: VayaTypography.tabularStyle(
                                  const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  if (hasBounds)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.filledTonal(
                            tooltip:
                                replaying ? 'Pause replay' : 'Replay route',
                            onPressed: onToggleReplay,
                            icon: Icon(
                              replaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            tooltip: 'Fit route',
                            onPressed: onFitRoute,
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
                    child: VayaMapAttribution(style: mapStyle),
                  ),
                ],
              ),
            ),
          ),
          if (hasBounds)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.speed_rounded, size: 16),
                    label: Text('Speed $speedLabel'),
                    onPressed: onCycleSpeed,
                  ),
                  FilterChip(
                    avatar: Icon(
                      cameraFollow
                          ? Icons.my_location_rounded
                          : Icons.location_searching_rounded,
                      size: 16,
                    ),
                    label: const Text('Follow Camera'),
                    selected: cameraFollow,
                    onSelected: (_) => onToggleFollow(),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static Color _pinColor(TelemetryEventKind kind) => switch (kind) {
        TelemetryEventKind.peakSpeed => VayaColors.speedPeak,
        TelemetryEventKind.hardestBrake => VayaColors.redlineRose,
        TelemetryEventKind.hardestLaunch => VayaColors.electricEmerald,
        TelemetryEventKind.sharpestApex => VayaColors.solarGold,
        TelemetryEventKind.bestSprintStart => VayaColors.electricCobalt,
      };

  static IconData _pinIcon(TelemetryEventKind kind) => switch (kind) {
        TelemetryEventKind.peakSpeed => Icons.bolt_rounded,
        TelemetryEventKind.hardestBrake => Icons.south_rounded,
        TelemetryEventKind.hardestLaunch => Icons.north_rounded,
        TelemetryEventKind.sharpestApex => Icons.turn_sharp_right_rounded,
        TelemetryEventKind.bestSprintStart => Icons.timer_rounded,
      };
}

class _PinDot extends StatelessWidget {
  const _PinDot({required this.color});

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
