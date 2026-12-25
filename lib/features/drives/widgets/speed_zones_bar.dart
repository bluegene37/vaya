// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/speed_color_ramp.dart';
// Gene - Dec, 6, 2026: wrap speed zones in raised neumorphic card and inset bar
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/domain/models/drive.dart';
// Gene - Dec, 25, 2026: format speed zone legends in metric or imperial and use light-safe contrast
import 'package:vaya/domain/models/enums.dart';

class SpeedZonesBar extends StatelessWidget {
  const SpeedZonesBar({
    super.key,
    required this.samples,
    this.unit = UnitSystem.metric,
  });

  final List<TelemetrySample> samples;
  final UnitSystem unit;

  @override
  Widget build(BuildContext context) {
    final pct = SpeedColorRamp.computeZonePercentages(samples);
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final textTheme = Theme.of(context).textTheme;

    final summary = SpeedBand.values
        .map(
          (b) =>
              '${b.label} ${b.rangeLabelFor(unit)} ${((pct[b] ?? 0) * 100).round()}%',
        )
        .join(', ');
    final activeBands = [
      for (final band in SpeedBand.values)
        if ((pct[band] ?? 0) > 0) band,
    ];

    // Gene - Dec, 23, 2026: include speed range labels and single summary for screen readers
    return Semantics(
      container: true,
      label: samples.isEmpty
          ? 'Speed zones, no samples recorded'
          : 'Speed zones: $summary',
      excludeSemantics: true,
      child: NeuSurface(
        style: NeuStyle.raised,
        borderRadius: 18,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Speed Zones',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            NeuSurface(
              style: NeuStyle.inset,
              borderRadius: 8,
              padding: const EdgeInsets.all(2),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 10,
                  child: Row(
                    children: [
                      for (var i = 0; i < activeBands.length; i++)
                        Expanded(
                          flex: ((pct[activeBands[i]] ?? 0) * 1000)
                              .round()
                              .clamp(1, 1000),
                          child: Container(
                            decoration: BoxDecoration(
                              color: activeBands[i].displayColor(brightness),
                              border: i < activeBands.length - 1
                                  ? Border(
                                      right: BorderSide(
                                        color: scheme.surface,
                                        width: 1.5,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      if (samples.isEmpty)
                        Expanded(
                          child: Container(color: scheme.surfaceContainerHighest),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                for (final band in SpeedBand.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: band.displayColor(brightness),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${band.label} (${band.rangeLabelFor(unit)}) ${((pct[band] ?? 0) * 100).round()}%',
                          style: VayaTypography.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    /*
    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Speed Zones',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          NeuSurface(
            style: NeuStyle.inset,
            borderRadius: 8,
            padding: const EdgeInsets.all(2),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    for (final band in SpeedBand.values)
                      if ((pct[band] ?? 0) > 0)
                        Expanded(
                          flex: ((pct[band] ?? 0) * 1000).round().clamp(1, 1000),
                          child: Container(color: band.color),
                        ),
                    if (samples.isEmpty)
                      Expanded(
                        child: Container(color: scheme.surfaceContainerHighest),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final band in SpeedBand.values)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: band.color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${band.label} ${((pct[band] ?? 0) * 100).round()}%',
                      style: VayaTypography.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
    */
  }
}
