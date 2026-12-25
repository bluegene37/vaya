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
  // Gene - Dec, 25, 2026: avoid duplicate primary vehicles on guest import and add local user cleanup on sign-out
  /*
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
  */
  Future<int> claimGuestData(String newUserId) async {
    if (newUserId == DriverProfile.guestId) return 0;

    return transaction(() async {
      final now = DateTime.now().toUtc();
      final existingPrimary = await (select(vehicles)
            ..where(
              (t) =>
                  t.userId.equals(newUserId) &
                  t.deletedAt.isNull() &
                  t.isPrimary.equals(true),
            )
            ..limit(1))
          .getSingleOrNull();
      var hasActivePrimary = existingPrimary != null;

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
        var nextPrimary = v.isPrimary;
        if (v.isPrimary && v.deletedAt == null) {
          if (hasActivePrimary) {
            nextPrimary = false;
          } else {
            hasActivePrimary = true;
          }
        }
        await (update(vehicles)..where((t) => t.id.equals(v.id))).write(
          VehiclesCompanion(
            userId: Value(newUserId),
            isPrimary: Value(nextPrimary),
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

  /// Wipes a signed-in user's cached local rows and outbox entries without
  /// touching local guest data. Returns local media file paths to remove.
  Future<List<String>> clearLocalUserData(String userId) async {
    if (userId.isEmpty || userId == DriverProfile.guestId) return const [];

    return transaction(() async {
      final mediaPaths = <String>[];
      final userVehicles = await (select(vehicles)
            ..where((t) => t.userId.equals(userId)))
          .get();
      final userDrives = await (select(drives)
            ..where((t) => t.userId.equals(userId)))
          .get();

      final vehicleIds = <String>[];
      for (final v in userVehicles) {
        vehicleIds.add(v.id);
        if (v.photoPath != null && v.photoPath!.isNotEmpty) {
          mediaPaths.add(v.photoPath!);
        }
      }

      final driveIds = <String>[];
      for (final d in userDrives) {
        driveIds.add(d.id);
        final mapped = DbMappers.driveToDomain(d);
        mediaPaths.addAll(mapped.photoPaths.where((p) => p.isNotEmpty));
      }

      await db.syncOutboxDao.deleteForEntities('profile', [userId]);
      await db.syncOutboxDao.deleteForEntities('vehicle', vehicleIds);
      await db.syncOutboxDao.deleteForEntities('drive', driveIds);

      for (final driveId in driveIds) {
        await db.routePointsDao.deleteForDrive(driveId);
      }
      await (delete(drives)..where((t) => t.userId.equals(userId))).go();
      await (delete(vehicles)..where((t) => t.userId.equals(userId))).go();
      await (delete(driverProfiles)..where((t) => t.id.equals(userId))).go();
      await ensureGuestProfile();

      return mediaPaths;
    });
  }
}
