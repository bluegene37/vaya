import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
// Gene - Dec, 26, 2026: support ValueListenable scrub index and 4-mode chart (Speed, Elev, G-Force, Lean)
import 'package:flutter/foundation.dart';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/units_formatter.dart';
// Gene - Dec, 6, 2026: wrap telemetry chart in NeuSurface
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

// enum _ChartMetric { speed, elevation }
enum _ChartMetric { speed, elevation, gForce, lean }

class TelemetryChart extends StatefulWidget {
  const TelemetryChart({
    super.key,
    required this.samples,
    required this.unit,
    this.scrubIndex,
    this.scrubIndexListenable,
    this.onScrubIndex,
  });

  final List<TelemetrySample> samples;
  final UnitSystem unit;
  final int? scrubIndex;
  final ValueListenable<int?>? scrubIndexListenable;
  final ValueChanged<int?>? onScrubIndex;

  @override
  State<TelemetryChart> createState() => _TelemetryChartState();
}

class _TelemetryChartState extends State<TelemetryChart> {
  _ChartMetric _metric = _ChartMetric.speed;

  double _gForceForSample(int idx) {
    final s = widget.samples[idx];
    if (s.latG != null || s.lonG != null) {
      final gx = s.latG ?? 0.0;
      final gy = s.lonG ?? 0.0;
      return math.sqrt(gx * gx + gy * gy).clamp(0.0, 2.5);
    }
    if (idx == 0) return 0.0;
    final prev = widget.samples[idx - 1];
    final dt = (s.elapsedSec - prev.elapsedSec).toDouble();
    if (dt < 0.5 || dt > 10.0) return 0.0;
    return (((s.speedMps - prev.speedMps).abs() / dt) / 9.80665).clamp(0.0, 2.5);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.scrubIndexListenable != null) {
      return ValueListenableBuilder<int?>(
        valueListenable: widget.scrubIndexListenable!,
        builder: (context, idx, _) => _buildChart(context, idx),
      );
    }
    return _buildChart(context, widget.scrubIndex);
  }

  Widget _buildChart(BuildContext context, int? effectiveScrubIndex) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (widget.samples.length < 2) {
      return NeuSurface(
        style: NeuStyle.raised,
        borderRadius: 18,
        padding: const EdgeInsets.all(20),
        child: Text(
          'Not enough telemetry samples to plot a chart.',
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      );
    }

    final hasLean = widget.samples.any((s) => s.leanDeg != null);
    if (!hasLean && _metric == _ChartMetric.lean) {
      _metric = _ChartMetric.speed;
    }

    final semantic = VayaSemanticColors.of(context);
    final lineColor = switch (_metric) {
      _ChartMetric.speed => semantic.emerald,
      _ChartMetric.elevation => semantic.cobalt,
      _ChartMetric.gForce => semantic.peak,
      _ChartMetric.lean => semantic.warning,
    };

    final spots = <FlSpot>[];
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    var sumY = 0.0;

    for (var i = 0; i < widget.samples.length; i++) {
      final s = widget.samples[i];
      final double y = switch (_metric) {
        _ChartMetric.speed => UnitsFormatter.speedValue(s.speedMps, widget.unit),
        _ChartMetric.elevation => widget.unit == UnitSystem.metric
            ? s.altitudeM
            : s.altitudeM * 3.28084,
        _ChartMetric.gForce => _gForceForSample(i),
        _ChartMetric.lean => (s.leanDeg ?? 0.0).abs(),
      };
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      sumY += y;
      spots.add(FlSpot(i.toDouble(), y));
    }

    final avgY = sumY / widget.samples.length;
    final metricTitle = switch (_metric) {
      _ChartMetric.speed => 'Speed Trace',
      _ChartMetric.elevation => 'Elevation Profile',
      _ChartMetric.gForce => 'G-Force Load',
      _ChartMetric.lean => 'Lean Angle Trace',
    };
    final unitLabel = switch (_metric) {
      _ChartMetric.speed => UnitsFormatter.speedUnit(widget.unit),
      _ChartMetric.elevation => UnitsFormatter.altitudeUnit(widget.unit),
      _ChartMetric.gForce => 'G',
      _ChartMetric.lean => 'deg',
    };
    final chartSummary =
        '$metricTitle, ${widget.samples.length} samples, '
        'min ${minY.toStringAsFixed(_metric == _ChartMetric.gForce ? 2 : 0)} $unitLabel, '
        'avg ${avgY.toStringAsFixed(_metric == _ChartMetric.gForce ? 2 : 0)} $unitLabel, '
        'max ${maxY.toStringAsFixed(_metric == _ChartMetric.gForce ? 2 : 0)} $unitLabel.';

    if ((maxY - minY).abs() < 0.2) {
      maxY = minY + (_metric == _ChartMetric.gForce ? 1.0 : 10.0);
    }
    final padY = (maxY - minY) * 0.12;
    final chartMinY = _metric == _ChartMetric.elevation ? (minY - padY) : 0.0;
    final chartMaxY = maxY + padY;

    final activeSample = effectiveScrubIndex != null &&
            effectiveScrubIndex >= 0 &&
            effectiveScrubIndex < widget.samples.length
        ? widget.samples[effectiveScrubIndex]
        : null;
    final reservedAxisWidth =
        MediaQuery.textScalerOf(context).scale(42).clamp(40.0, 72.0);
    final sliderValue = (effectiveScrubIndex ?? 0)
        .clamp(0, widget.samples.length - 1)
        .toDouble();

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
            runSpacing: 8,
            children: [
              Text(
                metricTitle,
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              SegmentedButton<_ChartMetric>(
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(
                    value: _ChartMetric.speed,
                    label: Text('Speed'),
                  ),
                  ButtonSegment(
                    value: _ChartMetric.elevation,
                    label: Semantics(
                      label: 'Elevation',
                      excludeSemantics: true,
                      child: const Text('Elev'),
                    ),
                  ),
                  const ButtonSegment(
                    value: _ChartMetric.gForce,
                    label: Text('G'),
                  ),
                  if (hasLean)
                    const ButtonSegment(
                      value: _ChartMetric.lean,
                      label: Text('Lean'),
                    ),
                ],
                selected: {_metric},
                onSelectionChanged: (set) =>
                    setState(() => _metric = set.first),
              ),
            ],
          ),
          if (activeSample != null) ...[
            const SizedBox(height: 8),
            Text(
              '${UnitsFormatter.formatSpeed(activeSample.speedMps, widget.unit)}  •  '
              '${UnitsFormatter.formatAltitude(activeSample.altitudeM, widget.unit)}  •  '
              '${UnitsFormatter.formatGForce(_gForceForSample(effectiveScrubIndex!))}'
              '${activeSample.leanDeg != null ? '  •  ${UnitsFormatter.formatLeanAngle(activeSample.leanDeg!)}' : ''}  •  '
              '${UnitsFormatter.formatDistance(activeSample.distanceFromStartM, widget.unit)}',
              style: VayaTypography.tabularStyle(
                textTheme.labelMedium?.copyWith(
                  color: lineColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'Drag chart or use the slider to scrub route position',
              style: textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 12),
          Semantics(
            label: chartSummary,
            image: true,
            child: ExcludeSemantics(
              child: SizedBox(
                height: 180,
                child: LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: (spots.length - 1).toDouble(),
                    minY: chartMinY,
                    maxY: chartMaxY,
                    extraLinesData: ExtraLinesData(
                      verticalLines: [
                        if (effectiveScrubIndex != null)
                          VerticalLine(
                            x: effectiveScrubIndex.toDouble(),
                            color: lineColor.withValues(alpha: 0.75),
                            strokeWidth: 2,
                            dashArray: const [4, 3],
                          ),
                      ],
                    ),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: scheme.outlineVariant.withValues(alpha: 0.4),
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
                          reservedSize: reservedAxisWidth,
                          interval: math.max(
                            _metric == _ChartMetric.gForce ? 0.25 : 1.0,
                            (chartMaxY - chartMinY) / 3,
                          ),
                          getTitlesWidget: (val, _) => Text(
                            _metric == _ChartMetric.gForce
                                ? val.toStringAsFixed(1)
                                : val.round().toString(),
                            style: VayaTypography.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      enabled: true,
                      touchCallback: (event, response) {
                        if (widget.onScrubIndex == null) return;
                        if (!event.isInterestedForInteractions) {
                          return;
                        }
                        final touched = response?.lineBarSpots;
                        if (touched != null && touched.isNotEmpty) {
                          widget.onScrubIndex!(touched.first.spotIndex);
                        }
                      },
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipColor: (_) => scheme.surfaceContainerHighest,
                        getTooltipItems: (barSpots) {
                          return barSpots.map((spot) {
                            final idx = spot.spotIndex
                                .clamp(0, widget.samples.length - 1);
                            final sample = widget.samples[idx];
                            final text = switch (_metric) {
                              _ChartMetric.speed => UnitsFormatter.formatSpeed(
                                  sample.speedMps,
                                  widget.unit,
                                ),
                              _ChartMetric.elevation =>
                                UnitsFormatter.formatAltitude(
                                  sample.altitudeM,
                                  widget.unit,
                                ),
                              _ChartMetric.gForce => UnitsFormatter.formatGForce(
                                  _gForceForSample(idx),
                                ),
                              _ChartMetric.lean => UnitsFormatter.formatLeanAngle(
                                  sample.leanDeg ?? 0.0,
                                ),
                            };
                            return LineTooltipItem(
                              text,
                              TextStyle(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: true,
                        curveSmoothness: 0.2,
                        color: lineColor,
                        barWidth: 2.6,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: lineColor.withValues(alpha: 0.14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (widget.onScrubIndex != null) ...[
            const SizedBox(height: 6),
            Semantics(
              label: 'Scrub route position',
              child: Slider(
                value: sliderValue,
                min: 0,
                max: (widget.samples.length - 1).toDouble(),
                divisions: widget.samples.length > 1
                    ? widget.samples.length - 1
                    : 1,
                semanticFormatterCallback: (val) {
                  final idx = val.round().clamp(0, widget.samples.length - 1);
                  final s = widget.samples[idx];
                  return '${UnitsFormatter.formatSpeed(s.speedMps, widget.unit)}, '
                      '${UnitsFormatter.formatAltitude(s.altitudeM, widget.unit)}, '
                      '${UnitsFormatter.formatDistance(s.distanceFromStartM, widget.unit)}';
                },
                onChanged: (val) => widget.onScrubIndex!(val.round()),
              ),
            ),
          ],
        ],
      ),
    );
  }
  /*
    final lineColor =
        isSpeed ? VayaColors.electricEmerald : VayaColors.electricCobalt;
    final spots = <FlSpot>[];
    var minY = double.infinity;
    var maxY = double.negativeInfinity;

    for (var i = 0; i < widget.samples.length; i++) {
      final s = widget.samples[i];
      final y = isSpeed
          ? UnitsFormatter.speedValue(s.speedMps, widget.unit)
          : (widget.unit == UnitSystem.metric
              ? s.altitudeM
              : s.altitudeM * 3.28084);
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      spots.add(FlSpot(i.toDouble(), y));
    }

    if ((maxY - minY).abs() < 1) {
      maxY = minY + 10;
    }
    final padY = (maxY - minY) * 0.12;
    final chartMinY = isSpeed ? 0.0 : (minY - padY);
    final chartMaxY = maxY + padY;

    final activeSample = widget.scrubIndex != null &&
            widget.scrubIndex! >= 0 &&
            widget.scrubIndex! < widget.samples.length
        ? widget.samples[widget.scrubIndex!]
        : null;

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
                  isSpeed ? 'Speed Trace' : 'Elevation Profile',
                  style:
                      textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                SegmentedButton<_ChartMetric>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment(
                      value: _ChartMetric.speed,
                      label: Text('Speed'),
                    ),
                    ButtonSegment(
                      value: _ChartMetric.elevation,
                      label: Text('Elev'),
                    ),
                  ],
                  selected: {_metric},
                  onSelectionChanged: (set) =>
                      setState(() => _metric = set.first),
                ),
              ],
            ),
            if (activeSample != null) ...[
              const SizedBox(height: 8),
              Text(
                '${UnitsFormatter.formatSpeed(activeSample.speedMps, widget.unit)}  •  '
                '${UnitsFormatter.formatAltitude(activeSample.altitudeM, widget.unit)}  •  '
                '${UnitsFormatter.formatDistance(activeSample.distanceFromStartM, widget.unit)}',
                style: VayaTypography.tabularStyle(
                  textTheme.labelMedium?.copyWith(
                    color: lineColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                'Drag chart to scrub route position',
                style: textTheme.labelSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (spots.length - 1).toDouble(),
                  minY: chartMinY,
                  maxY: chartMaxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: scheme.outlineVariant.withValues(alpha: 0.4),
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
                        reservedSize: 40,
                        interval: math.max(1, (chartMaxY - chartMinY) / 3),
                        getTitlesWidget: (val, _) => Text(
                          val.round().toString(),
                          style: VayaTypography.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    enabled: true,
                    touchCallback: (event, response) {
                      if (widget.onScrubIndex == null) return;
                      if (!event.isInterestedForInteractions) {
                        return;
                      }
                      final touched = response?.lineBarSpots;
                      if (touched != null && touched.isNotEmpty) {
                        widget.onScrubIndex!(touched.first.spotIndex);
                      }
                    },
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => scheme.surfaceContainerHighest,
                      getTooltipItems: (barSpots) {
                        return barSpots.map((spot) {
                          final idx = spot.spotIndex
                              .clamp(0, widget.samples.length - 1);
                          final sample = widget.samples[idx];
                          final text = isSpeed
                              ? UnitsFormatter.formatSpeed(
                                  sample.speedMps,
                                  widget.unit,
                                )
                              : UnitsFormatter.formatAltitude(
                                  sample.altitudeM,
                                  widget.unit,
                                );
                          return LineTooltipItem(
                            text,
                            TextStyle(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          );
                        }).toList();
                      },
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      curveSmoothness: 0.2,
                      color: lineColor,
                      barWidth: 2.6,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: lineColor.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
      ),
    );
  }
  */
}
