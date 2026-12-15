import 'package:dio/dio.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';

class SpendsRepository {
  final ApiClient _client;

  SpendsRepository(this._client);

  Future<SpendListOut> listSpends({
    String? from,
    String? to,
    String? category,
    int limit = 100,
    int offset = 0,
  }) async {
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
      return SpendListOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<SpendOut> createSpend(SpendCreate payload) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.spends,
        data: payload.toJson(),
      );
      return SpendOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<SpendOut> updateSpend(String id, SpendUpdate payload) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.spends}/$id',
        data: payload.toJson(),
      );
      return SpendOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteSpend(String id) async {
    try {
      await _client.dio.delete<void>('${ApiPaths.spends}/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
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
}
