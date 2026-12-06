import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaya/data/repositories/drive_repository.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/features/garage/providers/garage_providers.dart';

@immutable
class DrivesFilter {
  const DrivesFilter({this.vehicleType, this.vehicleId});

  final VehicleType? vehicleType;
  final String? vehicleId;
}

class DrivesFilterNotifier extends Notifier<DrivesFilter> {
  @override
  DrivesFilter build() => const DrivesFilter();

  void setVehicleType(VehicleType? type) {
    state = DrivesFilter(vehicleType: type);
  }

  void setVehicleId(String? id) {
    state = DrivesFilter(vehicleId: id);
  }

  void clear() {
    state = const DrivesFilter();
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

  return drivesAsync.whenData((list) {
    if (filter.vehicleId != null) {
      return list.where((d) => d.vehicleId == filter.vehicleId).toList();
    }
    if (filter.vehicleType != null) {
      final matchingIds = garage
          .where((v) => v.vehicle.type == filter.vehicleType)
          .map((v) => v.vehicle.id)
          .toSet();
      return list.where((d) => matchingIds.contains(d.vehicleId)).toList();
    }
    return list;
  });
});

final driveDetailProvider =
    StreamProvider.family<DriveRecord?, String>((ref, id) {
  return ref.watch(driveRepositoryProvider).watchDrive(id);
});

final personalRecordsProvider = StreamProvider<PersonalRecords>((ref) {
  return ref.watch(driveRepositoryProvider).watchPersonalRecords();
});
