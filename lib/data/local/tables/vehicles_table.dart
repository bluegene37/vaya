import 'package:drift/drift.dart';

// Gene - Dec, 6, 2026: avoid name clash with domain Vehicle
// Gene - Dec, 23, 2026: add index for user garage queries
@DataClassName('VehicleRow')
@TableIndex(name: 'vehicles_user_updated_idx', columns: {#userId, #updatedAt})
class Vehicles extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get type => text()(); // 'car' | 'motorcycle'
  TextColumn get nickname => text()();
  TextColumn get make => text()();
  TextColumn get model => text()();
  IntColumn get year => integer().nullable()();
  TextColumn get trim => text().nullable()();
  // Gene - Dec, 6, 2026: use Electric Emerald default column color
  // TextColumn get colorHex => text().withDefault(const Constant('#FF4D1A'))();
  TextColumn get colorHex => text().withDefault(const Constant('#10D9A3'))();
  TextColumn get engineSpec => text().nullable()();
  IntColumn get horsepower => integer().nullable()();
  TextColumn get modsJson => text().withDefault(const Constant('[]'))();
  TextColumn get photoPath => text().nullable()();
  TextColumn get photoUrl => text().nullable()();
  BoolColumn get isPrimary => boolean().withDefault(const Constant(false))();
  TextColumn get syncState => text().withDefault(const Constant('local_only'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
