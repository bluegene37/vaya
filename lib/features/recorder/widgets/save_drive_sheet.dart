import 'dart:io';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:vaya/core/providers/settings_providers.dart';
// Gene - Dec, 23, 2026: surface friendly errors if saving a drive fails
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/data/services/media_service.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';

class SaveDriveSheet extends ConsumerStatefulWidget {
  const SaveDriveSheet({super.key});

  @override
  ConsumerState<SaveDriveSheet> createState() => _SaveDriveSheetState();
}

class _SaveDriveSheetState extends ConsumerState<SaveDriveSheet> {
  late final TextEditingController _titleCtrl;
  final _notesCtrl = TextEditingController();
  late DriveVisibility _visibility;
  String? _vehicleId;
  final List<String> _photoPaths = [];
  bool _saving = false;
  // Gene - Dec, 25, 2026: show inline sheet errors instead of a SnackBar hidden behind the modal scrim
  String? _error;
  static const int _maxPhotos = 20;

  @override
  void initState() {
    super.initState();
    final state = ref.read(recorderProvider);
    _titleCtrl = TextEditingController(text: _suggestTitle(state.driveMode));
    _visibility = DriveVisibility.private;
    _vehicleId = state.selectedVehicleId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _suggestTitle(DriveMode mode) {
    final hour = DateTime.now().hour;
    final period = switch (hour) {
      < 11 => 'Morning',
      < 16 => 'Afternoon',
      < 20 => 'Evening',
      _ => 'Night',
    };
    return '$period ${mode.label}';
  }

  // Gene - Dec, 20, 2026: allow choosing camera or gallery for drive photos
  // Gene - Dec, 25, 2026: cap drive photos at 20 and catch camera/gallery permission errors
  Future<void> _addPhoto({ImageSource source = ImageSource.gallery}) async {
    if (_photoPaths.length >= _maxPhotos) {
      setState(() => _error = 'You can attach up to $_maxPhotos photos per drive.');
      return;
    }
    try {
      final path = await ref.read(mediaServiceProvider).pickAndPersistImage(
            source: source,
            folder: 'drives',
          );
      if (path != null && mounted) {
        setState(() {
          _error = null;
          _photoPaths.add(path);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = ErrorMapper.friendlyMessage(e));
      }
    }
  }

  Future<void> _confirmDiscard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard this drive?'),
        content: const Text(
          'Your recorded GPS points and stats for this session will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(recorderProvider.notifier).discardActive();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final rawTitle = _titleCtrl.text.trim().isEmpty
          ? _suggestTitle(ref.read(recorderProvider).driveMode)
          : _titleCtrl.text.trim();
      final title =
          rawTitle.length > 120 ? rawTitle.substring(0, 120) : rawTitle;
      final rawNotes = _notesCtrl.text.trim();
      final notes =
          rawNotes.length > 2000 ? rawNotes.substring(0, 2000) : rawNotes;
      final saved = await ref.read(recorderProvider.notifier).finishAndSave(
            title: title,
            notes: notes,
            visibility: _visibility,
            vehicleId: _vehicleId,
            photoPaths: _photoPaths,
          );
      if (mounted) Navigator.of(context).pop<DriveRecord>(saved);
    } catch (e) {
      if (mounted) {
        setState(() => _error = ErrorMapper.friendlyMessage(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recorderProvider);
    final unit = ref.watch(appSettingsProvider).unitSystem;
    final garage = ref.watch(garageVehiclesProvider).value ?? const [];
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Save Drive',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: _saving ? null : _confirmDiscard,
                  child: Text(
                    'Discard',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
                IconButton(
                  tooltip: 'Close save sheet',
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Semantics(
                container: true,
                liveRegion: true,
                child: Card(
                  color: scheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      _error!,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            // Gene - Dec, 25, 2026: wrap stat pills and photo actions so 2x text scale never overflows
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceAround,
                spacing: 14,
                runSpacing: 8,
                children: [
                  _StatPill(
                    label: 'Distance',
                    value: UnitsFormatter.formatDistance(state.distanceM, unit),
                  ),
                  _StatPill(
                    label: 'Time',
                    value: UnitsFormatter.formatDuration(state.elapsedSec),
                  ),
                  _StatPill(
                    label: 'Top Speed',
                    value: UnitsFormatter.formatSpeed(state.maxSpeedMps, unit),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleCtrl,
              maxLength: 120,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Drive Title',
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              maxLength: 2000,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Notes (road conditions, highlights)',
                counterText: '',
              ),
            ),
            if (garage.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('Vehicle', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in garage)
                    ChoiceChip(
                      avatar: Icon(item.vehicle.type.icon, size: 16),
                      label: Text(item.vehicle.displayName),
                      selected: _vehicleId == item.vehicle.id,
                      onSelected: (_) =>
                          setState(() => _vehicleId = item.vehicle.id),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text('Visibility', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<DriveVisibility>(
              segments: const [
                ButtonSegment(
                  value: DriveVisibility.private,
                  label: Text('Private'),
                ),
                ButtonSegment(
                  value: DriveVisibility.unlisted,
                  label: Text('Unlisted'),
                ),
                ButtonSegment(
                  value: DriveVisibility.public,
                  label: Text('Public'),
                ),
              ],
              selected: {_visibility},
              onSelectionChanged: (set) =>
                  setState(() => _visibility = set.first),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text('Photos', style: Theme.of(context).textTheme.labelLarge),
                Wrap(
                  spacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () => _addPhoto(source: ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded),
                      label: const Text('Camera'),
                    ),
                    TextButton.icon(
                      onPressed: () => _addPhoto(source: ImageSource.gallery),
                      icon: const Icon(Icons.add_photo_alternate_rounded),
                      label: const Text('Gallery'),
                    ),
                  ],
                ),
              ],
            ),
            // Gene - Dec, 23, 2026: raise strip height and use 48dp IconButton for remove
            if (_photoPaths.isNotEmpty)
              SizedBox(
                height: 88,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _photoPaths.length,
                  // Gene - Dec, 6, 2026: single underscore per unnecessary_underscores lint
                  // separatorBuilder: (_, __) => const SizedBox(width: 8),
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) => Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(_photoPaths[idx]),
                          width: 84,
                          height: 84,
                          fit: BoxFit.cover,
                          semanticLabel: 'Attached drive photo ${idx + 1}',
                        ),
                      ),
                      Positioned(
                        top: -6,
                        right: -6,
                        child: IconButton(
                          tooltip: 'Remove photo ${idx + 1}',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () =>
                              setState(() => _photoPaths.removeAt(idx)),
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
              ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: const Text('Save Drive & View Telemetry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
