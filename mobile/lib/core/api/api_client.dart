import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:rider_khata/core/strings.dart';

class AppEnv {
  AppEnv._();

  /// Override at build time with:
  ///   --dart-define=API_BASE_URL=https://api.example.com
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.riderkhata.invalid',
  );

  static const String appVersion = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '1.3.1',
  );
}

class ApiException implements Exception {
  final int? statusCode;
  final String detail;
  final String code;

  const ApiException({
    required this.detail,
    required this.code,
    this.statusCode,
  });

  factory ApiException.fromDio(DioException err) {
    final res = err.response;
    final path = err.requestOptions.path;
    final isAuthAttempt =
        path.endsWith('/auth/login') || path.endsWith('/auth/register');

    if (res?.statusCode == 401 && !isAuthAttempt) {
      return const ApiException(
        statusCode: 401,
        detail: AppStrings.errSessionEnded,
        code: 'session_ended',
      );
    }

    if (res != null && res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      return ApiException(
        statusCode: res.statusCode,
        detail: (map['detail'] ?? 'Request failed').toString(),
        code: (map['code'] ?? 'http_error').toString(),
      );
    }
    if (res?.statusCode != null && res!.statusCode! >= 500) {
      return ApiException(
        statusCode: res.statusCode,
        detail: 'Server is waking up or temporarily busy (${res.statusCode}). Please tap Retry.',
        code: 'server_error',
      );
    }
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.connectionError) {
      return const ApiException(
        detail: AppStrings.errNetwork,
        code: 'network_error',
      );
    }
    return ApiException(
      statusCode: res?.statusCode,
      detail: err.message ?? 'Unexpected error',
      code: 'unknown_error',
    );
  }

  @override
  String toString() => detail;
}

typedef TokenReader = Future<String?> Function();
typedef UnauthorizedHandler = Future<void> Function();

class ApiClient {
  late final Dio dio;

  ApiClient({
    required TokenReader readToken,
    required UnauthorizedHandler onUnauthorized,
    String baseUrl = AppEnv.apiBaseUrl,
  }) {
    final effectiveBaseUrl =
        kReleaseMode && !baseUrl.startsWith('https://')
            ? AppEnv.apiBaseUrl
            : baseUrl;

    dio = Dio(
      BaseOptions(
        baseUrl: effectiveBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 15),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final path = err.requestOptions.path;
          final isAuthAttempt =
              path.endsWith('/auth/login') || path.endsWith('/auth/register');
          if (err.response?.statusCode == 401 && !isAuthAttempt) {
            await onUnauthorized();
          }
          handler.next(err);
        },
      ),
    );
  }
}
