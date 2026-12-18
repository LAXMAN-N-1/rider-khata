import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';

final appDatabaseProvider = Provider<AppDatabase?>((ref) {
  if (kIsWeb) return null;
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final isOfflineProvider = StateProvider<bool>((ref) => false);

final syncQueueItemsProvider = StreamProvider<List<SyncQueueItem>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  if (db == null) return Stream.value(const <SyncQueueItem>[]);
  return db.watchQueueItems();
});

final syncServiceProvider = Provider<SyncService>((ref) {
  final service = SyncService(
    db: ref.read(appDatabaseProvider),
    client: ref.read(apiClientProvider),
    setOffline: (val) => ref.read(isOfflineProvider.notifier).state = val,
    onSynced: () => ref.read(syncRevisionProvider.notifier).state++,
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Incremented whenever queued items finish syncing so screens can invalidate providers.
final syncRevisionProvider = StateProvider<int>((ref) => 0);

class SyncService {
  final AppDatabase? _db;
  final ApiClient _client;
  final void Function(bool offline) _setOffline;
  final VoidCallback _onSynced;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _flushing = false;

  SyncService({
    required AppDatabase? db,
    required ApiClient client,
    required void Function(bool offline) setOffline,
    required VoidCallback onSynced,
  })  : _db = db,
        _client = client,
        _setOffline = setOffline,
        _onSynced = onSynced;

  void startListening() {
    if (_connSub != null) return;
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final hasConnection = results.any((r) => r != ConnectivityResult.none);
      _setOffline(!hasConnection);
      if (hasConnection) {
        flushQueue();
      }
    });
  }

  Future<int> flushQueue() async {
    final db = _db;
    if (db == null || _flushing) return 0;
    _flushing = true;
    var syncedCount = 0;

    try {
      final items = await db.getPendingItems();
      for (final item in items) {
        try {
          await _executeItem(item);
          await db.removeQueueItem(item.id);
          syncedCount++;
          _setOffline(false);
        } on DioException catch (e) {
          final apiErr = ApiException.fromDio(e);
          if (apiErr.code == 'network_error' ||
              (apiErr.statusCode != null && apiErr.statusCode! >= 500)) {
            _setOffline(true);
            break;
          }
          if (item.operation == 'delete' && apiErr.statusCode == 404) {
            await db.removeQueueItem(item.id);
            syncedCount++;
            continue;
          }
          await db.markFailed(item.id, apiErr.detail);
        }
      }
      if (syncedCount > 0) {
        _onSynced();
      }
    } finally {
      _flushing = false;
    }
    return syncedCount;
  }

  Future<void> _executeItem(SyncQueueItem item) async {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
    switch (item.entityType) {
      case 'income':
        await _runCrud(ApiPaths.income, item, payload);
      case 'spend':
        await _runCrud(ApiPaths.spends, item, payload);
      case 'target':
        await _runCrud(ApiPaths.targets, item, payload);
      case 'contribution':
        final targetId = item.parentId!;
        await _runCrud('${ApiPaths.targets}/$targetId/contributions', item, payload);
      case 'fuel_log':
        await _runCrud(ApiPaths.fuelLogs, item, payload);
      case 'odometer_reading':
        await _runCrud(ApiPaths.odometerReadings, item, payload);
      case 'order':
        await _runCrud(ApiPaths.orders, item, payload);
      case 'day_entry':
        await _client.dio.put<Map<String, dynamic>>(
          '${ApiPaths.days}/${item.parentId}/entry',
          data: payload,
        );
    }
  }

  Future<void> _runCrud(
    String basePath,
    SyncQueueItem item,
    Map<String, dynamic> payload,
  ) async {
    switch (item.operation) {
      case 'create':
        await _client.dio.post<Map<String, dynamic>>(basePath, data: payload);
      case 'update':
        await _client.dio.put<Map<String, dynamic>>(
          '$basePath/${item.serverId}',
          data: payload,
        );
      case 'delete':
        await _client.dio.delete<void>('$basePath/${item.serverId}');
    }
  }

  void dispose() {
    _connSub?.cancel();
  }
}

/// Overlay pending offline creates/updates/deletes onto fetched income items.
List<IncomeOut> applyOfflineIncomeOverlay(
  List<IncomeOut> serverItems,
  List<SyncQueueItem> queue,
) {
  final incomeQueue = queue.where((q) => q.entityType == 'income').toList();
  if (incomeQueue.isEmpty) return serverItems;

  final deletedIds = incomeQueue
      .where((q) => q.operation == 'delete' && q.serverId != null)
      .map((q) => q.serverId!)
      .toSet();

  final result = serverItems.where((e) => !deletedIds.contains(e.id)).toList();

  for (final item in incomeQueue) {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
    if (item.operation == 'create') {
      final exists = result.any((e) => e.clientId == item.clientId);
      if (!exists) {
        final oe = MoneyFormatter.parsePaise(payload['order_earnings']);
        final inc = MoneyFormatter.parsePaise(payload['incentive']);
        final tips = MoneyFormatter.parsePaise(payload['tips']);
        result.insert(
          0,
          IncomeOut(
            id: 'offline-${item.clientId}',
            entryDate: (payload['entry_date'] ?? IstDateHelper.todayIstString()).toString(),
            orderEarningsPaise: oe,
            incentivePaise: inc,
            tipsPaise: tips,
            totalPaise: oe + inc + tips,
            ordersCount: (payload['orders_count'] as num?)?.toInt() ?? 0,
            hoursWorked: (payload['hours_worked'] ?? '0.00').toString(),
            note: payload['note']?.toString(),
            clientId: item.clientId,
            createdAt: item.createdAt.toIso8601String(),
            updatedAt: item.updatedAt.toIso8601String(),
          ),
        );
      }
    } else if (item.operation == 'update' && item.serverId != null) {
      final idx = result.indexWhere((e) => e.id == item.serverId);
      if (idx != -1) {
        final old = result[idx];
        final oe = payload.containsKey('order_earnings')
            ? MoneyFormatter.parsePaise(payload['order_earnings'])
            : old.orderEarningsPaise;
        final inc = payload.containsKey('incentive')
            ? MoneyFormatter.parsePaise(payload['incentive'])
            : old.incentivePaise;
        final tips = payload.containsKey('tips')
            ? MoneyFormatter.parsePaise(payload['tips'])
            : old.tipsPaise;
        result[idx] = IncomeOut(
          id: old.id,
          entryDate: (payload['entry_date'] ?? old.entryDate).toString(),
          orderEarningsPaise: oe,
          incentivePaise: inc,
          tipsPaise: tips,
          totalPaise: oe + inc + tips,
          ordersCount: (payload['orders_count'] as num?)?.toInt() ?? old.ordersCount,
          hoursWorked: (payload['hours_worked'] ?? old.hoursWorked).toString(),
          note: payload.containsKey('note') ? payload['note']?.toString() : old.note,
          clientId: old.clientId,
          createdAt: old.createdAt,
          updatedAt: item.updatedAt.toIso8601String(),
        );
      }
    }
  }
  return result;
}

/// Overlay pending offline creates/updates/deletes onto fetched spend items.
List<SpendOut> applyOfflineSpendOverlay(
  List<SpendOut> serverItems,
  List<SyncQueueItem> queue,
) {
  final spendQueue = queue.where((q) => q.entityType == 'spend').toList();
  if (spendQueue.isEmpty) return serverItems;

  final deletedIds = spendQueue
      .where((q) => q.operation == 'delete' && q.serverId != null)
      .map((q) => q.serverId!)
      .toSet();

  final result = serverItems.where((e) => !deletedIds.contains(e.id)).toList();

  for (final item in spendQueue) {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
    if (item.operation == 'create') {
      final exists = result.any((e) => e.clientId == item.clientId);
      if (!exists) {
        result.insert(
          0,
          SpendOut(
            id: 'offline-${item.clientId}',
            entryDate: (payload['entry_date'] ?? IstDateHelper.todayIstString()).toString(),
            amountPaise: MoneyFormatter.parsePaise(payload['amount']),
            category: (payload['category'] ?? 'other').toString(),
            note: payload['note']?.toString(),
            clientId: item.clientId,
            createdAt: item.createdAt.toIso8601String(),
            updatedAt: item.updatedAt.toIso8601String(),
          ),
        );
      }
    } else if (item.operation == 'update' && item.serverId != null) {
      final idx = result.indexWhere((e) => e.id == item.serverId);
      if (idx != -1) {
        final old = result[idx];
        result[idx] = SpendOut(
          id: old.id,
          entryDate: (payload['entry_date'] ?? old.entryDate).toString(),
          amountPaise: payload.containsKey('amount')
              ? MoneyFormatter.parsePaise(payload['amount'])
              : old.amountPaise,
          category: (payload['category'] ?? old.category).toString(),
          note: payload.containsKey('note') ? payload['note']?.toString() : old.note,
          clientId: old.clientId,
          createdAt: old.createdAt,
          updatedAt: item.updatedAt.toIso8601String(),
        );
      }
    }
  }
  return result;
}

/// Overlay pending offline creates/updates/deletes onto fetched fuel logs.
List<FuelLogOut> applyOfflineFuelOverlay(
  List<FuelLogOut> serverItems,
  List<SyncQueueItem> queue,
) {
  final fuelQueue = queue.where((q) => q.entityType == 'fuel_log').toList();
  if (fuelQueue.isEmpty) return serverItems;

  final deletedIds = fuelQueue
      .where((q) => q.operation == 'delete' && q.serverId != null)
      .map((q) => q.serverId!)
      .toSet();

  final result = serverItems.where((e) => !deletedIds.contains(e.id)).toList();

  for (final item in fuelQueue) {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
    if (item.operation == 'create') {
      final exists = result.any((e) => e.clientId == item.clientId);
      if (!exists) {
        result.insert(
          0,
          FuelLogOut(
            id: 'offline-${item.clientId}',
            vehicleId: (payload['vehicle_id'] ?? '').toString(),
            logDate: (payload['log_date'] ?? IstDateHelper.todayIstString()).toString(),
            odometerKm: (payload['odometer_km'] ?? '0.0').toString(),
            litres: (payload['litres'] ?? '0.00').toString(),
            pricePerLitrePaise: MoneyFormatter.parsePaise(payload['price_per_litre']),
            amountPaise: MoneyFormatter.parsePaise(payload['amount']),
            isFullTank: payload['is_full_tank'] as bool? ?? true,
            odometerReset: payload['odometer_reset'] as bool? ?? false,
            mileageConfirmed: false,
            note: payload['note']?.toString(),
            pump: payload['pump']?.toString(),
            clientId: item.clientId,
            createdAt: item.createdAt.toIso8601String(),
            updatedAt: item.updatedAt.toIso8601String(),
            warnings: const ['Pending sync'],
          ),
        );
      }
    } else if (item.operation == 'update' && item.serverId != null) {
      final idx = result.indexWhere((e) => e.id == item.serverId);
      if (idx != -1) {
        final old = result[idx];
        result[idx] = FuelLogOut(
          id: old.id,
          vehicleId: old.vehicleId,
          logDate: (payload['log_date'] ?? old.logDate).toString(),
          odometerKm: (payload['odometer_km'] ?? old.odometerKm).toString(),
          litres: (payload['litres'] ?? old.litres).toString(),
          pricePerLitrePaise: payload.containsKey('price_per_litre')
              ? MoneyFormatter.parsePaise(payload['price_per_litre'])
              : old.pricePerLitrePaise,
          amountPaise: payload.containsKey('amount')
              ? MoneyFormatter.parsePaise(payload['amount'])
              : old.amountPaise,
          isFullTank: payload['is_full_tank'] as bool? ?? old.isFullTank,
          odometerReset: payload['odometer_reset'] as bool? ?? old.odometerReset,
          mileageConfirmed: payload['mileage_confirmed'] as bool? ?? old.mileageConfirmed,
          spendEntryId: old.spendEntryId,
          note: payload.containsKey('note') ? payload['note']?.toString() : old.note,
          pump: payload.containsKey('pump') ? payload['pump']?.toString() : old.pump,
          clientId: old.clientId,
          createdAt: old.createdAt,
          updatedAt: item.updatedAt.toIso8601String(),
          mileageKmPerL: old.mileageKmPerL,
          costPerKmPaise: old.costPerKmPaise,
          distanceSinceLastFillKm: old.distanceSinceLastFillKm,
          segmentDistanceKm: old.segmentDistanceKm,
          segmentLitres: old.segmentLitres,
          isSuspicious: old.isSuspicious,
          warnings: old.warnings,
        );
      }
    }
  }
  return result;
}

/// Overlay pending offline creates/updates/deletes onto fetched order entries.
List<OrderOut> applyOfflineOrderOverlay(
  List<OrderOut> serverItems,
  List<SyncQueueItem> queue, {
  String? filterDate,
}) {
  final orderQueue = queue.where((q) => q.entityType == 'order').toList();
  if (orderQueue.isEmpty) return serverItems;

  final deletedIds = orderQueue
      .where((q) => q.operation == 'delete' && q.serverId != null)
      .map((q) => q.serverId!)
      .toSet();

  final result = serverItems.where((e) => !deletedIds.contains(e.id)).toList();

  for (final item in orderQueue) {
    final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
    if (item.operation == 'create') {
      final orderDate = (payload['order_date'] ?? IstDateHelper.todayIstString()).toString();
      if (filterDate != null && orderDate != filterDate) continue;
      final exists = result.any((e) => e.clientId == item.clientId);
      if (!exists) {
        final payout = MoneyFormatter.parsePaise(payload['payout']);
        final tip = MoneyFormatter.parsePaise(payload['tip']);
        final pKm = double.tryParse((payload['pickup_km'] ?? '0').toString()) ?? 0;
        final dKm = double.tryParse((payload['drop_km'] ?? '0').toString()) ?? 0;
        final totalKm = pKm + dKm;
        result.insert(
          0,
          OrderOut(
            id: 'offline-${item.clientId}',
            orderDate: orderDate,
            orderedAt: (payload['ordered_at'] ?? item.createdAt.toIso8601String()).toString(),
            payoutPaise: payout,
            tipPaise: tip,
            totalPaise: payout + tip,
            pickupKm: pKm.toStringAsFixed(1),
            dropKm: dKm.toStringAsFixed(1),
            orderKm: totalKm.toStringAsFixed(1),
            orderCount: (payload['order_count'] as num?)?.toInt() ?? 1,
            kind: (payload['kind'] ?? 'delivered').toString(),
            restaurant: payload['restaurant']?.toString(),
            note: payload['note']?.toString(),
            clientId: item.clientId,
            payPerKmPaise: totalKm > 0 ? (payout / totalKm).round() : null,
            createdAt: item.createdAt.toIso8601String(),
            updatedAt: item.updatedAt.toIso8601String(),
          ),
        );
      }
    } else if (item.operation == 'update' && item.serverId != null) {
      final idx = result.indexWhere((e) => e.id == item.serverId);
      if (idx != -1) {
        final old = result[idx];
        final payout = payload.containsKey('payout')
            ? MoneyFormatter.parsePaise(payload['payout'])
            : old.payoutPaise;
        final tip = payload.containsKey('tip')
            ? MoneyFormatter.parsePaise(payload['tip'])
            : old.tipPaise;
        final pKmStr = (payload['pickup_km'] ?? old.pickupKm).toString();
        final dKmStr = (payload['drop_km'] ?? old.dropKm).toString();
        final totalKm = (double.tryParse(pKmStr) ?? 0) + (double.tryParse(dKmStr) ?? 0);
        result[idx] = OrderOut(
          id: old.id,
          orderDate: (payload['order_date'] ?? old.orderDate).toString(),
          orderedAt: (payload['ordered_at'] ?? old.orderedAt).toString(),
          payoutPaise: payout,
          tipPaise: tip,
          totalPaise: payout + tip,
          pickupKm: pKmStr,
          dropKm: dKmStr,
          orderKm: totalKm.toStringAsFixed(1),
          orderCount: (payload['order_count'] as num?)?.toInt() ?? old.orderCount,
          kind: (payload['kind'] ?? old.kind).toString(),
          restaurant: payload.containsKey('restaurant') ? payload['restaurant']?.toString() : old.restaurant,
          note: payload.containsKey('note') ? payload['note']?.toString() : old.note,
          clientId: old.clientId,
          payPerKmPaise: totalKm > 0 ? (payout / totalKm).round() : old.payPerKmPaise,
          isLowPay: old.isLowPay,
          createdAt: old.createdAt,
          updatedAt: item.updatedAt.toIso8601String(),
        );
      }
    }
  }
  return result;
}
