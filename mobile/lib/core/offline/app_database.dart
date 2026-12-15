import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class CachedSnapshots extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get jsonPayload => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {cacheKey};
}

class SyncQueueItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()(); // income | spend | target | contribution
  TextColumn get operation => text()(); // create | update | delete
  TextColumn get clientId => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get parentId => text().nullable()();
  TextColumn get payloadJson => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))(); // pending | failed
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DriftDatabase(tables: [CachedSnapshots, SyncQueueItems])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'rider_khata_offline.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }

  Future<void> saveSnapshot(String key, Object jsonObj) async {
    final encoded = jsonEncode(jsonObj);
    await into(cachedSnapshots).insertOnConflictUpdate(
      CachedSnapshotsCompanion.insert(
        cacheKey: key,
        jsonPayload: encoded,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  Future<dynamic> readSnapshot(String key) async {
    final row = await (select(cachedSnapshots)
          ..where((t) => t.cacheKey.equals(key)))
        .getSingleOrNull();
    if (row == null) return null;
    return jsonDecode(row.jsonPayload);
  }

  Future<void> clearUserOfflineData() async {
    await delete(cachedSnapshots).go();
    await delete(syncQueueItems).go();
  }

  Stream<List<SyncQueueItem>> watchQueueItems() {
    return (select(syncQueueItems)..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();
  }

  Future<List<SyncQueueItem>> getPendingItems() {
    return (select(syncQueueItems)
          ..where((t) => t.status.equals('pending'))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  Future<void> enqueueCreate({
    required String entityType,
    required String clientId,
    required Map<String, dynamic> payload,
    String? parentId,
  }) async {
    final now = DateTime.now().toUtc();
    await into(syncQueueItems).insert(
      SyncQueueItemsCompanion.insert(
        entityType: entityType,
        operation: 'create',
        clientId: clientId,
        parentId: Value(parentId),
        payloadJson: jsonEncode(payload),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  /// Merge an offline update into an unsynced create (by clientId) or existing update (by serverId).
  Future<void> enqueueUpdate({
    required String entityType,
    required String clientId,
    String? serverId,
    required Map<String, dynamic> payload,
    String? parentId,
  }) async {
    final now = DateTime.now().toUtc();

    final pendingCreate = await (select(syncQueueItems)
          ..where(
            (t) =>
                t.entityType.equals(entityType) &
                t.operation.equals('create') &
                t.clientId.equals(clientId),
          ))
        .getSingleOrNull();

    if (pendingCreate != null) {
      final merged = Map<String, dynamic>.from(
        jsonDecode(pendingCreate.payloadJson) as Map<String, dynamic>,
      )..addAll(payload);
      await (update(syncQueueItems)..where((t) => t.id.equals(pendingCreate.id))).write(
        SyncQueueItemsCompanion(
          payloadJson: Value(jsonEncode(merged)),
          status: const Value('pending'),
          errorMessage: const Value(null),
          updatedAt: Value(now),
        ),
      );
      return;
    }

    if (serverId != null) {
      final pendingUpdate = await (select(syncQueueItems)
            ..where(
              (t) =>
                  t.entityType.equals(entityType) &
                  t.operation.equals('update') &
                  t.serverId.equals(serverId),
            ))
          .getSingleOrNull();
      if (pendingUpdate != null) {
        final merged = Map<String, dynamic>.from(
          jsonDecode(pendingUpdate.payloadJson) as Map<String, dynamic>,
        )..addAll(payload);
        await (update(syncQueueItems)..where((t) => t.id.equals(pendingUpdate.id))).write(
          SyncQueueItemsCompanion(
            payloadJson: Value(jsonEncode(merged)),
            status: const Value('pending'),
            errorMessage: const Value(null),
            updatedAt: Value(now),
          ),
        );
        return;
      }
    }

    await into(syncQueueItems).insert(
      SyncQueueItemsCompanion.insert(
        entityType: entityType,
        operation: 'update',
        clientId: clientId,
        serverId: Value(serverId),
        parentId: Value(parentId),
        payloadJson: jsonEncode(payload),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  /// Cancel create+delete locally if unsynced; otherwise collapse pending updates into a delete.
  Future<void> enqueueDelete({
    required String entityType,
    required String clientId,
    String? serverId,
    String? parentId,
  }) async {
    final pendingCreate = await (select(syncQueueItems)
          ..where(
            (t) =>
                t.entityType.equals(entityType) &
                t.operation.equals('create') &
                t.clientId.equals(clientId),
          ))
        .getSingleOrNull();

    if (pendingCreate != null) {
      await (delete(syncQueueItems)..where((t) => t.id.equals(pendingCreate.id))).go();
      return;
    }

    if (serverId != null) {
      await (delete(syncQueueItems)
            ..where(
              (t) =>
                  t.entityType.equals(entityType) &
                  t.operation.equals('update') &
                  t.serverId.equals(serverId),
            ))
          .go();

      final alreadyQueuedDelete = await (select(syncQueueItems)
            ..where(
              (t) =>
                  t.entityType.equals(entityType) &
                  t.operation.equals('delete') &
                  t.serverId.equals(serverId),
            ))
          .getSingleOrNull();
      if (alreadyQueuedDelete != null) return;
    }

    final now = DateTime.now().toUtc();
    await into(syncQueueItems).insert(
      SyncQueueItemsCompanion.insert(
        entityType: entityType,
        operation: 'delete',
        clientId: clientId,
        serverId: Value(serverId),
        parentId: Value(parentId),
        payloadJson: '{}',
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> markFailed(int id, String message) async {
    await (update(syncQueueItems)..where((t) => t.id.equals(id))).write(
      SyncQueueItemsCompanion(
        status: const Value('failed'),
        errorMessage: Value(message),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> retryFailedItem(int id) async {
    await (update(syncQueueItems)..where((t) => t.id.equals(id))).write(
      SyncQueueItemsCompanion(
        status: const Value('pending'),
        errorMessage: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> removeQueueItem(int id) async {
    await (delete(syncQueueItems)..where((t) => t.id.equals(id))).go();
  }
}
