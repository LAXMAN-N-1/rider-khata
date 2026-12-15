import 'package:dio/dio.dart';

import 'package:rider_khata/core/strings.dart';

class AppEnv {
  AppEnv._();

  /// Override at build time with:
  ///   --dart-define=API_BASE_URL=https://api.example.com
  /// Default 10.0.2.2 reaches the host machine from an Android emulator.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static const String appVersion = '1.0.0';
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
    if (res != null && res.data is Map<String, dynamic>) {
      final map = res.data as Map<String, dynamic>;
      return ApiException(
        statusCode: res.statusCode,
        detail: (map['detail'] ?? 'Request failed').toString(),
        code: (map['code'] ?? 'http_error').toString(),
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
  final Dio dio;

  ApiClient({
    required TokenReader readToken,
    required UnauthorizedHandler onUnauthorized,
    String baseUrl = AppEnv.apiBaseUrl,
  }) : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
            sendTimeout: const Duration(seconds: 10),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        ) {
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
