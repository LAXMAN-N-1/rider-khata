import 'package:dio/dio.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';

class DashboardRepository {
  final ApiClient _client;
  final AppDatabase? _db;
  final void Function(bool)? _setOffline;

  DashboardRepository(
    this._client, {
    AppDatabase? db,
    void Function(bool)? setOffline,
  })  : _db = db,
        _setOffline = setOffline;

  Future<DashboardTodayOut> getToday({required String date}) async {
    final cacheKey = 'dashboard_today_$date';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.dashboardToday,
        queryParameters: {'date': date},
      );
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return DashboardTodayOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return DashboardTodayOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<List<QuickAddOut>> listQuickAdds() async {
    const cacheKey = 'quick_adds';
    try {
      final res = await _client.dio.get<List<dynamic>>(ApiPaths.quickAdds);
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data ?? const []);
      return (res.data ?? const [])
          .map((e) => QuickAddOut.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is List<dynamic>) {
          return cached
              .map((e) => QuickAddOut.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      }
      throw apiErr;
    }
  }

  Future<QuickAddOut> createQuickAdd(QuickAddCreate payload) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.quickAdds,
        data: payload.toJson(),
      );
      return QuickAddOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<QuickAddOut> updateQuickAdd(String id, QuickAddUpdate payload) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.quickAdds}/$id',
        data: payload.toJson(),
      );
      return QuickAddOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteQuickAdd(String id) async {
    try {
      await _client.dio.delete<void>('${ApiPaths.quickAdds}/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
