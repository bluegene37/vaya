import 'package:drift/drift.dart';

// Gene - Dec, 6, 2026: explicit row class name for Drift mapping
// Gene - Dec, 23, 2026: add indexes for user feed and vehicle rollup queries
@DataClassName('DriveRow')
@TableIndex(name: 'drives_user_started_idx', columns: {#userId, #startedAt})
@TableIndex(name: 'drives_vehicle_idx', columns: {#vehicleId})
class Drives extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get vehicleId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get mode => text().withDefault(const Constant('road_cruise'))();
  TextColumn get visibility => text().withDefault(const Constant('private'))();
  BoolColumn get isRecording => boolean().withDefault(const Constant(false))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  RealColumn get distanceM => real().withDefault(const Constant(0))();
  IntColumn get durationSec => integer().withDefault(const Constant(0))();
  IntColumn get movingDurationSec => integer().withDefault(const Constant(0))();
  RealColumn get maxSpeedMps => real().withDefault(const Constant(0))();
  RealColumn get avgSpeedMps => real().withDefault(const Constant(0))();
  RealColumn get elevationGainM => real().withDefault(const Constant(0))();
  RealColumn get maxAltitudeM => real().withDefault(const Constant(0))();
  RealColumn get startLat => real().nullable()();
  RealColumn get startLng => real().nullable()();
  RealColumn get endLat => real().nullable()();
  RealColumn get endLng => real().nullable()();
  TextColumn get encodedPolyline => text().nullable()();
  TextColumn get telemetrySamplesJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get photoPathsJson => text().withDefault(const Constant('[]'))();
  TextColumn get photoUrlsJson => text().withDefault(const Constant('[]'))();
  TextColumn get syncState => text().withDefault(const Constant('local_only'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
