// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'profile_dao.dart';

// ignore_for_file: type=lint
mixin _$ProfileDaoMixin on DatabaseAccessor<AppDatabase> {
  $DriverProfilesTable get driverProfiles => attachedDatabase.driverProfiles;
  $VehiclesTable get vehicles => attachedDatabase.vehicles;
  $DrivesTable get drives => attachedDatabase.drives;
  ProfileDaoManager get managers => ProfileDaoManager(this);
}

class ProfileDaoManager {
  final _$ProfileDaoMixin _db;
  ProfileDaoManager(this._db);
  $$DriverProfilesTableTableManager get driverProfiles =>
      $$DriverProfilesTableTableManager(
        _db.attachedDatabase,
        _db.driverProfiles,
      );
  $$VehiclesTableTableManager get vehicles =>
      $$VehiclesTableTableManager(_db.attachedDatabase, _db.vehicles);
  $$DrivesTableTableManager get drives =>
      $$DrivesTableTableManager(_db.attachedDatabase, _db.drives);
}
