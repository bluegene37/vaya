// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
// Gene - Dec, 26, 2026: compute per-vehicle sprint, G-force, and lean PRs on VehicleDetailScreen
import 'package:vaya/core/utils/drive_telemetry_analyzer.dart';
// Gene - Dec, 25, 2026: sanitize vehicle detail stream errors
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/kpi_card.dart';
// Gene - Dec, 20, 2026: add quick-record button and delete option on vehicle detail
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/core/widgets/route_thumbnail_painter.dart';
import 'package:vaya/core/widgets/status_badge.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
import 'package:vaya/data/repositories/vehicle_repository.dart';
import 'package:vaya/domain/models/drive.dart';
// Gene - Dec, 26, 2026: import UnitSystem enum for per-vehicle PR formatting
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:vaya/features/garage/widgets/vehicle_avatar.dart';
import 'package:vaya/features/recorder/providers/recorder_notifier.dart';

final _vehicleDrivesProvider =
    StreamProvider.family<List<DriveRecord>, String>((ref, vehicleId) {
  return ref.watch(driveRepositoryProvider).watchDrives(vehicleId: vehicleId);
});

class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});

  final String vehicleId;

  Future<void> _deleteVehicle(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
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
    if (confirmed != true) return;
    await ref.read(vehicleRepositoryProvider).deleteVehicle(id);
    if (context.mounted) context.go('/garage');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(vehicleDetailProvider(vehicleId));
    final drivesAsync = ref.watch(_vehicleDrivesProvider(vehicleId));
    final unit = ref.watch(appSettingsProvider).unitSystem;
    final scheme = Theme.of(context).colorScheme;

    return detailAsync.when(
      loading: () => Scaffold(
        body: Center(
          child: Semantics(
            label: 'Loading vehicle details',
            child: const CircularProgressIndicator(),
          ),
        ),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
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
        ),
      ),
      data: (item) {
        if (item == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Vehicle not found')),
          );
        }
        final v = item.vehicle;
        final accent = parseVehicleColor(v.colorHex);
        final semantic = VayaSemanticColors.of(context);

        return Scaffold(
          appBar: AppBar(
            title: Text(v.displayName),
            actions: [
              if (!v.isPrimary)
                IconButton(
                  tooltip: 'Set as Primary',
                  onPressed: () =>
                      ref.read(vehicleRepositoryProvider).setPrimary(v.id),
                  icon: const Icon(Icons.star_outline_rounded),
                ),
              IconButton(
                tooltip: 'Edit Vehicle',
                onPressed: () => context.push('/garage/${v.id}/edit'),
                icon: const Icon(Icons.edit_rounded),
              ),
              IconButton(
                tooltip: 'Remove Vehicle',
                onPressed: () => _deleteVehicle(context, ref, v.id),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              VehicleCoverBanner(
                vehicle: v,
                height: 190,
                borderRadius: BorderRadius.circular(18),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(
                    label: v.type.label,
                    color: accent,
                    icon: v.type.icon,
                  ),
                  if (v.isPrimary)
                    const StatusBadge(
                      label: 'PRIMARY VEHICLE',
                      color: VayaColors.warning,
                      icon: Icons.star_rounded,
                    ),
                  if (v.horsepower != null)
                    StatusBadge(
                      label: '${v.horsepower} HP',
                      color: scheme.secondary,
                      icon: Icons.bolt_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                v.fullModelName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (v.engineSpec != null && v.engineSpec!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  v.engineSpec!,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 16),
              NeuButton(
                onPressed: () {
                  ref.read(recorderProvider.notifier).selectVehicle(v.id);
                  context.go('/record');
                },
                icon: Icons.play_arrow_rounded,
                label: 'Record Drive with ${v.displayName}',
              ),
              const SizedBox(height: 16),
              // Gene - Dec, 25, 2026: stack vehicle KPIs at large text scales
              if (MediaQuery.textScalerOf(context).scale(1.0) >= 1.5) ...[
                KpiCard(
                  label: 'Drives',
                  value: item.totalDrives.toString(),
                  icon: Icons.route_rounded,
                ),
                const SizedBox(height: 10),
                KpiCard(
                  label: 'Distance',
                  value: UnitsFormatter.formatDistance(
                    item.totalDistanceMeters,
                    unit,
                    includeUnit: false,
                  ),
                  unit: UnitsFormatter.distanceUnit(unit),
                  icon: Icons.straighten_rounded,
                  accentColor: scheme.secondary,
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: KpiCard(
                        label: 'Drives',
                        value: item.totalDrives.toString(),
                        icon: Icons.route_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KpiCard(
                        label: 'Distance',
                        value: UnitsFormatter.formatDistance(
                          item.totalDistanceMeters,
                          unit,
                          includeUnit: false,
                        ),
                        unit: UnitsFormatter.distanceUnit(unit),
                        icon: Icons.straighten_rounded,
                        accentColor: scheme.secondary,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 10),
              KpiCard(
                label: 'Top Recorded Speed in ${v.displayName}',
                value: item.topSpeedMps > 0
                    ? UnitsFormatter.formatSpeed(
                        item.topSpeedMps,
                        unit,
                        includeUnit: false,
                      )
                    : '--',
                unit: item.topSpeedMps > 0
                    ? UnitsFormatter.speedUnit(unit)
                    : null,
                icon: Icons.speed_rounded,
                // Gene - Dec, 23, 2026: use light-safe peak color
                // accentColor: VayaColors.speedPeak,
                accentColor: semantic.peak,
              ),
              // Gene - Dec, 26, 2026: per-vehicle benchmark PRs (0-100/0-60, 1/4 mile, peak G, peak lean)
              if ((drivesAsync.value ?? const []).isNotEmpty) ...[
                const SizedBox(height: 12),
                _VehiclePrSummaryCard(
                  drives: drivesAsync.value!,
                  unit: unit,
                ),
              ],
              if (v.mods.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  'Mods & Setup',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mod in v.mods) Chip(label: Text(mod)),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'Drive History',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              drivesAsync.when(
                loading: () => Center(
                  child: Semantics(
                    label: 'Loading vehicle drive history',
                    child: const CircularProgressIndicator(),
                  ),
                ),
                error: (e, _) => Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(ErrorMapper.friendlyMessage(e)),
                ),
                data: (drives) {
                  if (drives.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'No drives recorded with ${v.displayName} yet.',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final d in drives)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: ListTile(
                              onTap: () => context.push('/drives/${d.id}'),
                              leading: ExcludeSemantics(
                                child: SizedBox(
                                  width: 56,
                                  height: 48,
                                  child: CustomPaint(
                                    painter: RouteThumbnailPainter(
                                      samples: d.telemetrySamples,
                                      strokeWidth: 2.2,
                                      showGrid: false,
                                      brightness: Theme.of(context).brightness,
                                    ),
                                  ),
                                ),
                              ),
                              title: Text(d.title),
                              subtitle: Text(
                                '${UnitsFormatter.formatDistance(d.distanceMeters, unit)} • ${UnitsFormatter.formatSpeed(d.maxSpeedMps, unit)} peak',
                              ),
                              trailing: const Icon(Icons.chevron_right_rounded),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

// Gene - Dec, 26, 2026: vehicle-scoped PR summary aggregating best sprints, peak G, and peak lean
class _VehiclePrSummaryCard extends StatelessWidget {
  const _VehiclePrSummaryCard({
    required this.drives,
    required this.unit,
  });

  final List<DriveRecord> drives;
  final UnitSystem unit;

  @override
  Widget build(BuildContext context) {
    double? bestSprint;
    double? bestQuarter;
    var bestG = 0.0;
    var bestLean = 0.0;

    for (final d in drives) {
      final a = DriveTelemetryAnalyzer.analyze(
        rawPoints: const [],
        fallbackSamples: d.telemetrySamples,
        unit: unit,
      );
      final s = unit == UnitSystem.metric
          ? a.zeroToHundredKmh?.durationSec
          : a.zeroToSixtyMph?.durationSec;
      if (s != null && (bestSprint == null || s < bestSprint)) {
        bestSprint = s;
      }
      final q = a.quarterMile?.durationSec;
      if (q != null && (bestQuarter == null || q < bestQuarter)) {
        bestQuarter = q;
      }
      if (a.maxCombinedG > bestG) bestG = a.maxCombinedG;
      if (a.maxLeanDeg > bestLean) bestLean = a.maxLeanDeg;
    }

    final semantic = VayaSemanticColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 16,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Vehicle PR Benchmarks',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _PrMiniCell(
                label: unit == UnitSystem.metric ? 'BEST 0-100' : 'BEST 0-60',
                value: bestSprint != null
                    ? '${bestSprint.toStringAsFixed(1)}s'
                    : '--',
                accent: semantic.emerald,
              ),
              _PrMiniCell(
                label: 'BEST 1/4 MI',
                value: bestQuarter != null
                    ? '${bestQuarter.toStringAsFixed(1)}s'
                    : '--',
                accent: semantic.cobalt,
              ),
              _PrMiniCell(
                label: 'PEAK G',
                value: bestG > 0.05 ? UnitsFormatter.formatGForce(bestG) : '--',
                accent: semantic.peak,
              ),
              _PrMiniCell(
                label: 'PEAK LEAN',
                value: bestLean >= 1.5
                    ? UnitsFormatter.formatLeanAngle(bestLean)
                    : '--',
                accent: scheme.onSurface,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrMiniCell extends StatelessWidget {
  const _PrMiniCell({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 9.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: VayaTypography.tabularStyle(
              textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
