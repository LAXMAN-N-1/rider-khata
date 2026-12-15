import 'package:dio/dio.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';

class IncomeRepository {
  final ApiClient _client;

  IncomeRepository(this._client);

  Future<IncomeListOut> listIncome({
    String? from,
    String? to,
    int limit = 100,
    int offset = 0,
  }) async {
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
      return IncomeListOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<IncomeOut> createIncome(IncomeCreate payload) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.income,
        data: payload.toJson(),
      );
      return IncomeOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<IncomeOut> updateIncome(String id, IncomeUpdate payload) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.income}/$id',
        data: payload.toJson(),
      );
      return IncomeOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteIncome(String id) async {
    try {
      await _client.dio.delete<void>('${ApiPaths.income}/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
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
