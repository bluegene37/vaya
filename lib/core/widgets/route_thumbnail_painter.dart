import 'dart:math' as math;
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
// Gene - Dec, 6, 2026: use VayaColors cobalt and emerald pins on route thumbnails
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/speed_color_ramp.dart';
import 'package:vaya/domain/models/drive.dart';

class RouteThumbnailPainter extends CustomPainter {
  RouteThumbnailPainter({
    required this.samples,
    this.strokeWidth = 3.2,
    this.showGrid = true,
    this.monochromeColor,
    this.gridColor,
    // Gene - Dec, 25, 2026: use light-safe speed ramp and pins on light cards
    this.brightness = Brightness.dark,
  });

  final List<TelemetrySample> samples;
  final double strokeWidth;
  final bool showGrid;
  final Color? monochromeColor;
  final Color? gridColor;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final gridPaint = Paint()
        ..color = (gridColor ?? Colors.white).withValues(alpha: 0.06)
        ..strokeWidth = 1;
      const divisions = 4;
      for (var i = 1; i < divisions; i++) {
        final dx = (size.width / divisions) * i;
        final dy = (size.height / divisions) * i;
        canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), gridPaint);
        canvas.drawLine(Offset(0, dy), Offset(size.width, dy), gridPaint);
      }
    }

    if (samples.length < 2) return;

    var minLat = samples.first.lat;
    var maxLat = samples.first.lat;
    var minLng = samples.first.lng;
    var maxLng = samples.first.lng;

    for (final s in samples) {
      if (s.lat < minLat) minLat = s.lat;
      if (s.lat > maxLat) maxLat = s.lat;
      if (s.lng < minLng) minLng = s.lng;
      if (s.lng > maxLng) maxLng = s.lng;
    }

    final pad = math.max(10.0, strokeWidth * 2.5);
    final drawW = math.max(1.0, size.width - pad * 2);
    final drawH = math.max(1.0, size.height - pad * 2);

    // Preserve aspect ratio corrected for latitude cosine.
    final midLatRad = ((minLat + maxLat) / 2) * (math.pi / 180.0);
    final lngScale = math.cos(midLatRad);
    final spanLat = math.max(1e-6, maxLat - minLat);
    final spanLng = math.max(1e-6, (maxLng - minLng) * lngScale);

    final scale = math.min(drawW / spanLng, drawH / spanLat);
    final projectedW = spanLng * scale;
    final projectedH = spanLat * scale;
    final offsetX = (size.width - projectedW) / 2;
    final offsetY = (size.height - projectedH) / 2;

    Offset project(TelemetrySample s) {
      final x = offsetX + ((s.lng - minLng) * lngScale) * scale;
      final y = offsetY + (maxLat - s.lat) * scale;
      return Offset(x, y);
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    var prev = project(samples.first);
    for (var i = 1; i < samples.length; i++) {
      final next = project(samples[i]);
      paint.color = monochromeColor ??
          SpeedColorRamp.colorForSpeed(
            samples[i].speedMps,
            brightness: brightness,
          );
      canvas.drawLine(prev, next, paint);
      prev = next;
    }

    final startPt = project(samples.first);
    final endPt = project(samples.last);
    final markerRadius = strokeWidth * 1.3;

    final startColor = brightness == Brightness.dark
        ? VayaColors.electricCobalt
        : VayaSemanticColors.light.cobalt;
    final endColor = brightness == Brightness.dark
        ? VayaColors.electricEmerald
        : VayaSemanticColors.light.emerald;
    canvas.drawCircle(
      startPt,
      markerRadius,
      Paint()..color = startColor,
    );
    canvas.drawCircle(
      endPt,
      markerRadius,
      Paint()..color = endColor,
    );
  }

  // Gene - Dec, 23, 2026: repaint when grid visibility or color changes
  @override
  bool shouldRepaint(covariant RouteThumbnailPainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.monochromeColor != monochromeColor ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.brightness != brightness;
  }
  /*
  @override
  bool shouldRepaint(covariant RouteThumbnailPainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.monochromeColor != monochromeColor;
  }
  */
}
