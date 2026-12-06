import 'package:drift/drift.dart';

// Gene - Dec, 6, 2026: avoid name clash with domain DriverProfile
@DataClassName('DriverProfileRow')
class DriverProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get username => text()();
  TextColumn get displayName => text()();
  TextColumn get avatarUrl => text().nullable()();
  TextColumn get bio => text().nullable()();
  TextColumn get preferredUnit => text().withDefault(const Constant('metric'))();
  BoolColumn get isGuest => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
