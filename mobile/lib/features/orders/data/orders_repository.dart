import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';

const _uuid = Uuid();

class OrdersRepository {
  final ApiClient _client;
  final AppDatabase? _db;
  final void Function(bool)? _setOffline;

  OrdersRepository(
    this._client, {
    AppDatabase? db,
    void Function(bool)? setOffline,
  })  : _db = db,
        _setOffline = setOffline;

  Future<HomeMoneyOut> getHomeMoney({
    required String period,
    required String metric,
    String? date,
  }) async {
    final cacheKey = 'home_money_${period}_${metric}_${date ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.home,
        queryParameters: {
          'period': period,
          'metric': metric,
          'date': ?date,
        },
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return HomeMoneyOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return HomeMoneyOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<DayMetricsOut> getDayMetrics(String date) async {
    final cacheKey = 'day_metrics_$date';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>('${ApiPaths.days}/$date');
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return DayMetricsOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return DayMetricsOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<DayMetricsListOut> listDays({String? from, String? to}) async {
    final cacheKey = 'days_${from ?? ''}_${to ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.days,
        queryParameters: {'from': ?from, 'to': ?to},
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return DayMetricsListOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return DayMetricsListOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<OrderListOut> listOrders({
    String? from,
    String? to,
    String? date,
    int limit = 100,
    int offset = 0,
  }) async {
    final cacheKey = 'orders_${from ?? ''}_${to ?? ''}_${date ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.orders,
        queryParameters: {
          'from': ?from,
          'to': ?to,
          'date': ?date,
          'limit': limit,
          'offset': offset,
        },
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return OrderListOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return OrderListOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<OrderOut> createOrder(OrderCreate payload) async {
    final cid = payload.clientId ?? _uuid.v4();
    final withCid = OrderCreate(
      orderDate: payload.orderDate,
      orderedAt: payload.orderedAt,
      payoutPaise: payload.payoutPaise,
      tipPaise: payload.tipPaise,
      pickupKm: payload.pickupKm,
      dropKm: payload.dropKm,
      orderCount: payload.orderCount,
      kind: payload.kind,
      restaurant: payload.restaurant,
      note: payload.note,
      clientId: cid,
    );

    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.orders,
        data: withCid.toJson(),
      );
      _setOffline?.call(false);
      return OrderOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueCreate(
          entityType: 'order',
          clientId: cid,
          payload: withCid.toJson(),
        );
        final now = DateTime.now().toUtc().toIso8601String();
        final pKm = double.tryParse(withCid.pickupKm ?? '0') ?? 0;
        final dKm = double.tryParse(withCid.dropKm ?? '0') ?? 0;
        final okm = pKm + dKm;
        return OrderOut(
          id: 'offline-$cid',
          orderDate: withCid.orderDate ?? IstDateHelper.todayIstString(),
          orderedAt: withCid.orderedAt ?? now,
          payoutPaise: withCid.payoutPaise,
          tipPaise: withCid.tipPaise ?? 0,
          totalPaise: withCid.payoutPaise + (withCid.tipPaise ?? 0),
          pickupKm: pKm.toStringAsFixed(1),
          dropKm: dKm.toStringAsFixed(1),
          orderKm: okm.toStringAsFixed(1),
          orderCount: withCid.orderCount ?? 1,
          kind: withCid.kind ?? 'delivered',
          restaurant: withCid.restaurant,
          note: withCid.note,
          clientId: cid,
          payPerKmPaise: okm > 0 ? (withCid.payoutPaise / okm).round() : null,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  Future<OrderOut> updateOrder(
    String id,
    OrderUpdate payload, {
    String? clientId,
  }) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueUpdate(
        entityType: 'order',
        clientId: cid,
        payload: payload.toJson(),
      );
      final now = DateTime.now().toUtc().toIso8601String();
      return OrderOut(
        id: id,
        orderDate: payload.orderDate ?? IstDateHelper.todayIstString(),
        orderedAt: payload.orderedAt ?? now,
        payoutPaise: payload.payoutPaise ?? 0,
        tipPaise: payload.tipPaise ?? 0,
        totalPaise: (payload.payoutPaise ?? 0) + (payload.tipPaise ?? 0),
        pickupKm: payload.pickupKm ?? '0.0',
        dropKm: payload.dropKm ?? '0.0',
        orderKm: '0.0',
        orderCount: payload.orderCount ?? 1,
        kind: payload.kind ?? 'delivered',
        restaurant: payload.restaurant,
        note: payload.note,
        clientId: cid,
        createdAt: now,
        updatedAt: now,
      );
    }

    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.orders}/$id',
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      return OrderOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueUpdate(
          entityType: 'order',
          clientId: clientId ?? id,
          serverId: id,
          payload: payload.toJson(),
        );
        final now = DateTime.now().toUtc().toIso8601String();
        return OrderOut(
          id: id,
          orderDate: payload.orderDate ?? IstDateHelper.todayIstString(),
          orderedAt: payload.orderedAt ?? now,
          payoutPaise: payload.payoutPaise ?? 0,
          tipPaise: payload.tipPaise ?? 0,
          totalPaise: (payload.payoutPaise ?? 0) + (payload.tipPaise ?? 0),
          pickupKm: payload.pickupKm ?? '0.0',
          dropKm: payload.dropKm ?? '0.0',
          orderKm: '0.0',
          orderCount: payload.orderCount ?? 1,
          kind: payload.kind ?? 'delivered',
          restaurant: payload.restaurant,
          note: payload.note,
          clientId: clientId ?? id,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  Future<void> deleteOrder(String id, {String? clientId}) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueDelete(entityType: 'order', clientId: cid);
      return;
    }
    try {
      await _client.dio.delete<void>('${ApiPaths.orders}/$id');
      _setOffline?.call(false);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueDelete(
          entityType: 'order',
          clientId: clientId ?? id,
          serverId: id,
        );
        return;
      }
      throw apiErr;
    }
  }

  Future<OrderOut> restoreOrder(String id) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>('${ApiPaths.orders}/$id/restore');
      _setOffline?.call(false);
      return OrderOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DayMetricsOut> startDuty(DutyStartRequest payload) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.dutyStart,
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      return DayMetricsOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DayMetricsOut> endDuty(DutyEndRequest payload) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.dutyEnd,
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      return DayMetricsOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DayMetricsOut> resolveMissing(String date, {String? clientId}) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.days}/$date/resolve-missing',
        data: {'client_id': ?clientId},
      );
      _setOffline?.call(false);
      return DayMetricsOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DayMetricsOut> upsertDayEntry(
    String date,
    DayEntryUpsertRequest payload,
  ) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.days}/$date/entry',
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      return DayMetricsOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueCreate(
          entityType: 'day_entry',
          clientId: payload.clientId ?? 'day-$date',
          parentId: date,
          payload: payload.toJson(),
        );
        final oe = payload.orderEarningsPaise ?? 0;
        final inc = payload.incentivePaise ?? 0;
        final tips = payload.tipsPaise ?? 0;
        return DayMetricsOut(
          date: date,
          earningsPaise: oe + inc + tips,
          earningsSource: 'day_entry',
          spendPaise: 0,
          netProfitPaise: oe + inc + tips,
          ordersCount: payload.ordersCount ?? 0,
          hoursWorked: payload.hoursWorked ?? '0.00',
          orderKm: '0.0',
          dutyState: 'closed',
          odometerStartKm: payload.odometerStartKm,
          odometerEndKm: payload.odometerEndKm,
          fuel: const DayFuelMetrics(),
          tally: DayTallySummary(
            status: 'day_entry_only',
            badgeLabel: 'Day entry',
            dayEntryOrderEarningsPaise: oe,
            dayEntryIncentivePaise: inc,
            dayEntryTipsPaise: tips,
            dayEntryOrdersCount: payload.ordersCount ?? 0,
          ),
        );
      }
      throw apiErr;
    }
  }

  Future<void> acknowledgeDuplicateBanner(String date) async {
    try {
      await _client.dio.post<void>('${ApiPaths.days}/$date/duplicates/acknowledge');
      _setOffline?.call(false);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<DayMetricsOut> useArchivedDuplicate(String date, String backupId) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.days}/$date/duplicates/$backupId/use',
      );
      _setOffline?.call(false);
      return DayMetricsOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
