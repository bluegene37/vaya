import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:vaya/core/providers/database_provider.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/repositories/auth_repository.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

class VehicleRepository {
  // Gene - Dec, 6, 2026: use Dart 3.14 private named initializing formals
  /*
  VehicleRepository({
    required AppDatabase db,
    required String userId,
  })  : this._db = db,
        this._userId = userId;
  */
  VehicleRepository({
    required this._db,
    required this._userId,
  });

  final AppDatabase _db;
  final String _userId;
  static const _uuid = Uuid();

  bool get _isGuest => _userId == DriverProfile.guestId;

  Stream<List<VehicleWithStats>> watchGarage() {
    return _db.vehiclesDao.watchVehiclesWithStats(_userId);
  }

  Stream<VehicleWithStats?> watchVehicle(String id) {
    return _db.vehiclesDao.watchVehicleWithStats(id);
  }

  // Gene - Dec, 23, 2026: clear stale photoUrl when cover photo changes or is removed
  /*
  Future<Vehicle> saveVehicle({
    String? id,
    required VehicleType type,
    required String nickname,
    required String make,
    required String model,
    int? year,
    String? trim,
    required String colorHex,
    String? engineSpec,
    int? horsepower,
    List<String> mods = const [],
    String? photoPath,
    String? photoUrl,
    bool isPrimary = false,
  }) async {
    final now = DateTime.now().toUtc();
    final existing = id == null ? null : await _db.vehiclesDao.getById(id);

    final vehicle = Vehicle(
      id: existing?.id ?? id ?? _uuid.v4(),
      userId: existing?.userId ?? _userId,
      type: type,
      nickname: nickname.trim(),
      make: make.trim(),
      model: model.trim(),
      year: year,
      trim: trim?.trim().isEmpty == true ? null : trim?.trim(),
      colorHex: colorHex,
      engineSpec:
          engineSpec?.trim().isEmpty == true ? null : engineSpec?.trim(),
      horsepower: horsepower,
      mods: mods,
      photoPath: photoPath,
      photoUrl: photoUrl ?? existing?.photoUrl,
      isPrimary: isPrimary,
      syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    await _db.vehiclesDao.upsertVehicle(vehicle, queueSync: !_isGuest);
    return vehicle;
  }
  */
  Future<Vehicle> saveVehicle({
    String? id,
    required VehicleType type,
    required String nickname,
    required String make,
    required String model,
    int? year,
    String? trim,
    required String colorHex,
    String? engineSpec,
    int? horsepower,
    List<String> mods = const [],
    String? photoPath,
    String? photoUrl,
    bool clearPhoto = false,
    bool isPrimary = false,
  }) async {
    final now = DateTime.now().toUtc();
    final existing = id == null ? null : await _db.vehiclesDao.getById(id);
    final effectivePhotoPath = clearPhoto ? null : photoPath;
    // Gene - Dec, 23, 2026: only clear photoUrl on edit when local photoPath changes
    final photoChanged = clearPhoto ||
        (existing != null && effectivePhotoPath != existing.photoPath);
    final effectivePhotoUrl = clearPhoto
        ? null
        : (photoChanged ? null : (photoUrl ?? existing?.photoUrl));

    final vehicle = Vehicle(
      id: existing?.id ?? id ?? _uuid.v4(),
      userId: existing?.userId ?? _userId,
      type: type,
      nickname: nickname.trim(),
      make: make.trim(),
      model: model.trim(),
      year: year,
      trim: trim?.trim().isEmpty == true ? null : trim?.trim(),
      colorHex: colorHex,
      engineSpec:
          engineSpec?.trim().isEmpty == true ? null : engineSpec?.trim(),
      horsepower: horsepower,
      mods: mods,
      photoPath: effectivePhotoPath,
      photoUrl: effectivePhotoUrl,
      isPrimary: isPrimary,
      syncState: _isGuest ? SyncState.localOnly : SyncState.pending,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    await _db.vehiclesDao.upsertVehicle(vehicle, queueSync: !_isGuest);
    return vehicle;
  }

  Future<void> setPrimary(String vehicleId) {
    return _db.vehiclesDao.setPrimaryVehicle(
      _userId,
      vehicleId,
      queueSync: !_isGuest,
    );
  }

  Future<void> deleteVehicle(String vehicleId) {
    return _db.vehiclesDao.softDeleteVehicle(
      vehicleId,
      queueSync: !_isGuest,
    );
  }
}

final vehicleRepositoryProvider = Provider<VehicleRepository>((ref) {
  return VehicleRepository(
    db: ref.watch(appDatabaseProvider),
    userId: ref.watch(activeUserIdProvider),
  );
});
