// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'drives_dao.dart';

// ignore_for_file: type=lint
mixin _$DrivesDaoMixin on DatabaseAccessor<AppDatabase> {
  $DrivesTable get drives => attachedDatabase.drives;
  DrivesDaoManager get managers => DrivesDaoManager(this);
}

class DrivesDaoManager {
  final _$DrivesDaoMixin _db;
  DrivesDaoManager(this._db);
  $$DrivesTableTableManager get drives =>
      $$DrivesTableTableManager(_db.attachedDatabase, _db.drives);
}
