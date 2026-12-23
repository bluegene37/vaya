// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
// Gene - Dec, 6, 2026: use soft neumorphic surface theme for status badges
import 'package:vaya/core/theme/vaya_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool compact;

  // Gene - Dec, 23, 2026: adjust badge text color so light and dark pills meet 4.5:1 contrast
  Color _readableForeground(Color tint, Color bg, Brightness brightness) {
    if (_contrastRatio(tint, bg) >= 4.7) return tint;
    final target = brightness == Brightness.dark
        ? Colors.white
        : const Color(0xFF0D141F);
    for (var step = 1; step <= 10; step++) {
      final candidate = Color.lerp(tint, target, step * 0.1)!;
      if (_contrastRatio(candidate, bg) >= 4.7) return candidate;
    }
    return target;
  }

  double _contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final lighter = la > lb ? la : lb;
    final darker = la > lb ? lb : la;
    return (lighter + 0.05) / (darker + 0.05);
  }

  @override
  Widget build(BuildContext context) {
    final neu = VayaNeuTheme.of(context);
    final brightness = Theme.of(context).brightness;
    final bgColor = Color.alphaBlend(color.withValues(alpha: 0.14), neu.base);
    final fgColor = _readableForeground(color, bgColor, brightness);
    // Gene - Dec, 6, 2026: sculpt pill badge with soft slate shadow and tinted rim
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fgColor.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: neu.darkShadow.withValues(alpha: 0.55),
            offset: const Offset(2, 2),
            blurRadius: 5,
          ),
          BoxShadow(
            color: neu.lightShadow.withValues(alpha: 0.35),
            offset: const Offset(-2, -2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 13, color: fgColor),
            const SizedBox(width: 4),
          ] else ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fgColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w700,
                color: fgColor,
                letterSpacing: 0.2,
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
    final neu = VayaNeuTheme.of(context);
    // Gene - Dec, 6, 2026: sculpt pill badge with soft slate shadow and tinted rim
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: 0.14), neu.base),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: neu.darkShadow.withValues(alpha: 0.55),
            offset: const Offset(2, 2),
            blurRadius: 5,
          ),
          BoxShadow(
            color: neu.lightShadow.withValues(alpha: 0.35),
            offset: const Offset(-2, -2),
            blurRadius: 4,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 13, color: color),
            const SizedBox(width: 4),
          ] else ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
  */
}
