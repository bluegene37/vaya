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

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'vaya_db');
  }
}
