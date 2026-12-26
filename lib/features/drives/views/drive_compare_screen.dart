import 'dart:async';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/drive_comparison_analyzer.dart';
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/core/widgets/vaya_map_tile_layer.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/drives/providers/drives_providers.dart';

// Gene - Dec, 26, 2026: Drive-vs-Drive and Lap-vs-Lap Ghost Comparison screen with synchronized map and delta curves
enum _CompareMode { driveVsDrive, lapVsLap }

class DriveCompareScreen extends ConsumerStatefulWidget {
  const DriveCompareScreen({
    super.key,
    required this.primaryDriveId,
    this.initialGhostDriveId,
    this.initialLapA,
    this.initialLapB,
  });

  final String primaryDriveId;
  final String? initialGhostDriveId;
  final int? initialLapA;
  final int? initialLapB;

  @override
  ConsumerState<DriveCompareScreen> createState() => _DriveCompareScreenState();
}

class _DriveCompareScreenState extends ConsumerState<DriveCompareScreen> {
  final MapController _mapController = MapController();
  final ValueNotifier<int> _scrubNotifier = ValueNotifier<int>(0);
  Timer? _playTimer;
  bool _playing = false;
  double _playbackSpeed = 1.0;

  late _CompareMode _mode;
  String? _selectedGhostDriveId;
  int? _lapA;
  int? _lapB;

  @override
  void initState() {
    super.initState();
    _selectedGhostDriveId = widget.initialGhostDriveId;
    _lapA = widget.initialLapA;
    _lapB = widget.initialLapB;
    _mode = (widget.initialLapA != null && widget.initialLapB != null)
        ? _CompareMode.lapVsLap
        : _CompareMode.driveVsDrive;
  }

  @override
  void dispose() {
    _playTimer?.cancel();
    _scrubNotifier.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _togglePlay(int pointCount) {
    if (pointCount < 2) return;
    if (_playing) {
      _playTimer?.cancel();
      _playTimer = null;
      setState(() => _playing = false);
      return;
    }
    if (_scrubNotifier.value >= pointCount - 1) {
      _scrubNotifier.value = 0;
    }
    setState(() => _playing = true);
    _startTimer(pointCount);
  }

  void _startTimer(int pointCount) {
    _playTimer?.cancel();
    final tickMs = (90 / _playbackSpeed).round().clamp(16, 250);
    _playTimer = Timer.periodic(Duration(milliseconds: tickMs), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final next = _scrubNotifier.value + 1;
      if (next >= pointCount) {
        timer.cancel();
        _playTimer = null;
        setState(() => _playing = false);
        return;
      }
      _scrubNotifier.value = next;
    });
  }

  void _cycleSpeed(int pointCount) {
    const speeds = [1.0, 2.0, 5.0];
    final idx = speeds.indexOf(_playbackSpeed);
    setState(() => _playbackSpeed = speeds[(idx + 1) % speeds.length]);
    if (_playing) _startTimer(pointCount);
  }

  @override
  Widget build(BuildContext context) {
    final primaryAsync = ref.watch(driveDetailProvider(widget.primaryDriveId));
    final allDrives = ref.watch(drivesFeedProvider).value ?? const [];
    final primaryRaw =
        ref.watch(driveRawPointsProvider(widget.primaryDriveId)).value ??
            const [];
    final primaryAnalytics =
        ref.watch(driveAnalyticsProvider(widget.primaryDriveId));
    final settings = ref.watch(appSettingsProvider);
    final tileProvider = ref.watch(mapTileProviderProvider);
    final unit = settings.unitSystem;
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);

