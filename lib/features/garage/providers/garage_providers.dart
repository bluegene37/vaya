import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vaya/data/repositories/vehicle_repository.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

class GarageFilterNotifier extends Notifier<VehicleType?> {
  @override
  VehicleType? build() => null;

  void setFilter(VehicleType? type) {
    state = type;
  }
}

final garageFilterProvider =
    NotifierProvider<GarageFilterNotifier, VehicleType?>(
  GarageFilterNotifier.new,
);

final garageVehiclesProvider = StreamProvider<List<VehicleWithStats>>((ref) {
  return ref.watch(vehicleRepositoryProvider).watchGarage();
});

final filteredGarageVehiclesProvider =
    Provider<AsyncValue<List<VehicleWithStats>>>((ref) {
  final filter = ref.watch(garageFilterProvider);
  final vehiclesAsync = ref.watch(garageVehiclesProvider);
  return vehiclesAsync.whenData((list) {
    if (filter == null) return list;
    return list.where((v) => v.vehicle.type == filter).toList();
  });
});

final primaryVehicleProvider = Provider<VehicleWithStats?>((ref) {
  final list = ref.watch(garageVehiclesProvider).value ?? const [];
  if (list.isEmpty) return null;
  return list.firstWhere(
    (v) => v.vehicle.isPrimary,
    orElse: () => list.first,
  );
});

final vehicleDetailProvider =
    StreamProvider.family<VehicleWithStats?, String>((ref, id) {
  return ref.watch(vehicleRepositoryProvider).watchVehicle(id);
});
