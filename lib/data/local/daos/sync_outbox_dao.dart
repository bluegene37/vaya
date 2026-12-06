import 'package:drift/drift.dart';
import 'package:vaya/data/local/app_database.dart';
import 'package:vaya/data/local/tables/sync_outbox_table.dart';

part 'sync_outbox_dao.g.dart';

@DriftAccessor(tables: [SyncOutbox])
class SyncOutboxDao extends DatabaseAccessor<AppDatabase>
    with _$SyncOutboxDaoMixin {
  SyncOutboxDao(super.db);

  Future<void> enqueue({
    required String entityType,
    required String entityId,
    required String operation,
  }) async {
    final existing = await (select(syncOutbox)
          ..where(
            (t) =>
                t.entityType.equals(entityType) & t.entityId.equals(entityId),
          ))
        .getSingleOrNull();

    final now = DateTime.now().toUtc();
    if (existing != null) {
      await (update(syncOutbox)..where((t) => t.id.equals(existing.id))).write(
        SyncOutboxCompanion(
          operation: Value(operation),
          createdAt: Value(now),
          lastError: const Value(null),
        ),
      );
    } else {
      await into(syncOutbox).insert(
        SyncOutboxCompanion.insert(
          entityType: entityType,
          entityId: entityId,
          operation: operation,
          createdAt: now,
        ),
      );
    }
  }

  Stream<int> watchPendingCount() {
    final countExp = syncOutbox.id.count();
    final query = selectOnly(syncOutbox)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<List<SyncOutboxRow>> getPendingOrdered() async {
    final rows = await (select(syncOutbox)
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();

    const priority = {'profile': 0, 'vehicle': 1, 'drive': 2};
    rows.sort((a, b) {
      final pa = priority[a.entityType] ?? 9;
      final pb = priority[b.entityType] ?? 9;
      if (pa != pb) return pa.compareTo(pb);
      return a.createdAt.compareTo(b.createdAt);
    });
    return rows;
  }

  Future<void> markDone(int id) async {
    await (delete(syncOutbox)..where((t) => t.id.equals(id))).go();
  }

  Future<void> recordError(int id, String message) async {
    final row = await (select(syncOutbox)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return;
    await (update(syncOutbox)..where((t) => t.id.equals(id))).write(
      SyncOutboxCompanion(
        retryCount: Value(row.retryCount + 1),
        lastError: Value(message),
      ),
    );
  }
}
