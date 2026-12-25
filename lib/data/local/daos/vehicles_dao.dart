import 'package:drift/drift.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/local/db_mappers.dart';
import 'package:vaya/data/local/tables/drives_table.dart';
import 'package:vaya/data/local/tables/vehicles_table.dart';
import 'package:vaya/domain/models/enums.dart';
import 'package:vaya/domain/models/vehicle.dart';

part 'vehicles_dao.g.dart';

@DriftAccessor(tables: [Vehicles, Drives])
class VehiclesDao extends DatabaseAccessor<AppDatabase>
    with _$VehiclesDaoMixin {
  VehiclesDao(super.db);

  Stream<List<VehicleWithStats>> watchVehiclesWithStats(String userId) {
    final query =
        select(vehicles).join([
            leftOuterJoin(
              drives,
              drives.vehicleId.equalsExp(vehicles.id) &
                  drives.deletedAt.isNull() &
                  drives.isRecording.equals(false),
            ),
          ])
          ..where(vehicles.userId.equals(userId) & vehicles.deletedAt.isNull())
          ..orderBy([
            OrderingTerm.desc(vehicles.isPrimary),
            OrderingTerm.desc(vehicles.updatedAt),
          ]);

    return query.watch().map((rows) {
      final grouped = <String, _VehicleStatsAccumulator>{};
      final order = <String>[];

      for (final row in rows) {
        final vRow = row.readTable(vehicles);
        final dRow = row.readTableOrNull(drives);

        final acc = grouped.putIfAbsent(vRow.id, () {
          order.add(vRow.id);
          return _VehicleStatsAccumulator(DbMappers.vehicleToDomain(vRow));
        });

        if (dRow != null) {
          acc.drives += 1;
          acc.distanceM += dRow.distanceM;
          if (dRow.maxSpeedMps > acc.topSpeedMps) {
            acc.topSpeedMps = dRow.maxSpeedMps;
          }
        }
      }

      return [
        for (final id in order)
          VehicleWithStats(
            vehicle: grouped[id]!.vehicle,
            totalDrives: grouped[id]!.drives,
            totalDistanceMeters: grouped[id]!.distanceM,
            topSpeedMps: grouped[id]!.topSpeedMps,
          ),
      ];
    });
  }

  Stream<VehicleWithStats?> watchVehicleWithStats(String vehicleId) {
    final query = select(vehicles).join([
      leftOuterJoin(
        drives,
        drives.vehicleId.equalsExp(vehicles.id) &
            drives.deletedAt.isNull() &
            drives.isRecording.equals(false),
      ),
    ])..where(vehicles.id.equals(vehicleId) & vehicles.deletedAt.isNull());

    return query.watch().map((rows) {
      if (rows.isEmpty) return null;
      final vehicle = DbMappers.vehicleToDomain(rows.first.readTable(vehicles));
      var count = 0;
      var distance = 0.0;
      var topSpeed = 0.0;
      for (final row in rows) {
        final dRow = row.readTableOrNull(drives);
        if (dRow != null) {
          count += 1;
          distance += dRow.distanceM;
          if (dRow.maxSpeedMps > topSpeed) {
            topSpeed = dRow.maxSpeedMps;
          }
        }
      }
      return VehicleWithStats(
        vehicle: vehicle,
        totalDrives: count,
        totalDistanceMeters: distance,
        topSpeedMps: topSpeed,
      );
    });
  }

  Future<Vehicle?> getById(String id) async {
    final row = await (select(
      vehicles,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : DbMappers.vehicleToDomain(row);
  }

  Future<List<Vehicle>> getPendingForUser(String userId) async {
    final rows = await (select(
      vehicles,
    )..where((t) => t.userId.equals(userId) & t.deletedAt.isNull())).get();
    return rows.map(DbMappers.vehicleToDomain).toList();
  }

  // Gene - Dec, 25, 2026: enqueue demoted primary vehicles before the new primary so Postgres unique index never collides
  /*
  Future<void> upsertVehicle(Vehicle vehicle, {bool queueSync = true}) async {
    await transaction(() async {
      if (vehicle.isPrimary && vehicle.deletedAt == null) {
        await (update(vehicles)..where(
              (t) =>
                  t.userId.equals(vehicle.userId) &
                  t.id.isNotValue(vehicle.id) &
                  t.isPrimary.equals(true),
            ))
            .write(
              VehiclesCompanion(
                isPrimary: const Value(false),
                updatedAt: Value(DateTime.now().toUtc()),
                syncState: Value(
                  queueSync ? SyncState.pending.key : vehicle.syncState.key,
                ),
              ),
            );
      }

      await into(vehicles)
          .insertOnConflictUpdate(DbMappers.vehicleToCompanion(vehicle));

      if (queueSync) {
        await db.syncOutboxDao.enqueue(
          entityType: 'vehicle',
          entityId: vehicle.id,
          operation: vehicle.deletedAt == null ? 'upsert' : 'delete',
        );
      }
    });
  }
  */
  Future<void> upsertVehicle(Vehicle vehicle, {bool queueSync = true}) async {
    await transaction(() async {
      if (vehicle.isPrimary && vehicle.deletedAt == null) {
        final demoted = await (select(vehicles)..where(
              (t) =>
                  t.userId.equals(vehicle.userId) &
                  t.id.isNotValue(vehicle.id) &
                  t.isPrimary.equals(true),
            ))
            .get();
        final now = DateTime.now().toUtc();
        for (final oldPrimary in demoted) {
          await (update(vehicles)..where((t) => t.id.equals(oldPrimary.id)))
              .write(
                VehiclesCompanion(
                  isPrimary: const Value(false),
                  updatedAt: Value(now),
                  syncState: Value(
                    queueSync ? SyncState.pending.key : vehicle.syncState.key,
                  ),
                ),
              );
          if (queueSync) {
            await db.syncOutboxDao.enqueue(
              entityType: 'vehicle',
              entityId: oldPrimary.id,
              operation: 'upsert',
            );
          }
        }
      }

      await into(vehicles)
          .insertOnConflictUpdate(DbMappers.vehicleToCompanion(vehicle));

      if (queueSync) {
        await db.syncOutboxDao.enqueue(
          entityType: 'vehicle',
          entityId: vehicle.id,
          operation: vehicle.deletedAt == null ? 'upsert' : 'delete',
        );
      }
    });
  }

  // Gene - Dec, 6, 2026: allow skipping outbox queue for local guest users
  // Gene - Dec, 25, 2026: demote old primary rows before promoting the new primary
  // Future<void> setPrimaryVehicle(String userId, String vehicleId) async {
  Future<void> setPrimaryVehicle(
    String userId,
    String vehicleId, {
    bool queueSync = true,
  }) async {
    await transaction(() async {
      final now = DateTime.now().toUtc();
      final affected =
          await (select(vehicles)..where(
                (t) =>
                    t.userId.equals(userId) &
                    t.deletedAt.isNull() &
                    (t.isPrimary.equals(true) | t.id.equals(vehicleId)),
              ))
              .get();

      // Demote existing primary rows first so outbox order matches the unique index.
      affected.sort((a, b) {
        final aIsTarget = a.id == vehicleId ? 1 : 0;
        final bIsTarget = b.id == vehicleId ? 1 : 0;
        return aIsTarget.compareTo(bIsTarget);
      });

      for (final row in affected) {
        final nextPrimary = row.id == vehicleId;
        if (row.isPrimary == nextPrimary) continue;
        await (update(vehicles)..where((t) => t.id.equals(row.id))).write(
          VehiclesCompanion(
            isPrimary: Value(nextPrimary),
            updatedAt: Value(now),
            // Gene - Dec, 6, 2026: keep local_only state when queueSync is false
            // syncState: Value(SyncState.pending.key),
            syncState: Value(
              queueSync ? SyncState.pending.key : SyncState.localOnly.key,
            ),
          ),
        );
        // if (true) {
        if (queueSync) {
          await db.syncOutboxDao.enqueue(
            entityType: 'vehicle',
            entityId: row.id,
            operation: 'upsert',
          );
        }
      }
    });
  }

  // Gene - Dec, 6, 2026: allow skipping outbox queue for local guest users
  // Future<void> softDeleteVehicle(String id) async {
  Future<void> softDeleteVehicle(String id, {bool queueSync = true}) async {
    await transaction(() async {
      final now = DateTime.now().toUtc();
      await (update(vehicles)..where((t) => t.id.equals(id))).write(
        VehiclesCompanion(
          deletedAt: Value(now),
          isPrimary: const Value(false),
          updatedAt: Value(now),
          // syncState: Value(SyncState.pending.key),
          syncState: Value(
            queueSync ? SyncState.pending.key : SyncState.localOnly.key,
          ),
        ),
      );
      if (queueSync) {
        await db.syncOutboxDao.enqueue(
          entityType: 'vehicle',
          entityId: id,
          operation: 'delete',
        );
      }
    });
  }
}

class _VehicleStatsAccumulator {
  _VehicleStatsAccumulator(this.vehicle);

  final Vehicle vehicle;
  int drives = 0;
  double distanceM = 0;
  double topSpeedMps = 0;
}
