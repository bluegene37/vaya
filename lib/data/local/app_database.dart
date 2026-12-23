import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:vaya/data/local/daos/drives_dao.dart';
import 'package:vaya/data/local/daos/profile_dao.dart';
import 'package:vaya/data/local/daos/route_points_dao.dart';
import 'package:vaya/data/local/daos/sync_outbox_dao.dart';
import 'package:vaya/data/local/daos/vehicles_dao.dart';
import 'package:vaya/data/local/tables/driver_profiles_table.dart';
import 'package:vaya/data/local/tables/drives_table.dart';
import 'package:vaya/data/local/tables/route_points_table.dart';
import 'package:vaya/data/local/tables/sync_outbox_table.dart';
import 'package:vaya/data/local/tables/vehicles_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    DriverProfiles,
    Vehicles,
    Drives,
    RoutePoints,
    SyncOutbox,
  ],
  daos: [
    ProfileDao,
    VehiclesDao,
    DrivesDao,
    RoutePointsDao,
    SyncOutboxDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  // Gene - Dec, 23, 2026: bump schema to v2 for indexes and enable foreign keys
  /*
  @override
  int get schemaVersion => 1;
  */
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await customStatement(
              'CREATE INDEX IF NOT EXISTS drives_user_started_idx ON drives (user_id, started_at)',
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS drives_vehicle_idx ON drives (vehicle_id)',
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS vehicles_user_updated_idx ON vehicles (user_id, updated_at)',
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS sync_outbox_entity_idx ON sync_outbox (entity_type, entity_id)',
            );
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'vaya_db');
  }
}
