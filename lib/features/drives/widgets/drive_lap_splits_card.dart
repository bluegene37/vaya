import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/domain/models/enums.dart';

// Gene - Dec, 26, 2026: Track Day lap and 3-sector breakdown table with lap highlight and compare action
class DriveLapSplitsCard extends StatelessWidget {
  const DriveLapSplitsCard({
    super.key,
    required this.laps,
    this.bestLap,
    this.theoreticalBestSec,
    required this.unit,
    this.selectedLapNumber,
    required this.onSelectLap,
    this.onCompareLaps,
  });

  final List<LapSummary> laps;
  final LapSummary? bestLap;
  final double? theoreticalBestSec;
  final UnitSystem unit;
  final int? selectedLapNumber;
  final ValueChanged<int?> onSelectLap;
  final void Function(int lapA, int lapB)? onCompareLaps;

  @override
  Widget build(BuildContext context) {
    if (laps.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;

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
                'Lap & Sector Breakdown',
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (bestLap != null)
                StatusBadge(
                  label:
                      'Best L${bestLap!.lapNumber} · ${UnitsFormatter.formatLapTime(bestLap!.durationSec)}',
                  color: VayaColors.electricEmerald,
                  icon: Icons.emoji_events_rounded,
                  compact: true,
                ),
            ],
          ),
          if (theoreticalBestSec != null) ...[
            const SizedBox(height: 6),
            Text(
              'Theoretical Best (S1+S2+S3): ${UnitsFormatter.formatLapTime(theoreticalBestSec!)}',
              style: VayaTypography.tabularStyle(
                textTheme.labelMedium?.copyWith(
                  color: semantic.cobalt,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (final lap in laps) ...[
            Builder(
              builder: (context) {
                final isBest = bestLap?.lapNumber == lap.lapNumber;
                final isSelected = selectedLapNumber == lap.lapNumber;
                final deltaFromBest = bestLap != null && !isBest
                    ? lap.durationSec - bestLap!.durationSec
                    : null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onSelectLap(isSelected ? null : lap.lapNumber),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: isSelected
                              ? semantic.warning.withValues(alpha: 0.14)
                              : scheme.surfaceContainerHighest
                                  .withValues(alpha: 0.35),
                          border: isSelected
                              ? Border.all(color: semantic.warning, width: 1.5)
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'Lap ${lap.lapNumber}',
                                      style: textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: isBest
                                            ? semantic.emerald
                                            : scheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      UnitsFormatter.formatLapTime(
                                        lap.durationSec,
                                      ),
                                      style: VayaTypography.tabularStyle(
                                        textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Wrap(
                                  spacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (deltaFromBest != null)
                                      Text(
                                        UnitsFormatter.formatDeltaSec(
                                          deltaFromBest,
                                        ),
                                        style: VayaTypography.tabularStyle(
                                          textTheme.labelMedium?.copyWith(
                                            color: semantic.peak,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      )
                                    else if (isBest)
                                      Text(
                                        'FASTEST',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: semantic.emerald,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    Text(
                                      UnitsFormatter.formatSpeed(
                                        lap.maxSpeedMps,
                                        unit,
                                      ),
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
                            if (lap.sectorTimesSec.length >= 3) ...[
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 12,
                                runSpacing: 2,
                                children: [
                                  for (var s = 0; s < 3; s++)
                                    Text(
                                      'S${s + 1} ${UnitsFormatter.formatLapTime(lap.sectorTimesSec[s])}',
                                      style: VayaTypography.tabularStyle(
                                        textTheme.labelSmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
          if (laps.length >= 2 && onCompareLaps != null && bestLap != null) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: () {
                final otherLap = (selectedLapNumber != null &&
                        selectedLapNumber != bestLap!.lapNumber)
                    ? selectedLapNumber!
                    : laps
                        .firstWhere((l) => l.lapNumber != bestLap!.lapNumber)
                        .lapNumber;
                onCompareLaps!(bestLap!.lapNumber, otherLap);
              },
              icon: const Icon(Icons.compare_arrows_rounded, size: 18),
              label: Text(
                selectedLapNumber != null &&
                        selectedLapNumber != bestLap!.lapNumber
                    ? 'Compare Best Lap vs Lap $selectedLapNumber'
                    : 'Compare Best Lap vs Lap ${laps.firstWhere((l) => l.lapNumber != bestLap!.lapNumber).lapNumber}',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
