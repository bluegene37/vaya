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
    // Gene - Dec, 25, 2026: reset retryCount when an item is edited and re-queued
    /*
    if (existing != null) {
      await (update(syncOutbox)..where((t) => t.id.equals(existing.id))).write(
        SyncOutboxCompanion(
          operation: Value(operation),
          createdAt: Value(now),
          lastError: const Value(null),
        ),
      );
    } else {
    */
    if (existing != null) {
      await (update(syncOutbox)..where((t) => t.id.equals(existing.id))).write(
        SyncOutboxCompanion(
          operation: Value(operation),
          createdAt: Value(now),
          retryCount: const Value(0),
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

  // Gene - Dec, 25, 2026: scope pending counts to the active user and track fresh (retry_count = 0) items for auto-sync
  Stream<int> watchPendingCountForUser(String userId) {
    return customSelect(
      '''
      SELECT COUNT(*) AS cnt FROM sync_outbox o
      WHERE (o.entity_type = 'profile' AND o.entity_id = ?)
         OR (o.entity_type = 'vehicle' AND EXISTS (
              SELECT 1 FROM vehicles v WHERE v.id = o.entity_id AND v.user_id = ?
            ))
         OR (o.entity_type = 'drive' AND EXISTS (
              SELECT 1 FROM drives d WHERE d.id = o.entity_id AND d.user_id = ?
            ))
      ''',
      variables: [
        Variable.withString(userId),
        Variable.withString(userId),
        Variable.withString(userId),
      ],
      readsFrom: {syncOutbox, db.driverProfiles, db.vehicles, db.drives},
    ).watchSingle().map((row) => row.read<int>('cnt'));
  }

  Stream<int> watchFreshPendingCountForUser(String userId) {
    return customSelect(
      '''
      SELECT COUNT(*) AS cnt FROM sync_outbox o
      WHERE o.retry_count = 0
        AND (
          (o.entity_type = 'profile' AND o.entity_id = ?)
          OR (o.entity_type = 'vehicle' AND EXISTS (
                SELECT 1 FROM vehicles v WHERE v.id = o.entity_id AND v.user_id = ?
              ))
          OR (o.entity_type = 'drive' AND EXISTS (
                SELECT 1 FROM drives d WHERE d.id = o.entity_id AND d.user_id = ?
              ))
        )
      ''',
      variables: [
        Variable.withString(userId),
        Variable.withString(userId),
        Variable.withString(userId),
      ],
      readsFrom: {syncOutbox, db.driverProfiles, db.vehicles, db.drives},
    ).watchSingle().map((row) => row.read<int>('cnt'));
  }

  Future<void> deleteForEntities(
    String entityType,
    List<String> entityIds,
  ) async {
    if (entityIds.isEmpty) return;
    await (delete(syncOutbox)
          ..where(
            (t) => t.entityType.equals(entityType) & t.entityId.isIn(entityIds),
          ))
        .go();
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
