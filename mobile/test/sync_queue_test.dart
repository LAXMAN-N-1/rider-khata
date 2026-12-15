import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';

typedef _StubHandler = ResponseBody Function(RequestOptions options);

class _StubAdapter implements HttpClientAdapter {
  _StubHandler handler;
  final List<String> log = [];

  _StubAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    log.add('${options.method} ${options.path}');
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object data, int statusCode) {
  final bytes = utf8.encode(jsonEncode(data));
  return ResponseBody.fromBytes(
    bytes,
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('enqueueUpdate merges into unsynced create and enqueueDelete cancels it', () async {
    const cid = 'cid-1';
    await db.enqueueCreate(
      entityType: 'spend',
      clientId: cid,
      payload: {'amount': '100.00', 'category': 'petrol', 'client_id': cid},
    );

    await db.enqueueUpdate(
      entityType: 'spend',
      clientId: cid,
      payload: {'amount': '150.00', 'note': 'Updated offline'},
    );

    var pending = await db.getPendingItems();
    expect(pending.length, 1);
    expect(pending.first.operation, 'create');
    final merged = jsonDecode(pending.first.payloadJson) as Map<String, dynamic>;
    expect(merged['amount'], '150.00');
    expect(merged['category'], 'petrol');
    expect(merged['note'], 'Updated offline');

    // Deleting an item that was only created offline cancels the queue item altogether.
    await db.enqueueDelete(entityType: 'spend', clientId: cid);
    pending = await db.getPendingItems();
    expect(pending, isEmpty);
  });

  test('enqueueDelete supersedes pending server update for the same serverId', () async {
    await db.enqueueUpdate(
      entityType: 'income',
      clientId: 'cid-u1',
      serverId: 'srv-1',
      payload: {'order_earnings': '500.00'},
    );
    await db.enqueueDelete(
      entityType: 'income',
      clientId: 'cid-u1',
      serverId: 'srv-1',
    );

    final pending = await db.getPendingItems();
    expect(pending.length, 1);
    expect(pending.first.operation, 'delete');
    expect(pending.first.serverId, 'srv-1');
  });

  test('SyncService flushes valid items, ignores 404 delete, and marks 422 as failed', () async {
    var rejectBadCreate = true;
    final adapter = _StubAdapter((options) {
      if (options.method == 'POST' && options.path.endsWith('/spends')) {
        final map = options.data as Map<String, dynamic>;
        if (rejectBadCreate && map['client_id'] == 'cid-bad') {
          return _jsonResponse(
            {'detail': 'Amount must be greater than zero', 'code': 'validation_error'},
            422,
          );
        }
        return _jsonResponse({'id': 'srv-new'}, 201);
      }
      if (options.method == 'DELETE' && options.path.endsWith('/srv-gone')) {
        return _jsonResponse({'detail': 'Not found', 'code': 'not_found'}, 404);
      }
      return _jsonResponse({}, 200);
    });

    final client = ApiClient(
      readToken: () async => 'token',
      onUnauthorized: () async {},
    );
    client.dio.httpClientAdapter = adapter;

    var offlineState = true;
    var syncedNotifications = 0;
    final sync = SyncService(
      db: db,
      client: client,
      setOffline: (val) => offlineState = val,
      onSynced: () => syncedNotifications++,
    );

    await db.enqueueCreate(
      entityType: 'spend',
      clientId: 'cid-ok',
      payload: {'amount': '250.00', 'category': 'petrol', 'client_id': 'cid-ok'},
    );
    await db.enqueueCreate(
      entityType: 'spend',
      clientId: 'cid-bad',
      payload: {'amount': '0.00', 'category': 'petrol', 'client_id': 'cid-bad'},
    );
    await db.enqueueDelete(
      entityType: 'spend',
      clientId: 'cid-del',
      serverId: 'srv-gone',
    );

    final flushed = await sync.flushQueue();
    expect(flushed, 2); // cid-ok + cid-del (404 treated as idempotent delete)
    expect(syncedNotifications, 1);
    expect(offlineState, false);

    final allRows = await db.watchQueueItems().first;
    expect(allRows.length, 1);
    expect(allRows.first.status, 'failed');
    expect(allRows.first.errorMessage, 'Amount must be greater than zero');

    // Retry failed item after fixing stub condition
    rejectBadCreate = false;
    await db.retryFailedItem(allRows.first.id);
    final retriedCount = await sync.flushQueue();
    expect(retriedCount, 1);
    expect(await db.getPendingItems(), isEmpty);
  });

  test('offline snapshot cache and income/spend overlays reflect queued edits', () async {
    await db.saveSnapshot('dash:2026-12-15', {'net_profit_paise': 45000});
    final snap = await db.readSnapshot('dash:2026-12-15') as Map<String, dynamic>?;
    expect(snap?['net_profit_paise'], 45000);

    await db.enqueueCreate(
      entityType: 'spend',
      clientId: 'cid-off-1',
      payload: {'entry_date': '2026-12-15', 'amount': '80.00', 'category': 'food'},
    );
    await db.enqueueUpdate(
      entityType: 'income',
      clientId: 'cid-inc-1',
      serverId: 'inc-1',
      payload: {'order_earnings': '700.00'},
    );
    final queue = await db.watchQueueItems().first;

    final spends = applyOfflineSpendOverlay(const [], queue);
    expect(spends.length, 1);
    expect(spends.first.id, 'offline-cid-off-1');
    expect(spends.first.amountPaise, 8000);

    final incomes = applyOfflineIncomeOverlay(const [
      IncomeOut(
        id: 'inc-1',
        entryDate: '2026-12-15',
        orderEarningsPaise: 50000,
        incentivePaise: 10000,
        tipsPaise: 0,
        totalPaise: 60000,
        ordersCount: 8,
        hoursWorked: '5.00',
        createdAt: '',
        updatedAt: '',
      ),
    ], queue);
    expect(incomes.length, 1);
    expect(incomes.first.orderEarningsPaise, 70000);
    expect(incomes.first.totalPaise, 80000);

    await db.clearUserOfflineData();
    expect(await db.readSnapshot('dash:2026-12-15'), isNull);
  });
}
