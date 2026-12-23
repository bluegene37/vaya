import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';

// Gene - Dec, 8, 2026: render minimal vector V mark instead of raster road-dial asset
class VayaLogoMark extends StatelessWidget {
  const VayaLogoMark({
    super.key,
    this.size = 32,
    this.borderRadius = 8,
    this.showBackground = true,
    this.monochromeColor,
    // Gene - Dec, 23, 2026: skip redundant logo announcement next to text titles
    this.excludeFromSemantics = false,
  });

  final double size;
  final double borderRadius;
  final bool showBackground;
  final Color? monochromeColor;
  final bool excludeFromSemantics;

  /*
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.asset(
        'assets/branding/vaya_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
  */

  @override
  Widget build(BuildContext context) {
    // Gene - Dec, 20, 2026: use deeper accents when transparent on light surfaces
    final useLightAccents = monochromeColor == null &&
        !showBackground &&
        Theme.of(context).brightness == Brightness.light;
    final emeraldColor = monochromeColor ??
        (useLightAccents ? VayaColors.deepEmerald : VayaColors.electricEmerald);
    final cobaltColor = monochromeColor ??
        (useLightAccents ? VayaColors.deepCobalt : VayaColors.electricCobalt);

    final mark = SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _VayaLogoPainter(
          emeraldColor: emeraldColor,
          cobaltColor: cobaltColor,
        ),
      ),
    );

    final content = showBackground
        ? Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: VayaColors.darkCanvas,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: VayaColors.darkSurfaceHighest,
                width: 1,
              ),
            ),
            child: mark,
          )
        : mark;

    if (excludeFromSemantics) {
      return ExcludeSemantics(child: content);
    }

    return Semantics(
      label: 'Vaya logo',
      image: true,
      child: content,
    );
  }
}

/*
class _VayaLogoPainter extends CustomPainter {
  const _VayaLogoPainter({this.monochromeColor});

  final Color? monochromeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.141;
    final rightPaint = Paint()
      ..color = monochromeColor ?? VayaColors.electricCobalt
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final leftPaint = Paint()
      ..color = monochromeColor ?? VayaColors.electricEmerald
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final apex = Offset(size.width * 0.500, size.height * 0.729);
    final leftStart = Offset(size.width * 0.258, size.height * 0.287);
    final rightEnd = Offset(size.width * 0.742, size.height * 0.287);

    // Draw right cobalt stroke first so left emerald stroke overlaps at the apex
    canvas.drawLine(apex, rightEnd, rightPaint);
    canvas.drawLine(leftStart, apex, leftPaint);
  }

  @override
  bool shouldRepaint(covariant _VayaLogoPainter oldDelegate) {
    return oldDelegate.monochromeColor != monochromeColor;
  }
}
*/

// Gene - Dec, 20, 2026: draw telemetry crest gauge arc and split V mark
class _VayaLogoPainter extends CustomPainter {
  const _VayaLogoPainter({
    required this.emeraldColor,
    required this.cobaltColor,
  });

  final Color emeraldColor;
  final Color cobaltColor;

  static const Offset _arcCenter = Offset(512.0, 542.0);
  static const double _rOut = 362.0;
  static const double _rIn = 280.0;

  static Path _arcBandPath(
    Offset center,
    double rOut,
    double rIn,
    double startDeg,
    double sweepDeg,
  ) {
    final startRad = startDeg * math.pi / 180.0;
    final sweepRad = sweepDeg * math.pi / 180.0;
    final outerRect = Rect.fromCircle(center: center, radius: rOut);
    final innerRect = Rect.fromCircle(center: center, radius: rIn);
    final path = Path()
      ..moveTo(
        center.dx + rOut * math.cos(startRad),
        center.dy + rOut * math.sin(startRad),
      )
      ..arcTo(outerRect, startRad, sweepRad, false)
      ..arcTo(innerRect, startRad + sweepRad, -sweepRad, false)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1024.0, size.height / 1024.0);

    final cobaltPaint = Paint()
      ..color = cobaltColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final emeraldPaint = Paint()
      ..color = emeraldColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Outer tachometer arc segments: cobalt left, emerald right, emerald peak tick
    canvas.drawPath(
      _arcBandPath(_arcCenter, _rOut, _rIn, 140.0, 123.0),
      cobaltPaint,
    );
    canvas.drawPath(
      _arcBandPath(_arcCenter, _rOut, _rIn, 277.0, 95.0),
      emeraldPaint,
    );
    canvas.drawPath(
      _arcBandPath(_arcCenter, _rOut, _rIn, 24.0, 17.0),
      emeraldPaint,
    );

    // Inner V left-to-apex blade
    final vEmerald = Path()
      ..moveTo(325.7, 429.3)
      ..quadraticBezierTo(322.0, 420.0, 331.9, 421.4)
      ..lineTo(412.1, 432.9)
      ..quadraticBezierTo(420.0, 434.0, 423.2, 441.3)
      ..lineTo(508.0, 636.8)
      ..quadraticBezierTo(512.0, 646.0, 521.3, 649.7)
      ..lineTo(591.3, 677.9)
      ..quadraticBezierTo(598.7, 680.9, 595.7, 688.3)
      ..lineTo(560.7, 775.3)
      ..quadraticBezierTo(554.0, 792.0, 536.0, 792.0)
      ..lineTo(488.0, 792.0)
      ..quadraticBezierTo(470.0, 792.0, 463.3, 775.3)
      ..close();
    canvas.drawPath(vEmerald, emeraldPaint);

    // Inner V right accelerator wing
    final vCobalt = Path()
      ..moveTo(600.8, 441.3)
      ..quadraticBezierTo(604.0, 434.0, 611.9, 432.9)
      ..lineTo(692.1, 421.4)
      ..quadraticBezierTo(702.0, 420.0, 698.3, 429.3)
      ..lineTo(617.3, 634.5)
      ..quadraticBezierTo(614.4, 641.9, 606.9, 638.9)
      ..lineTo(535.5, 610.2)
      ..quadraticBezierTo(528.1, 607.2, 531.3, 599.9)
      ..close();
    canvas.drawPath(vCobalt, cobaltPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VayaLogoPainter oldDelegate) {
    return oldDelegate.emeraldColor != emeraldColor ||
        oldDelegate.cobaltColor != cobaltColor;
  }
}
