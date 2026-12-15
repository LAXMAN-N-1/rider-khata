import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';

const _uuid = Uuid();

class TargetsRepository {
  final ApiClient _client;
  final AppDatabase? _db;
  final void Function(bool)? _setOffline;

  TargetsRepository(
    this._client, {
    AppDatabase? db,
    void Function(bool)? setOffline,
  })  : _db = db,
        _setOffline = setOffline;

  Future<List<TargetOut>> listTargets() async {
    const cacheKey = 'targets_list';
    try {
      final res = await _client.dio.get<List<dynamic>>(ApiPaths.targets);
      _setOffline?.call(false);
      await _db?.saveSnapshot(cacheKey, res.data ?? const []);
      return (res.data ?? const [])
          .map((e) => TargetOut.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is List<dynamic>) {
          return cached
              .map((e) => TargetOut.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      }
      throw apiErr;
    }
  }

  Future<TargetOut> createTarget(TargetCreate payload) async {
    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.targets,
        data: payload.toJson(),
      );
      return TargetOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<TargetOut> updateTarget(String id, TargetUpdate payload) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        '${ApiPaths.targets}/$id',
        data: payload.toJson(),
      );
      return TargetOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteTarget(String id) async {
    try {
      await _client.dio.delete<void>('${ApiPaths.targets}/$id');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<ContributionOut>> listContributions(String targetId) async {
    try {
      final res = await _client.dio.get<List<dynamic>>(
        '${ApiPaths.targets}/$targetId/contributions',
      );
      return (res.data ?? const [])
          .map((e) => ContributionOut.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<ContributionOut> addContribution(
    String targetId,
    ContributionCreate payload,
  ) async {
    final cid = payload.clientId ?? _uuid.v4();
    final withCid = ContributionCreate(
      amountPaise: payload.amountPaise,
      contributionDate: payload.contributionDate,
      incomeEntryId: payload.incomeEntryId,
      clientId: cid,
    );

    try {
      final res = await _client.dio.post<Map<String, dynamic>>(
        '${ApiPaths.targets}/$targetId/contributions',
        data: withCid.toJson(),
      );
      _setOffline?.call(false);
      return ContributionOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        _setOffline?.call(true);
        await _db.enqueueCreate(
          entityType: 'contribution',
          parentId: targetId,
          clientId: cid,
          payload: withCid.toJson(),
        );
        return ContributionOut(
          id: 'offline-$cid',
          targetId: targetId,
          contributionDate: withCid.contributionDate ?? IstDateHelper.todayIstString(),
          amountPaise: withCid.amountPaise,
          incomeEntryId: withCid.incomeEntryId,
          clientId: cid,
          createdAt: DateTime.now().toUtc().toIso8601String(),
        );
      }
      throw apiErr;
    }
  }

  Future<void> deleteContribution(String targetId, String contributionId) async {
    try {
      await _client.dio.delete<void>(
        '${ApiPaths.targets}/$targetId/contributions/$contributionId',
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
