import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

abstract final class BragCardRenderer {
  // Gene - Dec, 25, 2026: dispose ui.Image, clamp pixelRatio, and pass sharePositionOrigin for iPad
  /*
  static Future<void> exportAndShare({
    required GlobalKey repaintKey,
    required String shareText,
  }) async {
    final boundary =
        repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Share card preview is not ready yet.');
    }

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Failed to encode share card image.');
    }

    final bytes = byteData.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final file = File(
      p.join(dir.path, 'vaya_brag_${DateTime.now().millisecondsSinceEpoch}.png'),
    );
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: shareText,
      ),
    );
  }
  */
  static Future<void> exportAndShare({
    required GlobalKey repaintKey,
    required String shareText,
    Rect? sharePositionOrigin,
    double pixelRatio = 2.5,
  }) async {
    final boundary =
        repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      throw StateError('Share card preview is not ready yet.');
    }

    final clampedRatio = pixelRatio.clamp(1.5, 2.5);
    final image = await boundary.toImage(pixelRatio: clampedRatio);
    final ByteData? byteData;
    try {
      byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      image.dispose();
    }
    if (byteData == null) {
      throw StateError('Failed to encode share card image.');
    }

    final bytes = byteData.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final file = File(
      p.join(dir.path, 'vaya_brag_${DateTime.now().millisecondsSinceEpoch}.png'),
    );
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: shareText,
        sharePositionOrigin:
            sharePositionOrigin ?? const Rect.fromLTWH(0, 0, 1, 1),
      ),
    );
  }
}
