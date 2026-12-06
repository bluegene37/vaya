import 'package:drift/drift.dart';

// Gene - Dec, 6, 2026: explicit row class name for Drift mapping
@DataClassName('RoutePointRow')
@TableIndex(name: 'route_points_drive_seq_idx', columns: {#driveId, #seq})
class RoutePoints extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get driveId => text()();
  IntColumn get seq => integer()();
  RealColumn get lat => real()();
  RealColumn get lng => real()();
  RealColumn get speedMps => real()();
  RealColumn get altitudeM => real()();
  RealColumn get headingDeg => real()();
  RealColumn get accuracyM => real()();
  IntColumn get recordedAtMs => integer()();
}