    return primaryAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Ghost Comparison')),
        body: Center(child: Text(ErrorMapper.friendlyMessage(err))),
      ),
      data: (primary) {
        if (primary == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Ghost Comparison')),
            body: const Center(child: Text('Primary drive not found.')),
          );
        }

        final laps = primaryAnalytics.laps;
        final canCompareLaps = laps.length >= 2;
        final otherDrives = allDrives
            .where((d) => d.id != primary.id && d.telemetrySamples.length >= 2)
            .toList();

        // Auto-select Lap vs Lap if no other drives exist but multiple laps do.
        if (_mode == _CompareMode.driveVsDrive &&
            otherDrives.isEmpty &&
            canCompareLaps) {
          _mode = _CompareMode.lapVsLap;
        }
        if (_mode == _CompareMode.lapVsLap && !canCompareLaps) {
          _mode = _CompareMode.driveVsDrive;
        }

        String primaryLabel = primary.title;
        String ghostLabel = 'Ghost';
        DriveComparisonResult? comparison;

        if (_mode == _CompareMode.lapVsLap && canCompareLaps) {
          final defaultBest = primaryAnalytics.bestLap?.lapNumber ?? laps.first.lapNumber;
          final effectiveLapA = laps.any((l) => l.lapNumber == _lapA)
              ? _lapA!
              : defaultBest;
          final effectiveLapB = laps.any((l) => l.lapNumber == _lapB && l.lapNumber != effectiveLapA)
              ? _lapB!
              : laps.firstWhere((l) => l.lapNumber != effectiveLapA).lapNumber;
          final lapObjA = laps.firstWhere((l) => l.lapNumber == effectiveLapA);
          final lapObjB = laps.firstWhere((l) => l.lapNumber == effectiveLapB);
          primaryLabel = 'Lap $effectiveLapA';
          ghostLabel = 'Lap $effectiveLapB';
          comparison = DriveComparisonAnalyzer.compareLaps(
            rawPoints: primaryRaw,
            fallbackSamples: primary.telemetrySamples,
            primaryLap: lapObjA,
            ghostLap: lapObjB,
            unit: unit,
          );
        } else if (otherDrives.isNotEmpty) {
          final ghost = otherDrives.firstWhere(
            (d) => d.id == _selectedGhostDriveId,
            orElse: () => otherDrives.first,
          );
          ghostLabel = ghost.title;
          comparison = DriveComparisonAnalyzer.compareSamples(
            primarySamples: primary.telemetrySamples,
            ghostSamples: ghost.telemetrySamples,
            unit: unit,
          );
        }

        final result = comparison;
        final pts = result?.points ?? const <ComparisonPoint>[];
        if (pts.isNotEmpty && _scrubNotifier.value >= pts.length) {
          _scrubNotifier.value = 0;
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Ghost Comparison')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Selector panel
              NeuSurface(
                style: NeuStyle.raised,
                borderRadius: 18,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (canCompareLaps && otherDrives.isNotEmpty) ...[
                      SegmentedButton<_CompareMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: _CompareMode.driveVsDrive,
                            label: Text('Drive vs Drive'),
                          ),
                          ButtonSegment(
                            value: _CompareMode.lapVsLap,
                            label: Text('Lap vs Lap'),
                          ),
                        ],
                        selected: {_mode},
                        onSelectionChanged: (set) {
                          _playTimer?.cancel();
                          _scrubNotifier.value = 0;
                          setState(() {
                            _playing = false;
                            _mode = set.first;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_mode == _CompareMode.lapVsLap && canCompareLaps)
                      _LapPickerRow(
                        laps: laps,
                        lapA: _lapA ??
                            primaryAnalytics.bestLap?.lapNumber ??
                            laps.first.lapNumber,
                        lapB: _lapB ??
                            laps
                                .firstWhere(
                                  (l) =>
                                      l.lapNumber !=
                                      (_lapA ??
                                          primaryAnalytics.bestLap?.lapNumber ??
                                          laps.first.lapNumber),
                                )
                                .lapNumber,
                        onChangedA: (v) {
                          _scrubNotifier.value = 0;
                          setState(() => _lapA = v);
                        },
                        onChangedB: (v) {
                          _scrubNotifier.value = 0;
                          setState(() => _lapB = v);
                        },
                      )
                    else if (otherDrives.isNotEmpty) ...[
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: VayaColors.electricEmerald,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Primary: ${primary.title}',
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: otherDrives.any(
                          (d) => d.id == _selectedGhostDriveId,
                        )
                            ? _selectedGhostDriveId
                            : otherDrives.first.id,
                        decoration: const InputDecoration(
                          labelText: 'Ghost Run (Cobalt)',
                          isDense: true,
                        ),
                        items: [
                          for (final d in otherDrives)
                            DropdownMenuItem(
                              value: d.id,
                              child: Text(
                                '${d.title} (${UnitsFormatter.formatDistance(d.distanceMeters, unit)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) {
                          _playTimer?.cancel();
                          _scrubNotifier.value = 0;
                          setState(() {
                            _playing = false;
                            _selectedGhostDriveId = v;
                          });
                        },
                      ),
                    ] else
                      Text(
                        'Record or import a second drive (or a multi-lap Track Day run) to unlock ghost comparison.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              if (result != null && pts.length >= 2) ...[
                const SizedBox(height: 14),
                // Headline finish delta strip
                NeuSurface(
                  style: NeuStyle.inset,
                  borderRadius: 16,
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FINISH DELTA (${UnitsFormatter.formatDistance(result.comparedDistanceMeters, unit)})',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  letterSpacing: 0.6,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${UnitsFormatter.formatDeltaSec(result.finalTimeDeltaSec)} '
                            '${result.finalTimeDeltaSec <= 0 ? 'AHEAD' : 'BEHIND'}',
                            style: VayaTypography.tabularStyle(
                              Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: result.finalTimeDeltaSec <= 0
                                        ? semantic.emerald
                                        : semantic.peak,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          StatusBadge(
                            label:
                                'Best Lead ${UnitsFormatter.formatDeltaSec(result.bestLeadSec)}',
                            color: VayaColors.electricEmerald,
                            compact: true,
                          ),
                          StatusBadge(
                            label:
                                'Max Deficit ${UnitsFormatter.formatDeltaSec(result.worstDeficitSec)}',
                            color: VayaColors.redlineRose,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Dual-route synchronized map
                _GhostMapCard(
                  points: pts,
                  primaryLabel: primaryLabel,
                  ghostLabel: ghostLabel,
                  unit: unit,
                  mapStyle: settings.mapTileStyle,
                  tileProvider: tileProvider,
                  mapController: _mapController,
                  scrubNotifier: _scrubNotifier,
                  playing: _playing,
                  playbackSpeed: _playbackSpeed,
                  onTogglePlay: () => _togglePlay(pts.length),
                  onCycleSpeed: () => _cycleSpeed(pts.length),
                ),
                const SizedBox(height: 14),
                // Time delta chart
                _TimeDeltaChartCard(
                  points: pts,
                  unit: unit,
                  scrubNotifier: _scrubNotifier,
                ),
                const SizedBox(height: 14),
                // Dual speed overlay chart
                _DualSpeedChartCard(
                  points: pts,
                  primaryLabel: primaryLabel,
                  ghostLabel: ghostLabel,
                  unit: unit,
                  scrubNotifier: _scrubNotifier,
                ),
                const SizedBox(height: 14),
                // Head-to-head stat delta table
                _HeadToHeadStatsCard(
                  result: result,
                  primaryLabel: primaryLabel,
                  ghostLabel: ghostLabel,
                  unit: unit,
                ),
              ],
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _LapPickerRow extends StatelessWidget {
  const _LapPickerRow({
    required this.laps,
    required this.lapA,
    required this.lapB,
    required this.onChangedA,
    required this.onChangedB,
  });

  final List<LapSummary> laps;
  final int lapA;
  final int lapB;
  final ValueChanged<int> onChangedA;
  final ValueChanged<int> onChangedB;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: lapA,
            decoration: const InputDecoration(
              labelText: 'Primary (Emerald)',
              isDense: true,
            ),
            items: [
              for (final l in laps)
                DropdownMenuItem(
                  value: l.lapNumber,
                  child: Text(
                    'L${l.lapNumber} · ${UnitsFormatter.formatLapTime(l.durationSec)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) onChangedA(v);
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: lapB,
            decoration: const InputDecoration(
              labelText: 'Ghost (Cobalt)',
              isDense: true,
            ),
            items: [
              for (final l in laps)
                DropdownMenuItem(
                  value: l.lapNumber,
                  child: Text(
                    'L${l.lapNumber} · ${UnitsFormatter.formatLapTime(l.durationSec)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) onChangedB(v);
            },
          ),
        ),
      ],
    );
  }
}

class _GhostMapCard extends StatelessWidget {
  const _GhostMapCard({
    required this.points,
    required this.primaryLabel,
    required this.ghostLabel,
    required this.unit,
    required this.mapStyle,
    required this.tileProvider,
    required this.mapController,
    required this.scrubNotifier,
    required this.playing,
    required this.playbackSpeed,
    required this.onTogglePlay,
    required this.onCycleSpeed,
  });

  final List<ComparisonPoint> points;
  final String primaryLabel;
  final String ghostLabel;
  final UnitSystem unit;
  final MapTileStyle mapStyle;
  final TileProvider tileProvider;
  final MapController mapController;
  final ValueNotifier<int> scrubNotifier;
  final bool playing;
  final double playbackSpeed;
  final VoidCallback onTogglePlay;
  final VoidCallback onCycleSpeed;

  @override
  Widget build(BuildContext context) {
    final primaryLatLngs = [
      for (final p in points) LatLng(p.primaryLat, p.primaryLng),
    ];
    final ghostLatLngs = [
      for (final p in points) LatLng(p.ghostLat, p.ghostLng),
    ];
    final allBoundsPts = [...primaryLatLngs, ...ghostLatLngs];

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 20,
      padding: const EdgeInsets.all(6),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              height: 236,
              child: Stack(
                children: [
                  ValueListenableBuilder<int>(
                    valueListenable: scrubNotifier,
                    builder: (context, idx, _) {
                      final active =
                          points[idx.clamp(0, points.length - 1)];
                      return Semantics(
                        label:
                            'Ghost comparison map of $primaryLabel versus $ghostLabel',
                        child: ExcludeSemantics(
                          child: FlutterMap(
                            mapController: mapController,
                            options: MapOptions(
                              initialCenter: primaryLatLngs.first,
                              initialZoom: 13.5,
                              initialCameraFit: allBoundsPts.length >= 2
                                  ? CameraFit.bounds(
                                      bounds: LatLngBounds.fromPoints(
                                        allBoundsPts,
                                      ),
                                      padding: const EdgeInsets.all(32),
                                      maxZoom: 16.0,
                                    )
                                  : null,
                            ),
                            children: [
                              VayaMapTileLayer(
                                style: mapStyle,
                                tileProvider: tileProvider,
                              ),
                              PolylineLayer(
                                polylines: [
                                  Polyline(
                                    points: ghostLatLngs,
                                    strokeWidth: 4.5,
                                    color: VayaColors.electricCobalt
                                        .withValues(alpha: 0.75),
                                  ),
                                  Polyline(
                                    points: primaryLatLngs,
                                    strokeWidth: 4.5,
                                    color: VayaColors.electricEmerald,
                                  ),
                                ],
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: LatLng(
                                      active.ghostLat,
                                      active.ghostLng,
                                    ),
                                    width: 22,
                                    height: 22,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: VayaColors.electricCobalt,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Marker(
                                    point: LatLng(
                                      active.primaryLat,
                                      active.primaryLng,
                                    ),
                                    width: 24,
                                    height: 24,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: VayaColors.electricEmerald,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        ),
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
                  Positioned(
                    top: 8,
                    left: 8,
                    child: ValueListenableBuilder<int>(
                      valueListenable: scrubNotifier,
                      builder: (context, idx, _) {
                        final pt = points[idx.clamp(0, points.length - 1)];
                        final ahead = pt.timeDeltaSec <= 0;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: VayaColors.darkCanvas.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Δt ${UnitsFormatter.formatDeltaSec(pt.timeDeltaSec)}',
                                style: VayaTypography.tabularStyle(
                                  TextStyle(
                                    color: ahead
                                        ? VayaColors.electricEmerald
                                        : VayaColors.redlineRose,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Text(
                                '${UnitsFormatter.formatSpeed(pt.primarySpeedMps, unit)} vs ${UnitsFormatter.formatSpeed(pt.ghostSpeedMps, unit)}',
                                style: VayaTypography.tabularStyle(
                                  const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filledTonal(
                      tooltip: playing ? 'Pause ghost replay' : 'Play ghost replay',
                      onPressed: onTogglePlay,
                      icon: Icon(
                        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: ValueListenableBuilder<int>(
              valueListenable: scrubNotifier,
              builder: (context, idx, _) {
                final clamped = idx.clamp(0, points.length - 1);
                return Row(
                  children: [
                    ActionChip(
                      label: Text('${playbackSpeed.round()}x'),
                      onPressed: onCycleSpeed,
                    ),
                    Expanded(
                      child: Semantics(
                        label: 'Scrub ghost comparison distance',
                        child: Slider(
                          value: clamped.toDouble(),
                          min: 0,
                          max: (points.length - 1).toDouble(),
                          onChanged: (v) => scrubNotifier.value = v.round(),
                        ),
                      ),
                    ),
                    Text(
                      UnitsFormatter.formatDistance(
                        points[clamped].distanceM,
                        unit,
                      ),
                      style: VayaTypography.tabularStyle(
                        Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeDeltaChartCard extends StatelessWidget {
  const _TimeDeltaChartCard({
    required this.points,
    required this.unit,
    required this.scrubNotifier,
  });

  final List<ComparisonPoint> points;
  final UnitSystem unit;
  final ValueNotifier<int> scrubNotifier;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    // Plot advantage (-timeDeltaSec): positive = Primary ahead, negative = behind.
    var maxAbs = 0.5;
    final spots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      final adv = -points[i].timeDeltaSec;
      if (adv.abs() > maxAbs) maxAbs = adv.abs();
      spots.add(FlSpot(i.toDouble(), adv));
    }
    final bound = maxAbs * 1.15;

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Time Advantage vs Ghost (seconds)',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Above 0s = Primary ahead · Below 0s = Ghost ahead',
            style: textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<int>(
            valueListenable: scrubNotifier,
            builder: (context, idx, _) {
              final clamped = idx.clamp(0, points.length - 1);
              return SizedBox(
                height: 150,
                child: LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: (points.length - 1).toDouble(),
                    minY: -bound,
                    maxY: bound,
                    extraLinesData: ExtraLinesData(
                      horizontalLines: [
                        HorizontalLine(
                          y: 0,
                          color: scheme.outline,
                          strokeWidth: 1.2,
                        ),
                      ],
                      verticalLines: [
                        VerticalLine(
                          x: clamped.toDouble(),
                          color: semantic.emerald.withValues(alpha: 0.75),
                          strokeWidth: 2,
                          dashArray: const [4, 3],
                        ),
                      ],
                    ),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      bottomTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                          interval: bound,
                          getTitlesWidget: (v, _) => Text(
                            '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}s',
                            style: VayaTypography.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      enabled: true,
                      touchCallback: (event, response) {
                        final touched = response?.lineBarSpots;
                        if (event.isInterestedForInteractions &&
                            touched != null &&
                            touched.isNotEmpty) {
                          scrubNotifier.value = touched.first.spotIndex;
                        }
                      },
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: true,
                        curveSmoothness: 0.2,
                        color: semantic.emerald,
                        barWidth: 2.5,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          applyCutOffY: true,
                          cutOffY: 0,
                          color: semantic.emerald.withValues(alpha: 0.18),
                        ),
                        aboveBarData: BarAreaData(
                          show: true,
                          applyCutOffY: true,
                          cutOffY: 0,
                          color: semantic.peak.withValues(alpha: 0.18),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DualSpeedChartCard extends StatelessWidget {
  const _DualSpeedChartCard({
    required this.points,
    required this.primaryLabel,
    required this.ghostLabel,
    required this.unit,
    required this.scrubNotifier,
  });

  final List<ComparisonPoint> points;
  final String primaryLabel;
  final String ghostLabel;
  final UnitSystem unit;
  final ValueNotifier<int> scrubNotifier;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    var maxSpd = 10.0;
    final pSpots = <FlSpot>[];
    final gSpots = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      final pVal = UnitsFormatter.speedValue(points[i].primarySpeedMps, unit);
      final gVal = UnitsFormatter.speedValue(points[i].ghostSpeedMps, unit);
      maxSpd = math.max(maxSpd, math.max(pVal, gVal));
      pSpots.add(FlSpot(i.toDouble(), pVal));
      gSpots.add(FlSpot(i.toDouble(), gVal));
    }

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Speed Overlay (${UnitsFormatter.speedUnit(unit)})',
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '● $primaryLabel',
                style: textTheme.labelSmall?.copyWith(
                  color: semantic.emerald,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '● $ghostLabel',
                style: textTheme.labelSmall?.copyWith(
                  color: semantic.cobalt,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<int>(
            valueListenable: scrubNotifier,
            builder: (context, idx, _) {
              final clamped = idx.clamp(0, points.length - 1);
              return SizedBox(
                height: 160,
                child: LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: (points.length - 1).toDouble(),
                    minY: 0,
                    maxY: maxSpd * 1.12,
                    extraLinesData: ExtraLinesData(
                      verticalLines: [
                        VerticalLine(
                          x: clamped.toDouble(),
                          color: scheme.onSurface.withValues(alpha: 0.45),
                          strokeWidth: 1.5,
                          dashArray: const [4, 3],
                        ),
                      ],
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      bottomTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 38,
                          interval: math.max(10, (maxSpd * 1.12) / 3),
                          getTitlesWidget: (v, _) => Text(
                            v.round().toString(),
                            style: VayaTypography.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      enabled: true,
                      touchCallback: (event, response) {
                        final touched = response?.lineBarSpots;
                        if (event.isInterestedForInteractions &&
                            touched != null &&
                            touched.isNotEmpty) {
                          scrubNotifier.value = touched.first.spotIndex;
                        }
                      },
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: gSpots,
                        isCurved: true,
                        curveSmoothness: 0.2,
                        color: semantic.cobalt,
                        barWidth: 2.2,
                        dotData: const FlDotData(show: false),
                      ),
                      LineChartBarData(
                        spots: pSpots,
                        isCurved: true,
                        curveSmoothness: 0.2,
                        color: semantic.emerald,
                        barWidth: 2.6,
                        dotData: const FlDotData(show: false),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HeadToHeadStatsCard extends StatelessWidget {
  const _HeadToHeadStatsCard({
    required this.result,
    required this.primaryLabel,
    required this.ghostLabel,
    required this.unit,
  });

  final DriveComparisonResult result;
  final String primaryLabel;
  final String ghostLabel;
  final UnitSystem unit;

  @override
  Widget build(BuildContext context) {
    final semantic = VayaSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final pA = result.primaryAnalytics;
    final gA = result.ghostAnalytics;
    final pSprint = unit == UnitSystem.metric
        ? pA.zeroToHundredKmh?.durationSec
        : pA.zeroToSixtyMph?.durationSec;
    final gSprint = unit == UnitSystem.metric
        ? gA.zeroToHundredKmh?.durationSec
        : gA.zeroToSixtyMph?.durationSec;

    Widget row(
      String label,
      String pVal,
      String gVal, {
      bool? primaryBetter,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(
                label,
                style: textTheme.labelMedium
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            Expanded(
              child: Text(
                pVal,
                textAlign: TextAlign.end,
                style: VayaTypography.tabularStyle(
                  textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: primaryBetter == true
                        ? semantic.emerald
                        : scheme.onSurface,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Text(
                gVal,
                textAlign: TextAlign.end,
                style: VayaTypography.tabularStyle(
                  textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: primaryBetter == false
                        ? semantic.cobalt
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(
                  'Head-to-Head',
                  style: textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: Text(
                  primaryLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: textTheme.labelSmall?.copyWith(
                    color: semantic.emerald,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  ghostLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: textTheme.labelSmall?.copyWith(
                    color: semantic.cobalt,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          row(
            'Top Speed',
            UnitsFormatter.formatSpeed(result.primaryMaxSpeedMps, unit),
            UnitsFormatter.formatSpeed(result.ghostMaxSpeedMps, unit),
            primaryBetter:
                result.primaryMaxSpeedMps >= result.ghostMaxSpeedMps,
          ),
          row(
            'Avg Speed',
            UnitsFormatter.formatSpeed(result.primaryAvgSpeedMps, unit),
            UnitsFormatter.formatSpeed(result.ghostAvgSpeedMps, unit),
            primaryBetter:
                result.primaryAvgSpeedMps >= result.ghostAvgSpeedMps,
          ),
          row(
            'Run Time',
            UnitsFormatter.formatLapTime(result.primaryDurationSec),
            UnitsFormatter.formatLapTime(result.ghostDurationSec),
            primaryBetter: result.primaryDurationSec <= result.ghostDurationSec,
          ),
          if (pSprint != null || gSprint != null)
            row(
              unit == UnitSystem.metric ? '0-100 km/h' : '0-60 mph',
              pSprint != null ? '${pSprint.toStringAsFixed(1)}s' : '--',
              gSprint != null ? '${gSprint.toStringAsFixed(1)}s' : '--',
              primaryBetter: (pSprint != null && gSprint != null)
                  ? pSprint <= gSprint
                  : null,
            ),
          row(
            'Peak G',
            UnitsFormatter.formatGForce(pA.maxCombinedG),
            UnitsFormatter.formatGForce(gA.maxCombinedG),
            primaryBetter: pA.maxCombinedG >= gA.maxCombinedG,
          ),
          if (pA.maxLeanDeg >= 1.5 || gA.maxLeanDeg >= 1.5)
            row(
              'Peak Lean',
              UnitsFormatter.formatLeanAngle(pA.maxLeanDeg),
              UnitsFormatter.formatLeanAngle(gA.maxLeanDeg),
              primaryBetter: pA.maxLeanDeg >= gA.maxLeanDeg,
            ),
          row(
            'Smoothness',
            '${pA.smoothnessScore}/100',
            '${gA.smoothnessScore}/100',
            primaryBetter: pA.smoothnessScore >= gA.smoothnessScore,
          ),
        ],
      ),
    );
  }
}
