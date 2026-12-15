import 'package:dio/dio.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';

class AuthRepository {
  final ApiClient _client;

  AuthRepository(this._client);

  Future<AppConfigOut> fetchAppConfig() async {
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(ApiPaths.appConfig);
      return AppConfigOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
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
    try {
      final res = await _client.dio.get<Map<String, dynamic>>(ApiPaths.me);
      return UserOut.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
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

  Future<void> logoutAll() async {
    try {
      await _client.dio.post<Map<String, dynamic>>(ApiPaths.authLogoutAll);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
