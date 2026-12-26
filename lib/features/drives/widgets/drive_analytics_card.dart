import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/drive_telemetry_analyzer.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 26, 2026: extended motorsport analytics card with rolling sprints, braking, lean/G peaks, and event jumps
class DriveAnalyticsCard extends StatelessWidget {
  const DriveAnalyticsCard({
    super.key,
    required this.analytics,
    required this.unit,
    this.onJumpToEvent,
  });

  final DriveAnalytics analytics;
  final UnitSystem unit;
  final ValueChanged<TelemetryEventPin>? onJumpToEvent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) >= 1.4;
    final sprint = unit == UnitSystem.metric
        ? analytics.zeroToHundredKmh
        : analytics.zeroToSixtyMph;
    final rolling = unit == UnitSystem.metric
        ? analytics.hundredToTwoHundredKmh
        : analytics.sixtyToOneThirtyMph;
    final braking = unit == UnitSystem.metric
        ? analytics.brakingHundredToZero
        : analytics.brakingSixtyToZero;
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
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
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
          // Launch & acceleration benchmarks row.
          _MetricRow(
            isLargeText: isLargeText,
            cells: [
              _AnalyticsCell(
                label: unit == UnitSystem.metric ? '0-100 KM/H' : '0-60 MPH',
                value: sprint != null
                    ? '${sprint.durationSec.toStringAsFixed(1)}s'
                    : '--',
                accent: semantic.emerald,
              ),
              _AnalyticsCell(
                label: unit == UnitSystem.metric ? '100-200' : '60-130',
                value: rolling != null
                    ? '${rolling.durationSec.toStringAsFixed(1)}s'
                    : '--',
                accent: semantic.cobalt,
              ),
              _AnalyticsCell(
                label: '1/8 MILE',
                value: analytics.eighthMile != null
                    ? '${analytics.eighthMile!.durationSec.toStringAsFixed(1)}s'
                    : '--',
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
          // Peak G-forces & braking benchmarks row.
          _MetricRow(
            isLargeText: isLargeText,
            cells: [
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
              _AnalyticsCell(
                label: 'PEAK LAT G',
                value: UnitsFormatter.formatGForce(analytics.maxLateralG),
                accent: semantic.warning,
              ),
              _AnalyticsCell(
                label: unit == UnitSystem.metric ? '100-0 BRAKE' : '60-0 BRAKE',
                value: braking != null
                    ? UnitsFormatter.formatShortDistance(
                        braking.distanceMeters,
                        unit,
                      )
                    : '--',
              ),
            ],
          ),
          if (analytics.maxLeanDeg >= 1.5 || analytics.maxCombinedG > 0.1) ...[
            const SizedBox(height: 10),
            _MetricRow(
              isLargeText: isLargeText,
              cells: [
                _AnalyticsCell(
                  label: 'COMBINED G',
                  value: UnitsFormatter.formatGForce(analytics.maxCombinedG),
                  accent: semantic.emerald,
                ),
                _AnalyticsCell(
                  label: 'MAX LEAN L',
                  value: analytics.maxLeftLeanDeg >= 1.0
                      ? UnitsFormatter.formatLeanAngle(analytics.maxLeftLeanDeg)
                      : '--',
                ),
                _AnalyticsCell(
                  label: 'MAX LEAN R',
                  value: analytics.maxRightLeanDeg >= 1.0
                      ? UnitsFormatter.formatLeanAngle(
                          analytics.maxRightLeanDeg,
                        )
                      : '--',
                ),
              ],
            ),
          ],
          if (analytics.events.isNotEmpty && onJumpToEvent != null) ...[
            const SizedBox(height: 12),
            Text(
              'Jump to Telemetry Moment',
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final pin in analytics.events)
                  ActionChip(
                    avatar: Icon(
                      switch (pin.kind) {
                        TelemetryEventKind.peakSpeed => Icons.bolt_rounded,
                        TelemetryEventKind.hardestBrake => Icons.south_rounded,
                        TelemetryEventKind.hardestLaunch => Icons.north_rounded,
                        TelemetryEventKind.sharpestApex =>
                          Icons.turn_sharp_right_rounded,
                        TelemetryEventKind.bestSprintStart =>
                          Icons.timer_rounded,
                      },
                      size: 16,
                    ),
                    label: Text('${pin.label} · ${pin.valueLabel}'),
                    onPressed: () => onJumpToEvent!(pin),
                  ),
              ],
            ),
          ],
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

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.isLargeText,
    required this.cells,
  });

  final bool isLargeText;
  final List<_AnalyticsCell> cells;

  @override
  Widget build(BuildContext context) {
    if (isLargeText && cells.length > 2) {
      return Column(
        children: [
          Row(children: cells.take(2).toList()),
          const SizedBox(height: 8),
          Row(children: cells.skip(2).toList()),
        ],
      );
    }
    return Row(children: cells);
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
