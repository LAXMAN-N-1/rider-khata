import 'package:dio/dio.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';

class ReportsRepository {
  final ApiClient _client;

  ReportsRepository(this._client);

  Future<ReportSummaryOut> getSummary({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.reportsSummary,
        queryParameters: {
          'period': period,
          'date': ?date,
          'from': ?from,
          'to': ?to,
        },
      );
      return ReportSummaryOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<IncomeAnalysisOut> getIncomeAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.reportsIncomeAnalysis,
        queryParameters: {
          'period': period,
          'date': ?date,
          'from': ?from,
          'to': ?to,
        },
      );
      return IncomeAnalysisOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<SpendAnalysisOut> getSpendAnalysis({
    required String period,
    String? date,
    String? from,
    String? to,
  }) async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(
        ApiPaths.reportsSpendAnalysis,
        queryParameters: {
          'period': period,
          'date': ?date,
          'from': ?from,
          'to': ?to,
        },
      );
      return SpendAnalysisOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
