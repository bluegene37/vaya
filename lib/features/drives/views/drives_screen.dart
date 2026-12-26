// Gene - Dec, 26, 2026: add GPX 1.1 file picker and XML import support on DrivesScreen
import 'package:file_picker/file_picker.dart';
// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
// Gene - Dec, 25, 2026: map drive feed errors cleanly
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/route_thumbnail_painter.dart';
import 'package:vaya/core/widgets/status_badge.dart';
// Gene - Dec, 6, 2026: import NeuSurface for neumorphic drives feed cards
import 'package:vaya/core/widgets/neu_surface.dart';
// Gene - Dec, 6, 2026: import Vaya logo mark for app bar branding
import 'package:vaya/core/widgets/vaya_logo_mark.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
import 'package:vaya/data/repositories/sync_repository.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/drives/providers/drives_providers.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';

class DrivesScreen extends ConsumerStatefulWidget {
  const DrivesScreen({super.key});

  @override
  ConsumerState<DrivesScreen> createState() => _DrivesScreenState();
}

class _DrivesScreenState extends ConsumerState<DrivesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _seedingSample = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _seedSample() async {
    setState(() => _seedingSample = true);
    try {
      final created = await ref.read(driveRepositoryProvider).seedSampleDrive();
      if (mounted) {
        context.push('/drives/${created.id}');
      }
    } finally {
      if (mounted) setState(() => _seedingSample = false);
    }
  }

  // Gene - Dec, 26, 2026: GPX 1.1 file picker and paste XML import sheet
  Future<void> _openImportGpxSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Import GPX Track',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Bring drives from GPS loggers, action cameras, or other apps',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: const Text('Choose .gpx File'),
              subtitle: const Text('Select a GPX 1.1 file from device storage'),
              onTap: () => Navigator.pop(ctx, 'file'),
            ),
            ListTile(
              leading: const Icon(Icons.code_rounded),
              title: const Text('Paste GPX XML'),
              subtitle: const Text('Paste raw GPX track XML directly'),
              onTap: () => Navigator.pop(ctx, 'paste'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'file') {
      await _importFromFile();
    } else {
      await _importFromPaste();
    }
  }

  Future<void> _importFromFile() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['gpx', 'xml'],
      );
      if (picked.isEmpty) return;
      final file = picked.first;
      final xml = await file.xFile.readAsString();
      if (xml.trim().isEmpty) return;
      final primaryId = ref.read(primaryVehicleProvider)?.vehicle.id;
      final saved = await ref.read(driveRepositoryProvider).saveImportedDrive(
            gpxXml: xml,
            vehicleId: primaryId,
            fallbackTitle: file.name.replaceAll(
              RegExp(r'\.(gpx|xml)$', caseSensitive: false),
              '',
            ),
          );
      if (mounted) {
        context.push('/drives/${saved.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    }
  }

  Future<void> _importFromPaste() async {
    final ctrl = TextEditingController();
    String? xml;
    try {
      xml = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Paste GPX XML'),
          content: TextField(
            controller: ctrl,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: '<gpx version="1.1">...</gpx>',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: const Text('Import'),
            ),
          ],
        ),
      );
    } finally {
      ctrl.dispose();
    }
    if (!mounted || xml == null || xml.trim().isEmpty) return;
    try {
      final primaryId = ref.read(primaryVehicleProvider)?.vehicle.id;
      final saved = await ref.read(driveRepositoryProvider).saveImportedDrive(
            gpxXml: xml,
            vehicleId: primaryId,
          );
      if (mounted) {
        context.push('/drives/${saved.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorMapper.friendlyMessage(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final drivesAsync = ref.watch(filteredDrivesFeedProvider);
    final records =
        ref.watch(personalRecordsProvider).value ?? const PersonalRecords();
    final garage = ref.watch(garageVehiclesProvider).value ?? const [];
    final filter = ref.watch(drivesFilterProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final unit = ref.watch(appSettingsProvider).unitSystem;
    final scheme = Theme.of(context).colorScheme;

    final vehicleLookup = {
      for (final item in garage) item.vehicle.id: item.vehicle,
    };

    return Scaffold(
      appBar: AppBar(
        // Gene - Dec, 6, 2026: render custom Vaya logo mark in Drives app bar
        /*
        title: const Row(
          children: [
            Icon(Icons.speed_rounded, color: VayaColors.racingOrange),
            SizedBox(width: 8),
            Text('VAYA'),
          ],
        ),
        */
        title: const Row(
          children: [
            VayaLogoMark(
              size: 28,
              borderRadius: 7,
              excludeFromSemantics: true,
            ),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'VAYA',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          // Gene - Dec, 26, 2026: add 48dp Import GPX action button in Drives app bar
          IconButton(
            tooltip: 'Import GPX track',
            onPressed: _openImportGpxSheet,
            icon: const Icon(Icons.file_upload_outlined),
          ),
          // Gene - Dec, 23, 2026: give sync pill a 48dp hit area and live button label
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Semantics(
              button: true,
              liveRegion: true,
              label: '${_syncLabel(syncStatus)}, open profile',
              excludeSemantics: true,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => context.go('/profile'),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _SyncPill(snapshot: syncStatus),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _HeroSummaryCard(records: records, unit: unit),
          const SizedBox(height: 12),
          // Gene - Dec, 20, 2026: add drive search, sort menu, and mode filter chips
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) =>
                      ref.read(drivesFilterProvider.notifier).setSearchQuery(v),
                  decoration: InputDecoration(
                    hintText: 'Search drives or vehicles',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    suffixIconConstraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    suffixIcon: filter.searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              ref
                                  .read(drivesFilterProvider.notifier)
                                  .setSearchQuery('');
                            },
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<DriveSortOrder>(
                tooltip: 'Sort drives',
                initialValue: filter.sortOrder,
                onSelected: (order) =>
                    ref.read(drivesFilterProvider.notifier).setSortOrder(order),
                icon: const Icon(Icons.sort_rounded),
                itemBuilder: (_) => [
                  for (final order in DriveSortOrder.values)
                    PopupMenuItem(
                      value: order,
                      child: Row(
                        children: [
                          Icon(
                            order == filter.sortOrder
                                ? Icons.check_rounded
                                : Icons.circle_outlined,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(order.label),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected:
                      filter.vehicleType == null && filter.vehicleId == null,
                  onSelected: (_) => ref
                      .read(drivesFilterProvider.notifier)
                      .clearVehicleFilter(),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.directions_car_rounded, size: 15),
                  label: const Text('Cars'),
                  selected: filter.vehicleType == VehicleType.car,
                  onSelected: (_) => ref
                      .read(drivesFilterProvider.notifier)
                      .setVehicleType(VehicleType.car),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.two_wheeler_rounded, size: 15),
                  label: const Text('Motorcycles'),
                  selected: filter.vehicleType == VehicleType.motorcycle,
                  onSelected: (_) => ref
                      .read(drivesFilterProvider.notifier)
                      .setVehicleType(VehicleType.motorcycle),
                ),
                for (final item in garage) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(item.vehicle.displayName),
                    selected: filter.vehicleId == item.vehicle.id,
                    onSelected: (_) => ref
                        .read(drivesFilterProvider.notifier)
                        .setVehicleId(item.vehicle.id),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final mode in DriveMode.values) ...[
                  ChoiceChip(
                    avatar: Icon(mode.icon, size: 15),
                    label: Text(mode.label),
                    selected: filter.mode == mode,
                    onSelected: (_) =>
                        ref.read(drivesFilterProvider.notifier).setMode(mode),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          drivesAsync.when(
            loading: () => Padding(
              padding: const EdgeInsets.all(36),
              child: Center(
                child: Semantics(
                  label: 'Loading drives',
                  child: const CircularProgressIndicator(),
                ),
              ),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.all(24),
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Text(
                  ErrorMapper.friendlyMessage(err),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            data: (drives) {
              if (drives.isEmpty) {
                if (filter.hasActiveFilters && records.totalDrives > 0) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.filter_list_off_rounded,
                            size: 40,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No matching drives',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Try clearing your search or filters to see all drives.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          const SizedBox(height: 14),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              _searchCtrl.clear();
                              ref.read(drivesFilterProvider.notifier).clear();
                            },
                            icon: const Icon(Icons.clear_all_rounded),
                            label: const Text('Clear Filters'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        // Gene - Dec, 8, 2026: show Vaya logo mark on empty drives card
                        /*
                        Icon(
                          Icons.route_rounded,
                          size: 48,
                          color: scheme.primary,
                        ),
                        */
                        const VayaLogoMark(size: 56, borderRadius: 15),
                        const SizedBox(height: 12),
                        Text(
                          'No drives logged yet',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Record your first cruise or canyon run, or load a sample drive to explore speed maps, charts, and Brag Cards.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: () => context.go('/record'),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('Start First Drive'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _seedingSample ? null : _seedSample,
                              icon: _seedingSample
                                  ? const SizedBox(
                                      height: 16,
                                      width: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.auto_awesome_rounded),
                              label: const Text('Load Sample Drive'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  for (final drive in drives) ...[
                    _DriveFeedCard(
                      drive: drive,
                      vehicle: drive.vehicleId != null
                          ? vehicleLookup[drive.vehicleId!]
                          : null,
                      unit: unit,
                      isTopSpeedPr: records.topSpeedDriveId == drive.id &&
                          records.topSpeedMps > 0,
                      isLongestPr: records.longestDriveId == drive.id &&
                          records.longestDistanceMeters > 0,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HeroSummaryCard extends StatelessWidget {
  const _HeroSummaryCard({required this.records, required this.unit});

  final PersonalRecords records;
  final UnitSystem unit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    // Gene - Dec, 6, 2026: remove unused textTheme variable
    // final textTheme = Theme.of(context).textTheme;

    // Gene - Dec, 6, 2026: use raised neumorphic container and electric emerald accent
    /*
    return Card(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            _HeroMetric(
              label: 'TOTAL DIST',
              value: UnitsFormatter.formatDistance(
                records.totalDistanceMeters,
                unit,
              ),
              accent: scheme.secondary,
            ),
            _HeroMetric(
              label: 'DRIVES',
              value: records.totalDrives.toString(),
            ),
            _HeroMetric(
              label: 'TOP SPEED PR',
              value: records.topSpeedMps > 0
                  ? UnitsFormatter.formatSpeed(records.topSpeedMps, unit)
                  : '--',
              accent: VayaColors.racingOrange,
            ),
          ],
        ),
      ),
    );
    */
    final isCompact = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(1.0) >= 1.4;

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: isCompact
          ? Wrap(
              spacing: 16,
              runSpacing: 10,
              children: [
                _HeroMetricCompact(
                  label: 'TOTAL DIST',
                  value: UnitsFormatter.formatDistance(
                    records.totalDistanceMeters,
                    unit,
                  ),
                  accent: scheme.secondary,
                ),
                _HeroMetricCompact(
                  label: 'DRIVES',
                  value: records.totalDrives.toString(),
                ),
                _HeroMetricCompact(
                  label: 'TOP SPEED PR',
                  value: records.topSpeedMps > 0
                      ? UnitsFormatter.formatSpeed(records.topSpeedMps, unit)
                      : '--',
                  accent: semantic.emerald,
                ),
              ],
            )
          : Row(
              children: [
                _HeroMetric(
                  label: 'TOTAL DIST',
                  value: UnitsFormatter.formatDistance(
                    records.totalDistanceMeters,
                    unit,
                  ),
                  accent: scheme.secondary,
                ),
                _HeroMetric(
                  label: 'DRIVES',
                  value: records.totalDrives.toString(),
                ),
                _HeroMetric(
                  label: 'TOP SPEED PR',
                  value: records.topSpeedMps > 0
                      ? UnitsFormatter.formatSpeed(records.topSpeedMps, unit)
                      : '--',
                  // Gene - Dec, 23, 2026: use light-safe emerald accent
                  // accent: VayaColors.electricEmerald,
                  accent: semantic.emerald,
                ),
              ],
            ),
    );
  }
}

class _HeroMetricCompact extends StatelessWidget {
  const _HeroMetricCompact({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontSize: 10,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: VayaTypography.tabularStyle(
            textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: accent ?? scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: VayaTypography.tabularStyle(
              textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent ?? scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _syncLabel(SyncStatusSnapshot snapshot) {
  return switch (snapshot.phase) {
    SyncEnginePhase.syncing => 'Syncing',
    SyncEnginePhase.synced => 'Cloud Synced',
    SyncEnginePhase.offline => 'Offline',
    SyncEnginePhase.error => 'Sync Error',
    SyncEnginePhase.unconfigured || SyncEnginePhase.localGuest => 'Local Mode',
    SyncEnginePhase.idle => snapshot.pendingCount > 0
        ? '${snapshot.pendingCount} Pending'
        : 'Ready',
  };
}

class _SyncPill extends StatelessWidget {
  const _SyncPill({required this.snapshot});

  final SyncStatusSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    return switch (snapshot.phase) {
      SyncEnginePhase.syncing => const StatusBadge(
          label: 'Syncing',
          // Gene - Dec, 6, 2026: replace telemetryCyan with electricCobalt
          // color: VayaColors.telemetryCyan,
          color: VayaColors.electricCobalt,
          compact: true,
        ),
      SyncEnginePhase.synced => const StatusBadge(
          label: 'Cloud Synced',
          color: VayaColors.success,
          compact: true,
        ),
      SyncEnginePhase.offline => const StatusBadge(
          label: 'Offline',
          color: VayaColors.warning,
          compact: true,
        ),
      SyncEnginePhase.error => const StatusBadge(
          label: 'Sync Error',
          color: VayaColors.error,
          compact: true,
        ),
      SyncEnginePhase.unconfigured || SyncEnginePhase.localGuest => const StatusBadge(
          label: 'Local Mode',
          // Gene - Dec, 6, 2026: replace telemetryCyan with electricCobalt
          // color: VayaColors.telemetryCyan,
          color: VayaColors.electricCobalt,
          compact: true,
        ),
      SyncEnginePhase.idle => StatusBadge(
          label: snapshot.pendingCount > 0
              ? '${snapshot.pendingCount} Pending'
              : 'Ready',
          color: VayaColors.success,
          compact: true,
        ),
    };
  }
}

class _DriveFeedCard extends StatelessWidget {
  const _DriveFeedCard({
    required this.drive,
    required this.vehicle,
    required this.unit,
    required this.isTopSpeedPr,
    required this.isLongestPr,
  });

  final DriveRecord drive;
  final Vehicle? vehicle;
  final UnitSystem unit;
  final bool isTopSpeedPr;
  final bool isLongestPr;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = VayaSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final dateLabel = DateFormat('MMM d, y • h:mm a')
        .format(drive.startedAt.toLocal());
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) >= 1.4;

    // Gene - Dec, 6, 2026: sculpt drive card with raised surface and inset route preview
    // Gene - Dec, 23, 2026: wrap badges, adapt stats at large text, and use light-safe accents
    // Gene - Dec, 25, 2026: decouple card tap area from Share IconButton so buttons never nest in semantics
    final cardSemantics =
        '${drive.title}, ${UnitsFormatter.formatDistance(drive.distanceMeters, unit)}, top speed ${UnitsFormatter.formatSpeed(drive.maxSpeedMps, unit)}';
    final brightness = Theme.of(context).brightness;
    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: 'Open $cardSemantics',
            excludeSemantics: true,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                onTap: () => context.push('/drives/${drive.id}'),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  child: NeuSurface(
                    style: NeuStyle.inset,
                    borderRadius: 14,
                    height: 112,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ExcludeSemantics(
                          child: CustomPaint(
                            painter: RouteThumbnailPainter(
                              samples: drive.telemetrySamples,
                              strokeWidth: 3.4,
                              gridColor: scheme.onSurface,
                              brightness: brightness,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                StatusBadge(
                                  label: drive.mode.label,
                                  color: VayaColors.electricEmerald,
                                  icon: drive.mode.icon,
                                  compact: true,
                                ),
                                if (isTopSpeedPr || isLongestPr)
                                  StatusBadge(
                                    label: isTopSpeedPr
                                        ? 'TOP SPEED PR'
                                        : 'LONGEST PR',
                                    color: VayaColors.warning,
                                    icon: Icons.emoji_events_rounded,
                                    compact: true,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: 'View details for ${drive.title}',
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => context.push('/drives/${drive.id}'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    drive.title,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    vehicle == null
                                        ? dateLabel
                                        : '${vehicle!.displayName} • $dateLabel',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Share Brag Card',
                      onPressed: () =>
                          context.push('/drives/${drive.id}/share'),
                      icon: const Icon(Icons.ios_share_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (isLargeText) ...[
                  Row(
                    children: [
                      _CardStat(
                        label: 'Distance',
                        value: UnitsFormatter.formatDistance(
                          drive.distanceMeters,
                          unit,
                        ),
                      ),
                      _CardStat(
                        label: 'Time',
                        value: UnitsFormatter.formatDuration(
                          drive.movingDurationSec > 0
                              ? drive.movingDurationSec
                              : drive.durationSec,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _CardStat(
                        label: 'Top Speed',
                        value: UnitsFormatter.formatSpeed(
                          drive.maxSpeedMps,
                          unit,
                        ),
                        color: semantic.peak,
                      ),
                      _CardStat(
                        label: 'Avg',
                        value: UnitsFormatter.formatSpeed(
                          drive.avgSpeedMps,
                          unit,
                        ),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      _CardStat(
                        label: 'Distance',
                        value: UnitsFormatter.formatDistance(
                          drive.distanceMeters,
                          unit,
                        ),
                      ),
                      _CardStat(
                        label: 'Time',
                        value: UnitsFormatter.formatDuration(
                          drive.movingDurationSec > 0
                              ? drive.movingDurationSec
                              : drive.durationSec,
                        ),
                      ),
                      _CardStat(
                        label: 'Top Speed',
                        value: UnitsFormatter.formatSpeed(
                          drive.maxSpeedMps,
                          unit,
                        ),
                        color: semantic.peak,
                      ),
                      _CardStat(
                        label: 'Avg',
                        value: UnitsFormatter.formatSpeed(
                          drive.avgSpeedMps,
                          unit,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  /*
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dateLabel = DateFormat('MMM d, y • h:mm a')
        .format(drive.startedAt.toLocal());

    // Gene - Dec, 6, 2026: sculpt drive card with raised surface and inset route preview
    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 20,
      onTap: () => context.push('/drives/${drive.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: NeuSurface(
              style: NeuStyle.inset,
              borderRadius: 14,
              height: 112,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CustomPaint(
                    painter: RouteThumbnailPainter(
                      samples: drive.telemetrySamples,
                      strokeWidth: 3.4,
                      gridColor: scheme.onSurface,
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: StatusBadge(
                      label: drive.mode.label,
                      color: VayaColors.electricEmerald,
                      icon: drive.mode.icon,
                      compact: true,
                    ),
                  ),
                  if (isTopSpeedPr || isLongestPr)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: StatusBadge(
                        label: isTopSpeedPr ? 'TOP SPEED PR' : 'LONGEST PR',
                        color: VayaColors.warning,
                        icon: Icons.emoji_events_rounded,
                        compact: true,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            drive.title,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            vehicle == null
                                ? dateLabel
                                : '${vehicle!.displayName} • $dateLabel',
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Share Brag Card',
                      onPressed: () =>
                          context.push('/drives/${drive.id}/share'),
                      icon: const Icon(Icons.ios_share_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _CardStat(
                      label: 'Distance',
                      value: UnitsFormatter.formatDistance(
                        drive.distanceMeters,
                        unit,
                      ),
                    ),
                    _CardStat(
                      label: 'Time',
                      value: UnitsFormatter.formatDuration(
                        drive.movingDurationSec > 0
                            ? drive.movingDurationSec
                            : drive.durationSec,
                      ),
                    ),
                    _CardStat(
                      label: 'Top Speed',
                      value: UnitsFormatter.formatSpeed(
                        drive.maxSpeedMps,
                        unit,
                      ),
                      color: VayaColors.speedPeak,
                    ),
                    _CardStat(
                      label: 'Avg',
                      value: UnitsFormatter.formatSpeed(
                        drive.avgSpeedMps,
                        unit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  */
}

class _CardStat extends StatelessWidget {
  const _CardStat({
    required this.label,
    required this.value,
    this.color,
  });

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: VayaTypography.tabularStyle(
                textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color ?? scheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
