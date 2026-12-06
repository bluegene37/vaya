import 'dart:math' as math;
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/speed_color_ramp.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/domain/models/enums.dart';

class SpeedometerGauge extends StatelessWidget {
  const SpeedometerGauge({
    super.key,
    required this.speedMps,
    required this.maxSpeedMps,
    required this.unit,
    this.size = 152,
  });

  final double speedMps;
  final double maxSpeedMps;
  final UnitSystem unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final activeColor = SpeedColorRamp.colorForSpeed(speedMps);
    final speedStr = UnitsFormatter.formatSpeed(
      speedMps,
      unit,
      includeUnit: false,
    );
    final unitStr = UnitsFormatter.speedUnit(unit).toUpperCase();
    // Scale arc up to 240 km/h (66.7 m/s) or higher if user exceeds it.
    final fullScaleMps = math.max(66.7, maxSpeedMps * 1.1);

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SpeedometerArcPainter(
          progress: (speedMps / fullScaleMps).clamp(0.0, 1.0),
          peakProgress: (maxSpeedMps / fullScaleMps).clamp(0.0, 1.0),
          activeColor: activeColor,
          trackColor: scheme.surfaceContainerHighest,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                speedStr,
                style: VayaTypography.tabularStyle(
                  Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.5,
                        height: 1.0,
                      ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                unitStr,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: activeColor,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.4,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeedometerArcPainter extends CustomPainter {
  _SpeedometerArcPainter({
    required this.progress,
    required this.peakProgress,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final double peakProgress;
  final Color activeColor;
  final Color trackColor;

  static const _startAngle = 150.0 * (math.pi / 180.0);
  static const _totalSweep = 240.0 * (math.pi / 180.0);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 10;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, _startAngle, _totalSweep, false, trackPaint);

    if (progress > 0.005) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        _startAngle,
        _totalSweep * progress,
        false,
        activePaint,
      );
    }

    if (peakProgress > 0.01) {
      final peakAngle = _startAngle + _totalSweep * peakProgress;
      final marker = Offset(
        center.dx + radius * math.cos(peakAngle),
        center.dy + radius * math.sin(peakAngle),
      );
      canvas.drawCircle(
        marker,
        4.5,
        Paint()..color = VayaColors.speedPeak,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedometerArcPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.peakProgress != peakProgress ||
        oldDelegate.activeColor != activeColor;
  }
}
