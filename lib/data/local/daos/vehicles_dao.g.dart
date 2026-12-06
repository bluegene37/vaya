// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vehicles_dao.dart';

// ignore_for_file: type=lint
mixin _$VehiclesDaoMixin on DatabaseAccessor<AppDatabase> {
  $VehiclesTable get vehicles => attachedDatabase.vehicles;
  $DrivesTable get drives => attachedDatabase.drives;
  VehiclesDaoManager get managers => VehiclesDaoManager(this);
}

class VehiclesDaoManager {
  final _$VehiclesDaoMixin _db;
  VehiclesDaoManager(this._db);
  $$VehiclesTableTableManager get vehicles =>
      $$VehiclesTableTableManager(_db.attachedDatabase, _db.vehicles);
  $$DrivesTableTableManager get drives =>
      $$DrivesTableTableManager(_db.attachedDatabase, _db.drives);
}
