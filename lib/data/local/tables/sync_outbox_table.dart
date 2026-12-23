import 'package:drift/drift.dart';

// Gene - Dec, 6, 2026: explicit row class name for Drift mapping
// Gene - Dec, 23, 2026: index entity lookup for outbox dedupe
@DataClassName('SyncOutboxRow')
@TableIndex(name: 'sync_outbox_entity_idx', columns: {#entityType, #entityId})
class SyncOutbox extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()(); // 'profile' | 'vehicle' | 'drive'
  TextColumn get entityId => text()();
  TextColumn get operation => text()(); // 'upsert' | 'delete'
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
}
