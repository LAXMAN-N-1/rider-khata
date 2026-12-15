import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';

const _uuid = Uuid();

class IncomeRepository {
  final ApiClient _client;
  final AppDatabase? _db;
  final void Function(bool)? _setOffline;

  IncomeRepository(
    this._client, {
    AppDatabase? db,
    void Function(bool)? setOffline,
  })  : _db = db,
        _setOffline = setOffline;

  Future<IncomeListOut> listIncome({
    String? from,
    String? to,
    int limit = 100,
    int offset = 0,
  }) async {
    final cacheKey = 'income_${from ?? ''}_${to ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.income,
        queryParameters: {
          'from': ?from,
          'to': ?to,
          'limit': limit,
          'offset': offset,
        },
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return IncomeListOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return IncomeListOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<IncomeOut> createIncome(IncomeCreate payload) async {
    final cid = payload.clientId ?? _uuid.v4();
    final withClientId = IncomeCreate(
      entryDate: payload.entryDate,
      orderEarningsPaise: payload.orderEarningsPaise,
      incentivePaise: payload.incentivePaise,
      tipsPaise: payload.tipsPaise,
      ordersCount: payload.ordersCount,
      hoursWorked: payload.hoursWorked,
      note: payload.note,
      clientId: cid,
    );

    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.income,
        data: withClientId.toJson(),
      );
      _setOffline?.call(false);
      return IncomeOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueCreate(
          entityType: 'income',
          clientId: cid,
          payload: withClientId.toJson(),
        );
        final oe = withClientId.orderEarningsPaise ?? 0;
        final inc = withClientId.incentivePaise ?? 0;
        final tips = withClientId.tipsPaise ?? 0;
        final now = DateTime.now().toUtc().toIso8601String();
        return IncomeOut(
          id: 'offline-$cid',
          entryDate: withClientId.entryDate ?? IstDateHelper.todayIstString(),
          orderEarningsPaise: oe,
          incentivePaise: inc,
          tipsPaise: tips,
          totalPaise: oe + inc + tips,
          ordersCount: withClientId.ordersCount ?? 0,
          hoursWorked: withClientId.hoursWorked ?? '0.00',
          note: withClientId.note,
          clientId: cid,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  Future<IncomeOut> updateIncome(
    String id,
    IncomeUpdate payload, {
    String? clientId,
  }) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueUpdate(
        entityType: 'income',
        clientId: cid,
        payload: payload.toJson(),
      );
      final oe = payload.orderEarningsPaise ?? 0;
      final inc = payload.incentivePaise ?? 0;
      final tips = payload.tipsPaise ?? 0;
      final now = DateTime.now().toUtc().toIso8601String();
      return IncomeOut(
        id: id,
        entryDate: payload.entryDate ?? IstDateHelper.todayIstString(),
        orderEarningsPaise: oe,
        incentivePaise: inc,
        tipsPaise: tips,
        totalPaise: oe + inc + tips,
        ordersCount: payload.ordersCount ?? 0,
        hoursWorked: payload.hoursWorked ?? '0.00',
        note: payload.note,
        clientId: cid,
        createdAt: now,
        updatedAt: now,
      );
    }

    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.income}/$id',
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      return IncomeOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueUpdate(
          entityType: 'income',
          clientId: clientId ?? id,
          serverId: id,
          payload: payload.toJson(),
        );
        final oe = payload.orderEarningsPaise ?? 0;
        final inc = payload.incentivePaise ?? 0;
        final tips = payload.tipsPaise ?? 0;
        final now = DateTime.now().toUtc().toIso8601String();
        return IncomeOut(
          id: id,
          entryDate: payload.entryDate ?? IstDateHelper.todayIstString(),
          orderEarningsPaise: oe,
          incentivePaise: inc,
          tipsPaise: tips,
          totalPaise: oe + inc + tips,
          ordersCount: payload.ordersCount ?? 0,
          hoursWorked: payload.hoursWorked ?? '0.00',
          note: payload.note,
          clientId: clientId,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  Future<void> deleteIncome(String id, {String? clientId}) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueDelete(entityType: 'income', clientId: cid);
      return;
    }

    try {
      await _client.dio.delete<void>('${ApiPaths.income}/$id');
      _setOffline?.call(false);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueDelete(
          entityType: 'income',
          clientId: clientId ?? id,
          serverId: id,
        );
        return;
      }
      throw apiErr;
    }
  }

  Future<IncomeOut> restoreIncome(String id) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.income}/$id/restore',
      );
      return IncomeOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
