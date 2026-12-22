import 'package:dio/dio.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';

class AuthRepository {
  final ApiClient _client;
  final AppDatabase? _db;
  bool lastConfigWasLive = false;

  AuthRepository(this._client, {AppDatabase? db}) : _db = db;

  Future<AppConfigOut> fetchAppConfig() async {
    const cacheKey = 'app_config';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(ApiPaths.appConfig);
      await _db?.saveSnapshot(cacheKey, res.data!);
      lastConfigWasLive = true;
      return AppConfigOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          lastConfigWasLive = false;
          return AppConfigOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<AuthResponse> login({
    required String phone,
    required String password,
  }) async {
    try {
      final payload = LoginRequest(phone: phone, password: password);
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.authLogin,
        data: payload.toJson(),
      );
      return AuthResponse.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AuthResponse> register({
    required String name,
    required String phone,
    required String zomatoId,
    required String password,
  }) async {
    try {
      final payload = RegisterRequest(
        name: name,
        phone: phone,
        zomatoId: zomatoId,
        password: password,
      );
      final res = await _client.dio.post<Map<String, dynamic>>(
        ApiPaths.authRegister,
        data: payload.toJson(),
      );
      return AuthResponse.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<UserOut> getMe() async {
    const cacheKey = 'me_user';
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(ApiPaths.me);
      await _db?.saveSnapshot(cacheKey, res.data!);
      return UserOut.fromJson(res.data!);
    } on DioException catch (e) {
      final apiErr = ApiException.fromDio(e);
      if (apiErr.code == 'network_error' && _db != null) {
        final cached = await _db.readSnapshot(cacheKey);
        if (cached is Map<String, dynamic>) {
          return UserOut.fromJson(cached);
        }
      }
      throw apiErr;
    }
  }

  Future<UserOut> updateMe(UpdateMeRequest payload) async {
    try {
      final res = await _client.dio.put<Map<String, dynamic>>(
        ApiPaths.me,
        data: payload.toJson(),
      );
      return UserOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> changePassword(ChangePasswordRequest payload) async {
    try {
      await _client.dio.put<Map<String, dynamic>>(
        ApiPaths.mePassword,
        data: payload.toJson(),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteAccount(DeleteMeRequest payload) async {
    try {
      await _client.dio.delete<Map<String, dynamic>>(
        ApiPaths.me,
        data: payload.toJson(),
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> logoutAll() async {
    try {
      await _client.dio.post<Map<String, dynamic>>(ApiPaths.authLogoutAll);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
