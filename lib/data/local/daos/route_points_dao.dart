import 'package:drift/drift.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/local/db_mappers.dart';
import 'package:vaya/data/local/tables/route_points_table.dart';
import 'package:vaya/domain/models/drive.dart';

part 'route_points_dao.g.dart';

@DriftAccessor(tables: [RoutePoints])
class RoutePointsDao extends DatabaseAccessor<AppDatabase>
    with _$RoutePointsDaoMixin {
  RoutePointsDao(super.db);

  Future<void> insertBatch(String driveId, List<RoutePointData> points) async {
    if (points.isEmpty) return;
    await batch((b) {
      b.insertAll(
        routePoints,
        [
          for (final p in points) DbMappers.routePointToCompanion(driveId, p),
        ],
      );
    });
  }

  Future<List<RoutePointData>> getForDrive(String driveId) async {
    final rows = await (select(routePoints)
          ..where((t) => t.driveId.equals(driveId))
          ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
        .get();
    return rows.map(DbMappers.routePointToDomain).toList();
  }

  Future<void> deleteForDrive(String driveId) async {
    await (delete(routePoints)..where((t) => t.driveId.equals(driveId))).go();
  }
}
