import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';

const _uuid = Uuid();

class SpendsRepository {
  final ApiClient _client;
  final AppDatabase? _db;
  final void Function(bool)? _setOffline;

  SpendsRepository(
    this._client, {
    AppDatabase? db,
    void Function(bool)? setOffline,
  })  : _db = db,
        _setOffline = setOffline;

  Future<SpendListOut> listSpends({
    String? from,
    String? to,
    String? category,
    int limit = 100,
    int offset = 0,
  }) async {
    final cacheKey = 'spends_${from ?? ''}_${to ?? ''}_${category ?? ''}';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.spends,
        queryParameters: {
          'from': ?from,
          'to': ?to,
          'category': ?category,
          'limit': limit,
          'offset': offset,
        },
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return SpendListOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return SpendListOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<SpendOut> createSpend(SpendCreate payload) async {
    final cid = payload.clientId ?? _uuid.v4();
    final withClientId = SpendCreate(
      entryDate: payload.entryDate,
      amountPaise: payload.amountPaise,
      category: payload.category,
      note: payload.note,
      clientId: cid,
    );

    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.spends,
        data: withClientId.toJson(),
      );
      _setOffline?.call(false);
      return SpendOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueCreate(
          entityType: 'spend',
          clientId: cid,
          payload: withClientId.toJson(),
        );
        final now = DateTime.now().toUtc().toIso8601String();
        return SpendOut(
          id: 'offline-$cid',
          entryDate: withClientId.entryDate ?? IstDateHelper.todayIstString(),
          amountPaise: withClientId.amountPaise,
          category: withClientId.category,
          note: withClientId.note,
          clientId: cid,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  Future<SpendOut> updateSpend(
    String id,
    SpendUpdate payload, {
    String? clientId,
  }) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueUpdate(
        entityType: 'spend',
        clientId: cid,
        payload: payload.toJson(),
      );
      final now = DateTime.now().toUtc().toIso8601String();
      return SpendOut(
        id: id,
        entryDate: payload.entryDate ?? IstDateHelper.todayIstString(),
        amountPaise: payload.amountPaise ?? 0,
        category: payload.category ?? 'other',
        note: payload.note,
        clientId: cid,
        createdAt: now,
        updatedAt: now,
      );
    }

    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.spends}/$id',
        data: payload.toJson(),
      );
      _setOffline?.call(false);
      return SpendOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueUpdate(
          entityType: 'spend',
          clientId: clientId ?? id,
          serverId: id,
          payload: payload.toJson(),
        );
        final now = DateTime.now().toUtc().toIso8601String();
        return SpendOut(
          id: id,
          entryDate: payload.entryDate ?? IstDateHelper.todayIstString(),
          amountPaise: payload.amountPaise ?? 0,
          category: payload.category ?? 'other',
          note: payload.note,
          clientId: clientId,
          createdAt: now,
          updatedAt: now,
        );
      }
      throw apiErr;
    }
  }

  Future<void> deleteSpend(String id, {String? clientId}) async {
    if (id.startsWith('offline-') && _db != null) {
      final cid = clientId ?? id.replaceFirst('offline-', '');
      await _db.enqueueDelete(entityType: 'spend', clientId: cid);
      return;
    }

    try {
      await _client.dio.delete<void>('${ApiPaths.spends}/$id');
      _setOffline?.call(false);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueDelete(
          entityType: 'spend',
          clientId: clientId ?? id,
          serverId: id,
        );
        return;
      }
      throw apiErr;
    }
  }

  Future<SpendOut> restoreSpend(String id) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.spends}/$id/restore',
      );
      return SpendOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<CategoryOut>> listCategories({bool includeArchived = false}) async {
    try {
      final res = await _client.dio.get<List<dynamic>>(
        ApiPaths.categories,
        queryParameters: includeArchived ? {'include_archived': true} : null,
      );
      return (res.data ?? const [])
          .map((e) => CategoryOut.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<CategoryOut> createCustomCategory(CategoryCreate payload) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.categories,
        data: payload.toJson(),
      );
      return CategoryOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<CategoryOut> updateCategory(String id, CategoryUpdate payload) async {
    try {
      final res = await _client.dio.patch<Map<String, dynamic>>(
        '${ApiPaths.categories}/$id',
        data: payload.toJson(),
      );
      return CategoryOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<CategoryOut>> reorderCategories(List<String> orderedIds) async {
    try {
      final res = await _client.dio.put<List<dynamic>>(
        '${ApiPaths.categories}/order',
        data: CategoryOrderUpdate(orderedIds: orderedIds).toJson(),
      );
      return (res.data ?? const [])
          .map((e) => CategoryOut.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<CategoryOut> archiveCategory(String id) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.categories}/$id/archive',
      );
      return CategoryOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<CategoryOut> restoreCategory(String id) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.categories}/$id/restore',
      );
      return CategoryOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteCategory(String id) async {
    try {
      await _client.dio.delete<void>('${ApiPaths.categories}/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
