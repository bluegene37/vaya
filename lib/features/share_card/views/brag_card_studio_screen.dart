// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:vaya/core/providers/settings_providers.dart';
// Gene - Dec, 23, 2026: keep sticker preview on dark surface and map share errors
import 'package:vaya/core/theme/vaya_theme.dart';
import 'package:vaya/core/utils/error_mapper.dart';
// Gene - Dec, 25, 2026: resolve synced remote cover photos for secondary devices
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/data/remote/supabase_media_helper.dart';
import 'package:vaya/data/services/media_service.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/drives/providers/drives_providers.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:vaya/features/share_card/services/brag_card_renderer.dart';
import 'package:vaya/features/share_card/widgets/brag_card_canvas.dart';

class BragCardStudioScreen extends ConsumerStatefulWidget {
  const BragCardStudioScreen({super.key, required this.driveId});

  final String driveId;

  @override
  ConsumerState<BragCardStudioScreen> createState() =>
      _BragCardStudioScreenState();
}

class _BragCardStudioScreenState extends ConsumerState<BragCardStudioScreen> {
  final GlobalKey _repaintKey = GlobalKey();
  BragTemplate _template = BragTemplate.telemetryDark;
  BragAspectRatio _aspect = BragAspectRatio.square;
  String? _photoPath;
  bool _showTopSpeed = true;
  bool _showAvgSpeed = true;
  bool _showVehicle = true;
  bool _showRoute = true;
  bool _showDate = true;
  // Gene - Dec, 20, 2026: toggle for showing elevation climb on brag card
  bool _showElevation = false;
  bool _sharing = false;

  // Gene - Dec, 25, 2026: catch photo permission errors, clean up old temp bg, and pass iPad share anchor
  Future<void> _pickPhoto() async {
    try {
      final path = await ref.read(mediaServiceProvider).pickAndPersistImage(
            source: ImageSource.gallery,
            folder: 'brag_bg',
          );
      if (path != null && mounted) {
        final previous = _photoPath;
        setState(() {
          _photoPath = path;
          _template = BragTemplate.carbonPoster;
        });
        if (previous != null && previous != path) {
          await MediaService.deleteLocalFile(previous);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    }
  }

  Rect _shareOrigin(BuildContext originContext) {
    final box = originContext.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      return box.localToGlobal(Offset.zero) & box.size;
    }
    return const Rect.fromLTWH(0, 0, 1, 1);
  }

  Future<void> _share(BuildContext originContext, String title) async {
    setState(() => _sharing = true);
    try {
      await BragCardRenderer.exportAndShare(
        repaintKey: _repaintKey,
        shareText: '$title — Recorded with Vaya',
        sharePositionOrigin: _shareOrigin(originContext),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final driveAsync = ref.watch(driveDetailProvider(widget.driveId));
    final unit = ref.watch(appSettingsProvider).unitSystem;
    final garage = ref.watch(garageVehiclesProvider).value ?? const [];
    final supabase = ref.watch(supabaseClientProvider);
    final scheme = Theme.of(context).colorScheme;

    return driveAsync.when(
      loading: () => Scaffold(
        body: Center(
          child: Semantics(
            label: 'Loading brag card studio',
            child: const CircularProgressIndicator(),
          ),
        ),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                ErrorMapper.friendlyMessage(e),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
      data: (drive) {
        if (drive == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Drive not found')),
          );
        }

        final vehicle = garage.cast<VehicleWithStats?>().firstWhere(
              (v) => v?.vehicle.id == drive.vehicleId,
              orElse: () => null,
            );
        final effectivePhoto = _photoPath ??
            (drive.photoPaths.isNotEmpty ? drive.photoPaths.first : null) ??
            vehicle?.vehicle.photoPath;
        final remoteImage = effectivePhoto != null
            ? null
            : (drive.photoUrls.isNotEmpty
                ? SupabaseMediaHelper.resolveForClient(
                    bucket: 'drive-photos',
                    rawRef: drive.photoUrls.first,
                    client: supabase,
                  )
                : (vehicle?.vehicle.photoUrl != null
                    ? SupabaseMediaHelper.resolveForClient(
                        bucket: 'vehicle-photos',
                        rawRef: vehicle!.vehicle.photoUrl!,
                        client: supabase,
                      )
                    : null));

        return Scaffold(
          appBar: AppBar(title: const Text('Brag Card Studio')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Container(
                    decoration: _template == BragTemplate.transparentSticker
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            // Gene - Dec, 23, 2026: always show white sticker text over dark backdrop in light mode
                            // color: scheme.surfaceContainerHighest,
                            color: VayaColors.darkSurfaceHighest,
                            border: Border.all(color: scheme.outlineVariant),
                          )
                        : null,
                    child: RepaintBoundary(
                      key: _repaintKey,
                      child: BragCardCanvas(
                        drive: drive,
                        vehicle: vehicle?.vehicle,
                        unit: unit,
                        template: _template,
                        aspectRatio: _aspect,
                        backgroundPhotoPath: effectivePhoto,
                        backgroundRemoteImage: remoteImage,
                        showTopSpeed: _showTopSpeed,
                        showAvgSpeed: _showAvgSpeed,
                        showVehicle: _showVehicle,
                        showRoute: _showRoute,
                        showDate: _showDate,
                        showElevation: _showElevation,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text('Template', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in BragTemplate.values)
                    ChoiceChip(
                      label: Text(t.label),
                      selected: _template == t,
                      onSelected: (_) => setState(() => _template = t),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<BragAspectRatio>(
                      segments: [
                        for (final a in BragAspectRatio.values)
                          ButtonSegment(value: a, label: Text(a.label)),
                      ],
                      selected: {_aspect},
                      onSelectionChanged: (set) =>
                          setState(() => _aspect = set.first),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.photo_library_rounded),
                label: const Text('Choose Background Photo'),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                dense: true,
                title: const Text('Show Peak Speed'),
                value: _showTopSpeed,
                onChanged: (v) => setState(() => _showTopSpeed = v),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Show Avg Speed'),
                value: _showAvgSpeed,
                onChanged: (v) => setState(() => _showAvgSpeed = v),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Show Vehicle'),
                value: _showVehicle,
                onChanged: (v) => setState(() => _showVehicle = v),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Show Route Trace'),
                value: _showRoute,
                onChanged: (v) => setState(() => _showRoute = v),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Show Date'),
                value: _showDate,
                onChanged: (v) => setState(() => _showDate = v),
              ),
              SwitchListTile(
                dense: true,
                title: const Text('Show Elevation Gain'),
                value: _showElevation,
                onChanged: (v) => setState(() => _showElevation = v),
              ),
              const SizedBox(height: 16),
              Builder(
                builder: (btnCtx) => FilledButton.icon(
                  onPressed: _sharing ? null : () => _share(btnCtx, drive.title),
                  icon: _sharing
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.ios_share_rounded),
                  label: const Text('Share Brag Card PNG'),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}
