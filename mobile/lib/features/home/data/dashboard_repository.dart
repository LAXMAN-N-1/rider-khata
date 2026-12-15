import 'package:dio/dio.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';

class DashboardRepository {
  final ApiClient _client;

  DashboardRepository(this._client);

  Future<DashboardTodayOut> getToday({required String date}) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.dashboardToday,
        queryParameters: {'date': date},
      );
      return DashboardTodayOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<QuickAddOut>> listQuickAdds() async {
    try {
      final res = await _client.dio.get<List<dynamic>>(ApiPaths.quickAdds);
      return (res.data ?? const [])
          .map((e) => QuickAddOut.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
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
