import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/units_formatter.dart';
// Gene - Dec, 6, 2026: wrap telemetry chart in NeuSurface
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';

enum _ChartMetric { speed, elevation }

class TelemetryChart extends StatefulWidget {
  const TelemetryChart({
    super.key,
    required this.samples,
    required this.unit,
    this.scrubIndex,
    this.onScrubIndex,
  });

  final List<TelemetrySample> samples;
  final UnitSystem unit;
  final int? scrubIndex;
  final ValueChanged<int?>? onScrubIndex;

  @override
  State<TelemetryChart> createState() => _TelemetryChartState();
}

class _TelemetryChartState extends State<TelemetryChart> {
  _ChartMetric _metric = _ChartMetric.speed;

  @override
  Widget build(BuildContext context) {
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

    final isSpeed = _metric == _ChartMetric.speed;
    // Gene - Dec, 6, 2026: use electricEmerald and electricCobalt for chart traces
    /*
    final lineColor =
        isSpeed ? VayaColors.racingOrange : VayaColors.telemetryCyan;
    */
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
}
