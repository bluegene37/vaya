import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class MediaService {
  MediaService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  static const _uuid = Uuid();

  Future<String?> pickAndPersistImage({
    ImageSource source = ImageSource.gallery,
    String folder = 'media',
  }) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1800,
      maxHeight: 1800,
      imageQuality: 86,
    );
    if (picked == null) return null;

    final docsDir = await getApplicationDocumentsDirectory();
    final targetDir = Directory(p.join(docsDir.path, 'vaya_media', folder));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final ext = p.extension(picked.path).isNotEmpty
        ? p.extension(picked.path)
        : '.jpg';
    final destPath = p.join(targetDir.path, '${_uuid.v4()}$ext');
    final savedFile = await File(picked.path).copy(destPath);
    return savedFile.path;
  }
}

final mediaServiceProvider = Provider<MediaService>((ref) => MediaService());
