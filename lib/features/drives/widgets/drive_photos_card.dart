import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/data/remote/supabase_media_helper.dart';
import 'package:vaya/domain/models/drive.dart';

// Gene - Dec, 26, 2026: extracted drive photos gallery card from DriveDetailScreen
class DrivePhotosCard extends ConsumerWidget {
  const DrivePhotosCard({
    super.key,
    required this.drive,
    required this.onAddCamera,
    required this.onAddGallery,
    required this.onRemoveLocal,
    required this.onRemoveRemote,
    required this.onPreviewFile,
    required this.onPreviewUrl,
  });

  final DriveRecord drive;
  final VoidCallback onAddCamera;
  final VoidCallback onAddGallery;
  final ValueChanged<String> onRemoveLocal;
  final ValueChanged<String> onRemoveRemote;
  final ValueChanged<String> onPreviewFile;
  final ValueChanged<String> onPreviewUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supabase = ref.watch(supabaseClientProvider);
    final localFiles = drive.photoPaths
        .where((path) => File(path).existsSync())
        .toList();
    final localNames = {for (final path in localFiles) p.basename(path)};
    final remoteEntries = <(String, ResolvedRemoteImage)>[];
    for (final u in drive.photoUrls) {
      if (u.isEmpty) continue;
      final name = p.basename(Uri.tryParse(u)?.path ?? u);
      if (localNames.contains(name)) continue;
      final resolved = SupabaseMediaHelper.resolveForClient(
        bucket: 'drive-photos',
        rawRef: u,
        client: supabase,
      );
      if (resolved != null) {
        remoteEntries.add((u, resolved));
      }
    }
    final scheme = Theme.of(context).colorScheme;

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'Photos',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: onAddCamera,
                    icon: const Icon(Icons.photo_camera_rounded, size: 18),
                    label: const Text('Camera'),
                  ),
                  TextButton.icon(
                    onPressed: onAddGallery,
                    icon: const Icon(Icons.add_photo_alternate_rounded, size: 18),
                    label: const Text('Gallery'),
                  ),
                ],
              ),
            ],
          ),
          if (localFiles.isEmpty && remoteEntries.isEmpty)
            Text(
              'No photos attached to this drive yet.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            )
          else
            SizedBox(
              height: 100,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final path in localFiles)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Stack(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Preview drive photo',
                            excludeSemantics: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => onPreviewFile(path),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  File(path),
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Drive photo',
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -4,
                            right: -4,
                            child: IconButton(
                              tooltip: 'Remove photo',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () => onRemoveLocal(path),
                              icon: Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(
                                  color: Colors.black87,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final entry in remoteEntries)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Stack(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Preview synced drive photo',
                            excludeSemantics: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => onPreviewUrl(entry.$1),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  entry.$2.url,
                                  headers: entry.$2.headers,
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Synced drive photo',
                                  errorBuilder: (_, _, _) => Container(
                                    width: 96,
                                    height: 96,
                                    color: scheme.surfaceContainerHighest,
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: -4,
                            right: -4,
                            child: IconButton(
                              tooltip: 'Remove synced photo',
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () => onRemoveRemote(entry.$1),
                              icon: Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(
                                  color: Colors.black87,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
