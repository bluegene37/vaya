import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/lap_timer_engine.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/neu_surface.dart';

// Gene - Dec, 26, 2026: live Track Day lap timer strip with bidirectional delta-to-best bar
class LapTimerHudStrip extends StatelessWidget {
  const LapTimerHudStrip({
    super.key,
    required this.lapNumber,
    required this.currentLapElapsedSec,
    this.liveDeltaSec,
    this.bestLap,
    required this.hasGate,
    required this.onDropGate,
  });

  final int lapNumber;
  final double currentLapElapsedSec;
  final double? liveDeltaSec;
  final LapSummary? bestLap;
  final bool hasGate;
  final VoidCallback onDropGate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final delta = liveDeltaSec;
    final isAhead = delta != null && delta <= 0;
    final deltaColor = delta == null
        ? scheme.onSurfaceVariant
        : (isAhead ? semantic.emerald : semantic.peak);

    return NeuSurface(
      style: NeuStyle.inset,
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: semantic.emerald.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  hasGate ? 'LAP $lapNumber' : 'NO GATE',
                  style: textTheme.labelSmall?.copyWith(
                    color: semantic.emerald,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasGate
                          ? UnitsFormatter.formatLapTime(currentLapElapsedSec)
                          : 'Set start/finish line',
                      style: VayaTypography.tabularStyle(
                        textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (bestLap != null)
                      Text(
                        'Best L${bestLap!.lapNumber}: ${UnitsFormatter.formatLapTime(bestLap!.durationSec)}',
                        style: VayaTypography.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (delta != null) ...[
                Text(
                  UnitsFormatter.formatDeltaSec(delta),
                  style: VayaTypography.tabularStyle(
                    textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: deltaColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                tooltip: hasGate ? 'Reset start/finish gate' : 'Drop start/finish gate',
                onPressed: onDropGate,
                icon: Icon(
                  Icons.flag_rounded,
                  color: hasGate ? semantic.emerald : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (delta != null) ...[
            const SizedBox(height: 6),
            _LiveDeltaBar(
              deltaSec: delta,
              aheadColor: semantic.emerald,
              behindColor: semantic.peak,
              trackColor: scheme.outline.withValues(alpha: 0.35),
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveDeltaBar extends StatelessWidget {
  const _LiveDeltaBar({
    required this.deltaSec,
    required this.aheadColor,
    required this.behindColor,
    required this.trackColor,
  });

  final double deltaSec;
  final Color aheadColor;
  final Color behindColor;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    // Full bar deflection at +/- 3.0 seconds.
    final norm = (deltaSec.abs() / 3.0).clamp(0.0, 1.0);
    final isAhead = deltaSec <= 0;

    return Semantics(
      label: isAhead
          ? '${deltaSec.abs().toStringAsFixed(2)} seconds faster than best lap'
          : '${deltaSec.abs().toStringAsFixed(2)} seconds slower than best lap',
      excludeSemantics: true,
      child: SizedBox(
        height: 8,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final halfWidth = constraints.maxWidth / 2;
            final fillWidth = halfWidth * norm;
            return Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: trackColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Positioned(
                  left: isAhead ? halfWidth - fillWidth : halfWidth,
                  width: fillWidth,
                  height: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      color: isAhead ? aheadColor : behindColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Container(
                  width: 2,
                  height: 8,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
