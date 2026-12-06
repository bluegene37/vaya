// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/speed_color_ramp.dart';
import 'package:vaya/domain/models/drive.dart';

class SpeedZonesBar extends StatelessWidget {
  const SpeedZonesBar({super.key, required this.samples});

  final List<TelemetrySample> samples;

  @override
  Widget build(BuildContext context) {
    final pct = SpeedColorRamp.computeZonePercentages(samples);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Speed Zones',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 12,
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
      ),
    );
  }
}
