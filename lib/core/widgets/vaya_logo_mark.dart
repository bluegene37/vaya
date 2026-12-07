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
  });

  final double size;
  final double borderRadius;
  final bool showBackground;
  final Color? monochromeColor;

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
    final mark = SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _VayaLogoPainter(monochromeColor: monochromeColor),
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

    return Semantics(
      label: 'Vaya logo',
      image: true,
      child: content,
    );
  }
}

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
