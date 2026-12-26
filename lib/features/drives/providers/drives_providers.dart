import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Gene - Dec, 26, 2026: add memoized drive analytics provider so replay ticks never recompute metrics
import 'package:vaya/core/providers/settings_providers.dart';
import 'package:vaya/core/utils/drive_telemetry_analyzer.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';

// Gene - Dec, 20, 2026: add search, drive mode filter, sort order, and raw points provider
enum DriveSortOrder {
  newest('Newest'),
  topSpeed('Top Speed'),
  longestDistance('Longest'),
  highestClimb('Most Climb');

  const DriveSortOrder(this.label);
  final String label;
}

@immutable
class DrivesFilter {
  const DrivesFilter({
    this.vehicleType,
    this.vehicleId,
    this.mode,
    this.searchQuery = '',
    this.sortOrder = DriveSortOrder.newest,
  });

  final VehicleType? vehicleType;
  final String? vehicleId;
  final DriveMode? mode;
  final String searchQuery;
  final DriveSortOrder sortOrder;

  bool get hasActiveFilters =>
      vehicleType != null ||
      vehicleId != null ||
      mode != null ||
      searchQuery.trim().isNotEmpty;

  DrivesFilter copyWith({
    VehicleType? vehicleType,
    bool clearVehicleType = false,
    String? vehicleId,
    bool clearVehicleId = false,
    DriveMode? mode,
    bool clearMode = false,
    String? searchQuery,
    DriveSortOrder? sortOrder,
  }) {
    return DrivesFilter(
      vehicleType: clearVehicleType ? null : (vehicleType ?? this.vehicleType),
      vehicleId: clearVehicleId ? null : (vehicleId ?? this.vehicleId),
      mode: clearMode ? null : (mode ?? this.mode),
      searchQuery: searchQuery ?? this.searchQuery,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }
}

class DrivesFilterNotifier extends Notifier<DrivesFilter> {
  @override
  DrivesFilter build() => const DrivesFilter();

  void setVehicleType(VehicleType? type) {
    state = state.copyWith(
      vehicleType: type,
      clearVehicleType: type == null,
      clearVehicleId: true,
    );
  }

  void setVehicleId(String? id) {
    state = state.copyWith(
      vehicleId: id,
      clearVehicleId: id == null,
      clearVehicleType: true,
    );
  }

  void clearVehicleFilter() {
    state = state.copyWith(clearVehicleType: true, clearVehicleId: true);
  }

  void setMode(DriveMode? mode) {
    state = state.copyWith(
      mode: state.mode == mode ? null : mode,
      clearMode: mode == null || state.mode == mode,
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setSortOrder(DriveSortOrder order) {
    state = state.copyWith(sortOrder: order);
  }

  void clear() {
    state = DrivesFilter(sortOrder: state.sortOrder);
  }
}

final drivesFilterProvider =
    NotifierProvider<DrivesFilterNotifier, DrivesFilter>(
  DrivesFilterNotifier.new,
);

final drivesFeedProvider = StreamProvider<List<DriveRecord>>((ref) {
  return ref.watch(driveRepositoryProvider).watchDrives();
});

final filteredDrivesFeedProvider =
    Provider<AsyncValue<List<DriveRecord>>>((ref) {
  final drivesAsync = ref.watch(drivesFeedProvider);
  final filter = ref.watch(drivesFilterProvider);
  final garage = ref.watch(garageVehiclesProvider).value ?? const [];
  final vehicleMap = {
    for (final v in garage) v.vehicle.id: v.vehicle,
  };

  return drivesAsync.whenData((list) {
    var result = list;
    if (filter.vehicleId != null) {
      result = result.where((d) => d.vehicleId == filter.vehicleId).toList();
    } else if (filter.vehicleType != null) {
      final matchingIds = garage
          .where((v) => v.vehicle.type == filter.vehicleType)
          .map((v) => v.vehicle.id)
          .toSet();
      result = result.where((d) => matchingIds.contains(d.vehicleId)).toList();
    }

    if (filter.mode != null) {
      result = result.where((d) => d.mode == filter.mode).toList();
    }

    final q = filter.searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      result = result.where((d) {
        final v = d.vehicleId != null ? vehicleMap[d.vehicleId!] : null;
        return d.title.toLowerCase().contains(q) ||
            (d.notes?.toLowerCase().contains(q) ?? false) ||
            (v?.displayName.toLowerCase().contains(q) ?? false) ||
            (v?.fullModelName.toLowerCase().contains(q) ?? false);
      }).toList();
    } else {
      result = List<DriveRecord>.from(result);
    }

    switch (filter.sortOrder) {
      case DriveSortOrder.newest:
        result.sort((a, b) => b.startedAt.compareTo(a.startedAt));
      case DriveSortOrder.topSpeed:
        result.sort((a, b) => b.maxSpeedMps.compareTo(a.maxSpeedMps));
      case DriveSortOrder.longestDistance:
        result.sort((a, b) => b.distanceMeters.compareTo(a.distanceMeters));
      case DriveSortOrder.highestClimb:
        result.sort((a, b) => b.elevationGainM.compareTo(a.elevationGainM));
    }

    return result;
  });
});

final driveDetailProvider =
    StreamProvider.family<DriveRecord?, String>((ref, id) {
  return ref.watch(driveRepositoryProvider).watchDrive(id);
});

final driveRawPointsProvider =
    FutureProvider.family<List<RoutePointData>, String>((ref, driveId) {
  return ref.watch(driveRepositoryProvider).getRawPoints(driveId);
});

final personalRecordsProvider = StreamProvider<PersonalRecords>((ref) {
  return ref.watch(driveRepositoryProvider).watchPersonalRecords();
});

// Gene - Dec, 26, 2026: memoized telemetry analysis keyed by driveId and unit system
final driveAnalyticsProvider =
    Provider.family<DriveAnalytics, String>((ref, driveId) {
  final drive = ref.watch(driveDetailProvider(driveId)).value;
  if (drive == null) return const DriveAnalytics();
  final rawPoints = ref.watch(driveRawPointsProvider(driveId)).value ?? const [];
  final unit = ref.watch(appSettingsProvider.select((s) => s.unitSystem));
  return DriveTelemetryAnalyzer.analyze(
    rawPoints: rawPoints,
    fallbackSamples: drive.telemetrySamples,
    unit: unit,
  );
});
