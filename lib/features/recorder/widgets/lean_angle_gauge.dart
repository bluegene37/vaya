import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/units_formatter.dart';

// Gene - Dec, 26, 2026: motorcycle lean angle artificial horizon gauge with left/right peak markers
class LeanAngleGauge extends StatelessWidget {
  const LeanAngleGauge({
    super.key,
    required this.leanDeg,
    required this.peakLeftDeg,
    required this.peakRightDeg,
    this.size = 116,
  });

  final double leanDeg;
  final double peakLeftDeg;
  final double peakRightDeg;
  final double size;

  @override
  Widget build(BuildContext context) {
    final neu = VayaNeuTheme.of(context);
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final absLean = leanDeg.abs();
    final activeColor = absLean >= 42
        ? semantic.peak
        : absLean >= 25
            ? semantic.warning
            : semantic.emerald;
    final dir = leanDeg < -1.5
        ? 'L '
        : leanDeg > 1.5
            ? 'R '
            : '';

    return Semantics(
      label:
          'Lean angle $dir${UnitsFormatter.formatLeanAngle(leanDeg)}, max left ${UnitsFormatter.formatLeanAngle(peakLeftDeg)}, max right ${UnitsFormatter.formatLeanAngle(peakRightDeg)}',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [neu.convexStart, neu.convexEnd],
              ),
              border: Border.all(color: neu.rimColor.withValues(alpha: 0.4)),
              boxShadow: [
                BoxShadow(
                  color: neu.lightShadow.withValues(alpha: 0.55),
                  offset: const Offset(-3, -3),
                  blurRadius: 8,
                ),
                BoxShadow(
                  color: neu.darkShadow.withValues(alpha: 0.8),
                  offset: const Offset(4, 4),
                  blurRadius: 10,
                ),
              ],
            ),
            padding: const EdgeInsets.all(6),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: neu.inset,
                border: Border.all(
                  color: neu.darkShadow.withValues(alpha: 0.45),
                ),
              ),
              child: CustomPaint(
                painter: _LeanAnglePainter(
                  leanDeg: leanDeg,
                  peakLeftDeg: peakLeftDeg,
                  peakRightDeg: peakRightDeg,
                  trackColor: scheme.outline.withValues(alpha: 0.55),
                  activeColor: activeColor,
                  peakColor: semantic.peak,
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      '$dir${UnitsFormatter.formatLeanAngle(leanDeg)}',
                      style: VayaTypography.tabularStyle(
                        Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: activeColor,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'L ${UnitsFormatter.formatLeanAngle(peakLeftDeg)} · R ${UnitsFormatter.formatLeanAngle(peakRightDeg)}',
            style: VayaTypography.tabularStyle(
              Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeanAnglePainter extends CustomPainter {
  _LeanAnglePainter({
    required this.leanDeg,
    required this.peakLeftDeg,
    required this.peakRightDeg,
    required this.trackColor,
    required this.activeColor,
    required this.peakColor,
  });

  final double leanDeg;
  final double peakLeftDeg;
  final double peakRightDeg;
  final Color trackColor;
  final Color activeColor;
  final Color peakColor;

  static const double _maxDeg = 60.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Top arc spanning -60 deg to +60 deg around vertical (-pi/2).
    const startAngle = (-math.pi / 2) - (_maxDeg * math.pi / 180);
    const totalSweep = (_maxDeg * 2) * math.pi / 180;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);

    // Tick marks every 15 degrees.
    for (final deg in const [-60, -45, -30, -15, 0, 15, 30, 45, 60]) {
      final a = (-math.pi / 2) + (deg * math.pi / 180);
      final inner = radius - (deg == 0 ? 10 : 6);
      canvas.drawLine(
        Offset(center.dx + inner * math.cos(a), center.dy + inner * math.sin(a)),
        Offset(
          center.dx + (radius + 2) * math.cos(a),
          center.dy + (radius + 2) * math.sin(a),
        ),
        Paint()
          ..color = trackColor
          ..strokeWidth = deg == 0 ? 2.0 : 1.1,
      );
    }

    // Active sweep from top center (0 deg) to current lean angle.
    final clamped = leanDeg.clamp(-_maxDeg, _maxDeg);
    if (clamped.abs() > 0.8) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        clamped * math.pi / 180,
        false,
        Paint()
          ..color = activeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );
    }

    // Peak left & right indicator dots on arc.
    if (peakLeftDeg > 2) {
      final a = (-math.pi / 2) - (peakLeftDeg.clamp(0, _maxDeg) * math.pi / 180);
      canvas.drawCircle(
        Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a)),
        3.5,
        Paint()..color = peakColor,
      );
    }
    if (peakRightDeg > 2) {
      final a = (-math.pi / 2) + (peakRightDeg.clamp(0, _maxDeg) * math.pi / 180);
      canvas.drawCircle(
        Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a)),
        3.5,
        Paint()..color = peakColor,
      );
    }

    // Tilted motorcycle horizon bar in center.
    final tiltRad = clamped * math.pi / 180;
    final halfBar = radius * 0.45;
    final p1 = Offset(
      center.dx - halfBar * math.cos(tiltRad),
      center.dy - halfBar * math.sin(tiltRad),
    );
    final p2 = Offset(
      center.dx + halfBar * math.cos(tiltRad),
      center.dy + halfBar * math.sin(tiltRad),
    );
    canvas.drawLine(
      p1,
      p2,
      Paint()
        ..color = activeColor
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 3.2, Paint()..color = activeColor);
  }

  @override
  bool shouldRepaint(covariant _LeanAnglePainter oldDelegate) {
    return oldDelegate.leanDeg != leanDeg ||
        oldDelegate.peakLeftDeg != peakLeftDeg ||
        oldDelegate.peakRightDeg != peakRightDeg ||
        oldDelegate.activeColor != activeColor;
  }
}
