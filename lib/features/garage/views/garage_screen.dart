// Gene - Dec, 6, 2026: use material_ui instead of deprecated flutter/material
// import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/theme/vaya_theme.dart';
// Gene - Dec, 25, 2026: map garage stream errors to friendly messages
import 'package:vaya/core/utils/error_mapper.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/core/widgets/status_badge.dart';
// Gene - Dec, 6, 2026: import NeuSurface for neumorphic garage cards
import 'package:vaya/core/widgets/neu_surface.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';
import 'package:vaya/features/garage/widgets/vehicle_avatar.dart';

class GarageScreen extends ConsumerWidget {
  const GarageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(garageFilterProvider);
    final vehiclesAsync = ref.watch(filteredGarageVehiclesProvider);
    final unit = ref.watch(appSettingsProvider).unitSystem;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Garage'),
        actions: [
          IconButton(
            tooltip: 'Add Vehicle',
            onPressed: () => context.push('/garage/new'),
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'garage_fab',
        onPressed: () => context.push('/garage/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Ride'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            // Gene - Dec, 6, 2026: make filter chips horizontally scrollable on narrow phones
            /*
            child: Row(
              children: [
            */
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                _FilterPill(
                  label: 'All',
                  selected: filter == null,
                  onTap: () =>
                      ref.read(garageFilterProvider.notifier).setFilter(null),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Cars',
                  icon: Icons.directions_car_rounded,
                  selected: filter == VehicleType.car,
                  onTap: () => ref
                      .read(garageFilterProvider.notifier)
                      .setFilter(VehicleType.car),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Motorcycles',
                  icon: Icons.two_wheeler_rounded,
                  selected: filter == VehicleType.motorcycle,
                  onTap: () => ref
                      .read(garageFilterProvider.notifier)
                      .setFilter(VehicleType.motorcycle),
                ),
              ],
            ),
            ),
          ),
          Expanded(
            child: vehiclesAsync.when(
              loading: () => Center(
                child: Semantics(
                  label: 'Loading garage vehicles',
                  child: const CircularProgressIndicator(),
                ),
              ),
              error: (err, _) => Center(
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
              data: (items) {
                if (items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.garage_rounded,
                              size: 48,
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            filter == null
                                ? 'Your garage is empty'
                                : 'No ${filter.label.toLowerCase()}s yet',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Add your car or motorcycle with its engine specs and mods to track per-vehicle mileage and top speed records.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: () => context.push('/garage/new'),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Add Your First Vehicle'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: items.length,
                  // Gene - Dec, 6, 2026: single underscore per unnecessary_underscores lint
                  // separatorBuilder: (_, __) => const SizedBox(height: 14),
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    return _VehicleCard(
                      item: items[index],
                      unit: unit,
                      onTap: () =>
                          context.push('/garage/${items[index].vehicle.id}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15),
            const SizedBox(width: 6),
          ],
          Text(label),
        ],
      ),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.item,
    required this.unit,
    required this.onTap,
  });

  final VehicleWithStats item;
  final UnitSystem unit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = item.vehicle;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = parseVehicleColor(v.colorHex);

    // Gene - Dec, 6, 2026: render vehicle card on raised neumorphic surface
    // Gene - Dec, 23, 2026: add semantics label for screen readers
    // Gene - Dec, 25, 2026: exclude duplicate child semantics and wrap mini stats at large text scales
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) >= 1.4;
    return NeuSurface(
      style: NeuStyle.raised,
      borderRadius: 20,
      semanticsLabel:
          '${v.displayName}, ${v.fullModelName}, ${item.totalDrives} drives, ${UnitsFormatter.formatDistance(item.totalDistanceMeters, unit)}${item.topSpeedMps > 0 ? ', top speed ${UnitsFormatter.formatSpeed(item.topSpeedMps, unit)}' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: Stack(
              children: [
                VehicleCoverBanner(
                  vehicle: v,
                  height: 136,
                  borderRadius: BorderRadius.circular(14),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: StatusBadge(
                    label: v.type.label,
                    color: accent,
                    icon: v.type.icon,
                  ),
                ),
                if (v.isPrimary)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: StatusBadge(
                      label: 'PRIMARY',
                      color: VayaColors.warning,
                      icon: Icons.star_rounded,
                    ),
                  ),
              ],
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
                            v.displayName,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (v.nickname.isNotEmpty)
                            Text(
                              v.fullModelName,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (v.horsepower != null)
                      StatusBadge(
                        label: '${v.horsepower} HP',
                        color: scheme.secondary,
                        icon: Icons.bolt_rounded,
                        compact: true,
                      ),
                  ],
                ),
                if (v.engineSpec != null && v.engineSpec!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    v.engineSpec!,
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 12),
                if (isLargeText)
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _MiniStatCompact(
                        label: 'Drives',
                        value: item.totalDrives.toString(),
                      ),
                      _MiniStatCompact(
                        label: 'Distance',
                        value: UnitsFormatter.formatDistance(
                          item.totalDistanceMeters,
                          unit,
                        ),
                      ),
                      _MiniStatCompact(
                        label: 'Top Speed',
                        value: item.topSpeedMps > 0
                            ? UnitsFormatter.formatSpeed(item.topSpeedMps, unit)
                            : '--',
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      _MiniStat(
                        label: 'Drives',
                        value: item.totalDrives.toString(),
                      ),
                      _MiniStat(
                        label: 'Distance',
                        value: UnitsFormatter.formatDistance(
                          item.totalDistanceMeters,
                          unit,
                        ),
                      ),
                      _MiniStat(
                        label: 'Top Speed',
                        value: item.topSpeedMps > 0
                            ? UnitsFormatter.formatSpeed(item.topSpeedMps, unit)
                            : '--',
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
}

class _MiniStatCompact extends StatelessWidget {
  const _MiniStatCompact({required this.label, required this.value});

  final String label;
  final String value;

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
          style: textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: VayaTypography.tabularStyle(
            textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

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
          Text(
            value,
            style: VayaTypography.tabularStyle(
              textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
