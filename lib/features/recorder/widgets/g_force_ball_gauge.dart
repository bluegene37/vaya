import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/data/services/imu_telemetry_service.dart';

// Gene - Dec, 26, 2026: live G-force friction circle (G-Ball) gauge with fading trail
class GForceBallGauge extends StatelessWidget {
  const GForceBallGauge({
    super.key,
    required this.latG,
    required this.lonG,
    required this.peakG,
    this.trail = const [],
    this.size = 116,
    this.maxScaleG = 1.5,
  });

  final double latG;
  final double lonG;
  final double peakG;
  final List<ImuTrailPoint> trail;
  final double size;
  final double maxScaleG;

  @override
  Widget build(BuildContext context) {
    final neu = VayaNeuTheme.of(context);
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final combined = math.sqrt(latG * latG + lonG * lonG);
    final dotColor = combined >= 0.9
        ? semantic.peak
        : combined >= 0.5
            ? semantic.warning
            : semantic.emerald;

    return Semantics(
      label:
          'G-Force ${UnitsFormatter.formatGForce(combined)}, peak ${UnitsFormatter.formatGForce(peakG)}',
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
                painter: _GForceBallPainter(
                  latG: latG,
                  lonG: lonG,
                  trail: trail,
                  maxScaleG: maxScaleG,
                  ringColor: scheme.outline.withValues(alpha: 0.5),
                  dotColor: dotColor,
                  trailColor: semantic.cobalt,
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Text(
                      UnitsFormatter.formatGForce(combined),
                      style: VayaTypography.tabularStyle(
                        Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                              color: dotColor,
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
            'PK ${UnitsFormatter.formatGForce(peakG)}',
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

class _GForceBallPainter extends CustomPainter {
  _GForceBallPainter({
    required this.latG,
    required this.lonG,
    required this.trail,
    required this.maxScaleG,
    required this.ringColor,
    required this.dotColor,
    required this.trailColor,
  });

  final double latG;
  final double lonG;
  final List<ImuTrailPoint> trail;
  final double maxScaleG;
  final Color ringColor;
  final Color dotColor;
  final Color trailColor;

  Offset _toOffset(double gx, double gy, Offset center, double radius) {
    final nx = (gx / maxScaleG).clamp(-1.0, 1.0);
    // Braking (negative lonG) pushes ball forward (up), acceleration pushes back (down).
    final ny = (gy / maxScaleG).clamp(-1.0, 1.0);
    final mag = math.sqrt(nx * nx + ny * ny);
    final scale = mag > 1.0 ? 1.0 / mag : 1.0;
    return Offset(
      center.dx + nx * scale * radius,
      center.dy + ny * scale * radius,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;

    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // 0.5G, 1.0G, 1.5G target rings.
    for (final frac in const [0.33, 0.66, 1.0]) {
      canvas.drawCircle(center, radius * frac, ringPaint);
    }

    // Crosshairs.
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      ringPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      ringPaint,
    );

    // Fading G-trail.
    if (trail.length >= 2) {
      for (var i = 1; i < trail.length; i++) {
        final alpha = (i / trail.length) * 0.65;
        final p1 = _toOffset(trail[i - 1].latG, trail[i - 1].lonG, center, radius);
        final p2 = _toOffset(trail[i].latG, trail[i].lonG, center, radius);
        final segPaint = Paint()
          ..color = trailColor.withValues(alpha: alpha)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p1, p2, segPaint);
      }
    }

    // Current G vector line + glowing ball.
    final ballPos = _toOffset(latG, lonG, center, radius);
    canvas.drawLine(
      center,
      ballPos,
      Paint()
        ..color = dotColor.withValues(alpha: 0.45)
        ..strokeWidth = 1.8,
    );
    canvas.drawCircle(
      ballPos,
      8.0,
      Paint()..color = dotColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      ballPos,
      4.8,
      Paint()..color = dotColor,
    );
  }

  @override
  bool shouldRepaint(covariant _GForceBallPainter oldDelegate) {
    return oldDelegate.latG != latG ||
        oldDelegate.lonG != lonG ||
        oldDelegate.trail.length != trail.length ||
        oldDelegate.dotColor != dotColor;
  }
}
