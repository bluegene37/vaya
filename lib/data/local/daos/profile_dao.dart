import 'package:drift/drift.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/local/db_mappers.dart';
import 'package:vaya/data/local/tables/driver_profiles_table.dart';
import 'package:vaya/data/local/tables/drives_table.dart';
import 'package:vaya/data/local/tables/vehicles_table.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';

part 'profile_dao.g.dart';

@DriftAccessor(tables: [DriverProfiles, Vehicles, Drives])
class ProfileDao extends DatabaseAccessor<AppDatabase> with _$ProfileDaoMixin {
  ProfileDao(super.db);

  Future<DriverProfile> ensureGuestProfile() async {
    final existing = await getById(DriverProfile.guestId);
    if (existing != null) return existing;

    final now = DateTime.now().toUtc();
    final guest = DriverProfile(
      id: DriverProfile.guestId,
      username: 'driver',
      displayName: 'Guest Driver',
      preferredUnit: UnitSystem.metric,
      isGuest: true,
      createdAt: now,
      updatedAt: now,
    );
    await upsertProfile(guest);
    return guest;
  }

  Future<DriverProfile?> getById(String id) async {
    final row = await (select(driverProfiles)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : DbMappers.profileToDomain(row);
  }

  Stream<DriverProfile?> watchById(String id) {
    return (select(driverProfiles)..where((t) => t.id.equals(id)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : DbMappers.profileToDomain(row));
  }

  Future<void> upsertProfile(DriverProfile profile) async {
    await into(driverProfiles)
        .insertOnConflictUpdate(DbMappers.profileToCompanion(profile));
  }

  /// Reassigns guest vehicles and drives to an authenticated cloud user
  /// and queues them for upload.
  Future<int> claimGuestData(String newUserId) async {
    if (newUserId == DriverProfile.guestId) return 0;

    return transaction(() async {
      final now = DateTime.now().toUtc();

      final guestVehicles = await (select(vehicles)
            ..where((t) => t.userId.equals(DriverProfile.guestId)))
          .get();
      final guestDrives = await (select(drives)
            ..where(
              (t) =>
                  t.userId.equals(DriverProfile.guestId) &
                  t.isRecording.equals(false),
            ))
          .get();

      for (final v in guestVehicles) {
        await (update(vehicles)..where((t) => t.id.equals(v.id))).write(
          VehiclesCompanion(
            userId: Value(newUserId),
            syncState: Value(SyncState.pending.key),
            updatedAt: Value(now),
          ),
        );
        await db.syncOutboxDao.enqueue(
          entityType: 'vehicle',
          entityId: v.id,
          operation: v.deletedAt == null ? 'upsert' : 'delete',
        );
      }

      for (final d in guestDrives) {
        await (update(drives)..where((t) => t.id.equals(d.id))).write(
          DrivesCompanion(
            userId: Value(newUserId),
            syncState: Value(SyncState.pending.key),
            updatedAt: Value(now),
          ),
        );
        await db.syncOutboxDao.enqueue(
          entityType: 'drive',
          entityId: d.id,
          operation: d.deletedAt == null ? 'upsert' : 'delete',
        );
      }

      return guestVehicles.length + guestDrives.length;
    });
  }
}
