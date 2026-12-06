import 'package:drift/drift.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/local/db_mappers.dart';
import 'package:vaya/data/local/tables/drives_table.dart';
import 'package:vaya/domain/models/drive.dart';
import 'package:vaya/domain/models/driver_profile.dart';
import 'package:vaya/domain/models/enums.dart';

part 'drives_dao.g.dart';

@DriftAccessor(tables: [Drives])
class DrivesDao extends DatabaseAccessor<AppDatabase> with _$DrivesDaoMixin {
  DrivesDao(super.db);

  Stream<List<DriveRecord>> watchFinishedDrives(
    String userId, {
    String? vehicleId,
  }) {
    final query = select(drives)
      ..where((t) {
        var predicate = t.userId.equals(userId) &
            t.deletedAt.isNull() &
            t.isRecording.equals(false);
        if (vehicleId != null) {
          predicate = predicate & t.vehicleId.equals(vehicleId);
        }
        return predicate;
      })
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);

    return query.watch().map((rows) => rows.map(DbMappers.driveToDomain).toList());
  }

  Stream<DriveRecord?> watchDriveById(String id) {
    return (select(drives)
          ..where((t) => t.id.equals(id) & t.deletedAt.isNull()))
        .watchSingleOrNull()
        .map((row) => row == null ? null : DbMappers.driveToDomain(row));
  }

  Future<DriveRecord?> getById(String id) async {
    final row = await (select(drives)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : DbMappers.driveToDomain(row);
  }

  Future<DriveRecord?> findActiveRecording(String userId) async {
    final row = await (select(drives)
          ..where(
            (t) =>
                t.userId.equals(userId) &
                t.deletedAt.isNull() &
                t.isRecording.equals(true),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
          ..limit(1))
        .getSingleOrNull();
    return row == null ? null : DbMappers.driveToDomain(row);
  }

  Stream<PersonalRecords> watchPersonalRecords(String userId) {
    return watchFinishedDrives(userId).map((items) {
      if (items.isEmpty) return const PersonalRecords();

      var totalDistance = 0.0;
      var totalMoving = 0;
      var topSpeed = 0.0;
      String? topSpeedId;
      var longestDist = 0.0;
      String? longestId;
      var highestElev = 0.0;
      String? highestElevId;

      for (final d in items) {
        totalDistance += d.distanceMeters;
        totalMoving += d.movingDurationSec;

        if (d.maxSpeedMps >= topSpeed) {
          topSpeed = d.maxSpeedMps;
          topSpeedId = d.id;
        }
        if (d.distanceMeters >= longestDist) {
          longestDist = d.distanceMeters;
          longestId = d.id;
        }
        if (d.elevationGainM >= highestElev) {
          highestElev = d.elevationGainM;
          highestElevId = d.id;
        }
      }

      return PersonalRecords(
        totalDrives: items.length,
        totalDistanceMeters: totalDistance,
        totalMovingSeconds: totalMoving,
        topSpeedMps: topSpeed,
        topSpeedDriveId: topSpeedId,
        longestDistanceMeters: longestDist,
        longestDriveId: longestId,
        highestElevationGainM: highestElev,
        highestElevationDriveId: highestElevId,
      );
    });
  }

  Future<void> upsertDrive(
    DriveRecord drive, {
    bool queueSync = true,
  }) async {
    await transaction(() async {
      await into(drives)
          .insertOnConflictUpdate(DbMappers.driveToCompanion(drive));

      if (queueSync && !drive.isRecording) {
        await db.syncOutboxDao.enqueue(
          entityType: 'drive',
          entityId: drive.id,
          operation: drive.deletedAt == null ? 'upsert' : 'delete',
        );
      }
    });
  }

  Future<void> updateRecordingCheckpoint({
    required String driveId,
    required double distanceM,
    required int durationSec,
    required int movingDurationSec,
    required double maxSpeedMps,
    required double avgSpeedMps,
    required double elevationGainM,
    required double maxAltitudeM,
  }) async {
    await (update(drives)..where((t) => t.id.equals(driveId))).write(
      DrivesCompanion(
        distanceM: Value(distanceM),
        durationSec: Value(durationSec),
        movingDurationSec: Value(movingDurationSec),
        maxSpeedMps: Value(maxSpeedMps),
        avgSpeedMps: Value(avgSpeedMps),
        elevationGainM: Value(elevationGainM),
        maxAltitudeM: Value(maxAltitudeM),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  // Gene - Dec, 6, 2026: allow skipping outbox queue for local guest users
  // Future<void> softDeleteDrive(String id) async {
  Future<void> softDeleteDrive(String id, {bool queueSync = true}) async {
    await transaction(() async {
      final now = DateTime.now().toUtc();
      await (update(drives)..where((t) => t.id.equals(id))).write(
        DrivesCompanion(
          deletedAt: Value(now),
          isRecording: const Value(false),
          updatedAt: Value(now),
          // syncState: Value(SyncState.pending.key),
          syncState: Value(
            queueSync ? SyncState.pending.key : SyncState.localOnly.key,
          ),
        ),
      );
      if (queueSync) {
        await db.syncOutboxDao.enqueue(
          entityType: 'drive',
          entityId: id,
          operation: 'delete',
        );
      }
    });
  }

  Future<void> hardDeleteDrive(String id) async {
    await transaction(() async {
      await db.routePointsDao.deleteForDrive(id);
      await (delete(drives)..where((t) => t.id.equals(id))).go();
    });
  }
}
