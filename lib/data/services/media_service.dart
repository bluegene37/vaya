import 'dart:io';
// Gene - Dec, 25, 2026: catch camera/photo permission errors, enforce 10 MB cap, and delete orphaned local files
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class MediaServiceException implements Exception {
  const MediaServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class MediaService {
  MediaService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  static const _uuid = Uuid();
  static const int maxImageBytes = 10 * 1024 * 1024;

  Future<String?> pickAndPersistImage({
    ImageSource source = ImageSource.gallery,
    String folder = 'media',
  }) async {
    final XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 86,
      );
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      if (code.contains('camera')) {
        throw const MediaServiceException(
          'Camera access is denied. Enable Camera permission for Vaya in Settings.',
        );
      }
      if (code.contains('photo') || code.contains('denied')) {
        throw const MediaServiceException(
          'Photo library access is denied. Enable Photos permission for Vaya in Settings.',
        );
      }
      throw const MediaServiceException(
        'Could not open the camera or photo library. Please try again.',
      );
    }
    if (picked == null) return null;

    final sourceFile = File(picked.path);
    final sizeBytes = await sourceFile.length();
    if (sizeBytes > maxImageBytes) {
      throw const MediaServiceException(
        'Selected image is larger than 10 MB. Choose a smaller photo.',
      );
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final targetDir = Directory(p.join(docsDir.path, 'vaya_media', folder));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final ext = p.extension(picked.path).isNotEmpty
        ? p.extension(picked.path)
        : '.jpg';
    final destPath = p.join(targetDir.path, '${_uuid.v4()}$ext');
    final savedFile = await sourceFile.copy(destPath);
    return savedFile.path;
  }

  /// Removes a locally persisted file inside `vaya_media` best-effort.
  static Future<void> deleteLocalFile(String? path) async {
    if (path == null || path.isEmpty) return;
    if (!path.contains('vaya_media')) return;
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors on already-removed files.
    }
  }
}

final mediaServiceProvider = Provider<MediaService>((ref) => MediaService());
