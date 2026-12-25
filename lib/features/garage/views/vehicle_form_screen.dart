import 'dart:io';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
// Gene - Dec, 23, 2026: map vehicle save errors to friendly SnackBar messages
import 'package:vaya/core/utils/error_mapper.dart';
// Gene - Dec, 25, 2026: resolve synced remote vehicle photos on edit and handle media errors
import 'package:vaya/data/remote/supabase_client_provider.dart';
import 'package:vaya/data/remote/supabase_media_helper.dart';
import 'package:vaya/data/repositories/vehicle_repository.dart';
import 'package:vaya/data/services/media_service.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:vaya/features/garage/widgets/vehicle_avatar.dart';

class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key, this.vehicleId});

  final String? vehicleId;

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nicknameCtrl = TextEditingController();
  final _makeCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _yearCtrl = TextEditingController();
  final _trimCtrl = TextEditingController();
  final _engineCtrl = TextEditingController();
  final _hpCtrl = TextEditingController();
  final _modInputCtrl = TextEditingController();

  VehicleType _type = VehicleType.car;
  // Gene - Dec, 6, 2026: replace Strava orange default swatch with Electric Emerald
  /*
  String _colorHex = '#FF4D1A';
  bool _isPrimary = false;
  String? _photoPath;
  List<String> _mods = [];
  bool _loadedExisting = false;
  bool _saving = false;

  static const _swatches = [
    '#FF4D1A',
    '#00D4FF',
    '#22C55E',
    '#F59E0B',
    '#EF4444',
    '#A855F7',
    '#E2E8F0',
    '#3B82F6',
  ];
  */
  String _colorHex = '#10D9A3';
  bool _isPrimary = false;
  String? _photoPath;
  // Gene - Dec, 25, 2026: track remote photoUrl on edit, validation banner, and mod limit
  String? _remotePhotoUrl;
  String? _validationError;
  static const int _maxMods = 50;
  // Gene - Dec, 23, 2026: allow clearing vehicle cover photo and name swatches for screen readers
  bool _clearPhoto = false;
  List<String> _mods = [];
  bool _loadedExisting = false;
  bool _saving = false;

  static const _swatches = [
    '#10D9A3',
    '#5B8CFF',
    '#A855F7',
    '#FF3B7F',
    '#F6C445',
    '#38BDF8',
    '#E2E8F0',
    '#14B8A6',
  ];

  static const _swatchNames = {
    '#10D9A3': 'Emerald',
    '#5B8CFF': 'Cobalt',
    '#A855F7': 'Purple',
    '#FF3B7F': 'Rose',
    '#F6C445': 'Gold',
    '#38BDF8': 'Sky Blue',
    '#E2E8F0': 'Silver',
    '#14B8A6': 'Teal',
  };

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    _makeCtrl.dispose();
    _modelCtrl.dispose();
    _yearCtrl.dispose();
    _trimCtrl.dispose();
    _engineCtrl.dispose();
    _hpCtrl.dispose();
    _modInputCtrl.dispose();
    super.dispose();
  }

  void _populateIfNeeded() {
    if (_loadedExisting || widget.vehicleId == null) return;
    final existing = ref.watch(vehicleDetailProvider(widget.vehicleId!)).value;
    if (existing == null) return;

    final v = existing.vehicle;
    _loadedExisting = true;
    _type = v.type;
    _nicknameCtrl.text = v.nickname;
    _makeCtrl.text = v.make;
    _modelCtrl.text = v.model;
    _yearCtrl.text = v.year?.toString() ?? '';
    _trimCtrl.text = v.trim ?? '';
    _engineCtrl.text = v.engineSpec ?? '';
    _hpCtrl.text = v.horsepower?.toString() ?? '';
    _colorHex = v.colorHex;
    _isPrimary = v.isPrimary;
    _photoPath = v.photoPath;
    _remotePhotoUrl = v.photoUrl;
    _mods = List<String>.from(v.mods);
  }

  // Gene - Dec, 20, 2026: let users pick camera or gallery for vehicle cover photo
  // Gene - Dec, 25, 2026: catch camera/photo permission errors and add close button to picker sheet
  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final path = await ref.read(mediaServiceProvider).pickAndPersistImage(
            source: source,
            folder: 'vehicles',
          );
      if (path != null && mounted) {
        final previous = _photoPath;
        setState(() {
          _photoPath = path;
          _clearPhoto = false;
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

  void _addMod() {
    final text = _modInputCtrl.text.trim();
    if (text.isEmpty) return;
    if (_mods.length >= _maxMods) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can add up to 50 mods per vehicle.')),
      );
      return;
    }
    if (!_mods.contains(text)) {
      setState(() => _mods = [..._mods, text]);
    }
    _modInputCtrl.clear();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      setState(
        () => _validationError = 'Please fix the highlighted fields before saving.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _validationError = null;
    });

    try {
      final repo = ref.read(vehicleRepositoryProvider);
      final existingGarage = ref.read(garageVehiclesProvider).value ?? const [];
      final shouldBePrimary = _isPrimary || existingGarage.isEmpty;

      await repo.saveVehicle(
        id: widget.vehicleId,
        type: _type,
        nickname: _nicknameCtrl.text,
        make: _makeCtrl.text,
        model: _modelCtrl.text,
        year: int.tryParse(_yearCtrl.text.trim()),
        trim: _trimCtrl.text,
        colorHex: _colorHex,
        engineSpec: _engineCtrl.text,
        horsepower: int.tryParse(_hpCtrl.text.trim()),
        mods: _mods,
        photoPath: _photoPath,
        clearPhoto: _clearPhoto,
        isPrimary: shouldBePrimary,
      );

      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove vehicle?'),
        content: const Text(
          'Your past drives with this vehicle will stay in your history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || widget.vehicleId == null) return;

    await ref.read(vehicleRepositoryProvider).deleteVehicle(widget.vehicleId!);
    if (mounted) {
      context.go('/garage');
    }
  }

  @override
  Widget build(BuildContext context) {
    _populateIfNeeded();
    final isEdit = widget.vehicleId != null;
    final scheme = Theme.of(context).colorScheme;
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) >= 1.4;
    final hasLocalPhoto =
        !_clearPhoto && _photoPath != null && File(_photoPath!).existsSync();
    final resolvedRemotePhoto = (!_clearPhoto &&
            !hasLocalPhoto &&
            _remotePhotoUrl != null &&
            _remotePhotoUrl!.isNotEmpty)
        ? SupabaseMediaHelper.resolveForClient(
            bucket: 'vehicle-photos',
            rawRef: _remotePhotoUrl!,
            client: ref.watch(supabaseClientProvider),
          )
        : null;
    final hasAnyPhoto = hasLocalPhoto || resolvedRemotePhoto != null;

    Widget buildMakeField() => TextFormField(
          controller: _makeCtrl,
          maxLength: 80,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Make *',
            hintText: 'Porsche / Ducati',
            counterText: '',
          ),
          validator: (v) {
            final trimmed = v?.trim() ?? '';
            if (trimmed.isEmpty) return 'Required';
            if (trimmed.length > 80) return 'Max 80 chars';
            return null;
          },
        );

    Widget buildModelField() => TextFormField(
          controller: _modelCtrl,
          maxLength: 80,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Model *',
            hintText: '911 GT3 / V4S',
            counterText: '',
          ),
          validator: (v) {
            final trimmed = v?.trim() ?? '';
            if (trimmed.isEmpty) return 'Required';
            if (trimmed.length > 80) return 'Max 80 chars';
            return null;
          },
        );

    Widget buildYearField() => TextFormField(
          controller: _yearCtrl,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Year',
            hintText: '2024',
          ),
          validator: (v) {
            final trimmed = v?.trim() ?? '';
            if (trimmed.isEmpty) return null;
            final parsed = int.tryParse(trimmed);
            if (parsed == null || parsed < 1900 || parsed > 2035) {
              return '1900-2035';
            }
            return null;
          },
        );

    Widget buildTrimField() => TextFormField(
          controller: _trimCtrl,
          maxLength: 80,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Trim / Spec',
            hintText: 'Competition / SP2',
            counterText: '',
          ),
        );

    Widget buildEngineField() => TextFormField(
          controller: _engineCtrl,
          maxLength: 120,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Engine',
            hintText: '4.0L Flat-6 / 1103cc V4',
            counterText: '',
          ),
        );

    Widget buildHpField() => TextFormField(
          controller: _hpCtrl,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'HP',
            hintText: '502',
          ),
          validator: (v) {
            final trimmed = v?.trim() ?? '';
            if (trimmed.isEmpty) return null;
            final parsed = int.tryParse(trimmed);
            if (parsed == null || parsed < 1 || parsed > 5000) {
              return '1-5000';
            }
            return null;
          },
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Vehicle' : 'Add to Garage'),
        actions: [
          if (isEdit)
            IconButton(
              tooltip: 'Remove vehicle',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          // Gene - Dec, 25, 2026: keep all form fields mounted while scrolled so Form.validate always checks Make and Model
          scrollCacheExtent: const ScrollCacheExtent.pixels(2500),
          padding: const EdgeInsets.all(16),
          children: [
            // Gene - Dec, 25, 2026: moved validation banner to a fixed slot above the Save button so ListView child indices stay stable
            /*
            if (_validationError != null) ...[
              Semantics(
                container: true,
                liveRegion: true,
                child: Card(
                  color: scheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      _validationError!,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            */
            SegmentedButton<VehicleType>(
              segments: const [
                ButtonSegment(
                  value: VehicleType.car,
                  label: Text('Car'),
                  icon: Icon(Icons.directions_car_rounded),
                ),
                ButtonSegment(
                  value: VehicleType.motorcycle,
                  label: Text('Motorcycle'),
                  icon: Icon(Icons.two_wheeler_rounded),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (set) => setState(() => _type = set.first),
            ),
            const SizedBox(height: 16),
            // Gene - Dec, 23, 2026: support removing cover photo and avoid nested duplicate tap targets
            // Gene - Dec, 25, 2026: render synced remote cover photos and let the empty photo prompt grow at 2x text scale
            /*
            Container(
              constraints: const BoxConstraints(minHeight: 150, maxHeight: 180),
            */
            Container(
              height: hasAnyPhoto ? 180 : null,
              constraints: const BoxConstraints(minHeight: 150),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: hasAnyPhoto
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasLocalPhoto)
                          Image.file(
                            File(_photoPath!),
                            fit: BoxFit.cover,
                            semanticLabel: 'Selected vehicle cover photo',
                          )
                        else
                          Image.network(
                            resolvedRemotePhoto!.url,
                            headers: resolvedRemotePhoto.headers,
                            fit: BoxFit.cover,
                            semanticLabel: 'Synced vehicle cover photo',
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(Icons.broken_image_outlined, size: 36),
                            ),
                          ),
                        Positioned(
                          left: 10,
                          right: 10,
                          bottom: 10,
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () => setState(() {
                                  _photoPath = null;
                                  _remotePhotoUrl = null;
                                  _clearPhoto = true;
                                }),
                                icon: const Icon(Icons.delete_outline_rounded),
                                label: const Text('Remove'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: _pickPhoto,
                                icon: const Icon(Icons.photo_camera_rounded),
                                label: const Text('Change'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Semantics(
                      button: true,
                      label: 'Add cover photo (optional)',
                      excludeSemantics: true,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onTap: _pickPhoto,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_a_photo_rounded,
                                  size: 32,
                                  color: parseVehicleColor(_colorHex),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Add Cover Photo (optional)',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nicknameCtrl,
              maxLength: 80,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Garage Nickname',
                hintText: 'e.g. Apex GT or Sunday Panigale',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            if (isLargeText) ...[
              buildMakeField(),
              const SizedBox(height: 12),
              buildModelField(),
              const SizedBox(height: 12),
              buildYearField(),
              const SizedBox(height: 12),
              buildTrimField(),
              const SizedBox(height: 12),
              buildEngineField(),
              const SizedBox(height: 12),
              buildHpField(),
            ] else ...[
              Row(
                children: [
                  Expanded(child: buildMakeField()),
                  const SizedBox(width: 12),
                  Expanded(child: buildModelField()),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: buildYearField()),
                  const SizedBox(width: 12),
                  Expanded(child: buildTrimField()),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(flex: 2, child: buildEngineField()),
                  const SizedBox(width: 12),
                  Expanded(child: buildHpField()),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Accent Color',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            // Gene - Dec, 23, 2026: give swatches 48dp hit targets, names, and checkmark cue
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final hex in _swatches)
                  Builder(
                    builder: (_) {
                      final swatchColor = parseVehicleColor(hex);
                      final selected = _colorHex == hex;
                      final colorName = _swatchNames[hex] ?? hex;
                      final checkColor = swatchColor.computeLuminance() > 0.45
                          ? const Color(0xFF101824)
                          : Colors.white;
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: '$colorName accent color',
                        excludeSemantics: true,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () => setState(() => _colorHex = hex),
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Center(
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: swatchColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: selected
                                          ? scheme.onSurface
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: selected
                                      ? Icon(
                                          Icons.check_rounded,
                                          size: 18,
                                          color: checkColor,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Mods & Setup Tags',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _modInputCtrl,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      hintText: 'Add mod (e.g. Titanium Exhaust)',
                    ),
                    onSubmitted: (_) => _addMod(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Add mod',
                  onPressed: _addMod,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            if (_mods.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mod in _mods)
                    InputChip(
                      label: Text(mod),
                      deleteButtonTooltipMessage: 'Remove $mod',
                      onDeleted: () => setState(
                        () => _mods = _mods.where((m) => m != mod).toList(),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Primary Vehicle'),
              subtitle: const Text('Pre-selected when starting a new drive'),
              value: _isPrimary,
              onChanged: (v) => setState(() => _isPrimary = v),
            ),
            const SizedBox(height: 20),
            // Gene - Dec, 25, 2026: keep validation banner in a constant slot right above Save so field states are preserved
            if (_validationError == null)
              const SizedBox.shrink()
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Card(
                    color: scheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        _validationError!,
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                    ),
                  ),
                ),
              ),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isEdit ? 'Save Changes' : 'Add Vehicle to Garage'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
