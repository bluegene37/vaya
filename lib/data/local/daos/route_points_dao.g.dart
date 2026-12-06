// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'route_points_dao.dart';

// ignore_for_file: type=lint
mixin _$RoutePointsDaoMixin on DatabaseAccessor<AppDatabase> {
  $RoutePointsTable get routePoints => attachedDatabase.routePoints;
  RoutePointsDaoManager get managers => RoutePointsDaoManager(this);
}

class RoutePointsDaoManager {
  final _$RoutePointsDaoMixin _db;
  RoutePointsDaoManager(this._db);
  $$RoutePointsTableTableManager get routePoints =>
      $$RoutePointsTableTableManager(_db.attachedDatabase, _db.routePoints);
}
