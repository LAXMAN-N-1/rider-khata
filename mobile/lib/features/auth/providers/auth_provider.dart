import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/cold_start_retry.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';

/// Marks when the splash intro (or tap-to-skip) has finished.
final splashDoneProvider = StateProvider<bool>((ref) => false);

/// Injectable cold-start retry configuration (overridable in tests for speed).
final coldStartRetryConfigProvider = Provider<ColdStartRetryConfig>(
  (ref) => const ColdStartRetryConfig(),
);

enum AuthStatus {
  loading,
  authenticated,
  unauthenticated,
}

class AuthState {
  final AuthStatus status;
  final UserOut? user;
  final AppConfigOut? config;
  final String? bootstrapError;
  final bool isWakingServer;

  const AuthState({
    required this.status,
    this.user,
    this.config,
    this.bootstrapError,
    this.isWakingServer = false,
  });

  const AuthState.loading()
      : status = AuthStatus.loading,
        user = null,
        config = null,
        bootstrapError = null,
        isWakingServer = false;

  AuthState copyWith({
    AuthStatus? status,
    UserOut? user,
    AppConfigOut? config,
    String? bootstrapError,
    bool? isWakingServer,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      config: config ?? this.config,
      bootstrapError: clearError ? null : (bootstrapError ?? this.bootstrapError),
      isWakingServer: isWakingServer ?? this.isWakingServer,
    );
  }
}

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());
final themePrefsProvider = Provider<ThemePrefs>((ref) => ThemePrefs());

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier(ref.read(themePrefsProvider));
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final ThemePrefs _prefs;

  ThemeModeNotifier(this._prefs) : super(ThemeMode.system) {
    _load();
  }

  Future<void> _load() async {
    state = await _prefs.readThemeMode();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await _prefs.writeThemeMode(mode);
  }
}

final serverUrlProvider = StateNotifierProvider<ServerUrlNotifier, String>((ref) {
  return ServerUrlNotifier(ref.read(themePrefsProvider));
});

class ServerUrlNotifier extends StateNotifier<String> {
  final ThemePrefs _prefs;

  ServerUrlNotifier(this._prefs) : super(AppEnv.apiBaseUrl);

  Future<void> loadSavedUrl() async {
    if (kReleaseMode) return;
    final saved = await _prefs.readServerUrl();
    if (saved != null && saved.isNotEmpty) {
      state = saved;
    }
  }

  Future<void> setServerUrl(String? url) async {
    if (kReleaseMode) return;
    await _prefs.writeServerUrl(url);
    final cleaned = url?.trim() ?? '';
    state = cleaned.isEmpty ? AppEnv.apiBaseUrl : cleaned.replaceAll(RegExp(r'/+$'), '');
  }
}

final unauthorizedEventsProvider = Provider<StreamController<void>>((ref) {
  final controller = StreamController<void>.broadcast();
  ref.onDispose(controller.close);
  return controller;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStore = ref.read(tokenStoreProvider);
  final events = ref.read(unauthorizedEventsProvider);
  final client = ApiClient(
    readToken: tokenStore.readToken,
    onUnauthorized: () async {
      await tokenStore.clearToken();
      events.add(null);
    },
    baseUrl: ref.read(serverUrlProvider),
  );
  ref.listen<String>(serverUrlProvider, (_, next) {
    client.dio.options.baseUrl = next;
  });
  return client;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.read(apiClientProvider),
    db: ref.read(appDatabaseProvider),
  );
});

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(
    repo: ref.read(authRepositoryProvider),
    tokenStore: ref.read(tokenStoreProvider),
    unauthorizedStream: ref.read(unauthorizedEventsProvider).stream,
    db: ref.read(appDatabaseProvider),
    loadServerUrl: () => ref.read(serverUrlProvider.notifier).loadSavedUrl(),
    onConfigLoaded: (config, isLive) => ref
        .read(eventControllerProvider.notifier)
        .applyAppConfig(config, fromLiveServer: isLive),
    coldStartConfig: ref.read(coldStartRetryConfigProvider),
  );
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;
  final TokenStore _tokenStore;
  final AppDatabase? _db;
  late final StreamSubscription<void> _unauthSub;
  final Future<void> Function(AppConfigOut config, bool isLive)? _onConfigLoaded;
  final ColdStartRetryConfig _coldStartConfig;

  AuthNotifier({
    required AuthRepository repo,
    required TokenStore tokenStore,
    required Stream<void> unauthorizedStream,
    AppDatabase? db,
    Future<void> Function()? loadServerUrl,
    Future<void> Function(AppConfigOut config, bool isLive)? onConfigLoaded,
    ColdStartRetryConfig coldStartConfig = const ColdStartRetryConfig(),
  })  : _repo = repo,
        _tokenStore = tokenStore,
        _db = db,
        _loadServerUrl = loadServerUrl,
        _onConfigLoaded = onConfigLoaded,
        _coldStartConfig = coldStartConfig,
        super(const AuthState.loading()) {
    _unauthSub = unauthorizedStream.listen(
      (_) => markUnauthenticated(reason: AppStrings.errSessionEnded),
    );
  }

  final Future<void> Function()? _loadServerUrl;

  @override
  void dispose() {
    _unauthSub.cancel();
    super.dispose();
  }

  Future<void> bootstrap() async {
    state = state.copyWith(
      status: AuthStatus.loading,
      isWakingServer: false,
      clearError: true,
    );
    await _loadServerUrl?.call();

    final token = await _tokenStore.readToken();
    AppConfigOut? config;
    try {
      final loadedConfig = await runWithColdStartRetry<AppConfigOut>(
        operation: _repo.fetchAppConfig,
        config: _coldStartConfig,
        onWakingUp: (_, _) {
          if (mounted) {
            state = state.copyWith(
              status: AuthStatus.loading,
              isWakingServer: true,
              clearError: true,
            );
          }
        },
      );
      config = loadedConfig;
      MoneyFormatter.applyCurrencySymbol(loadedConfig.currency.symbol);
      await _onConfigLoaded?.call(loadedConfig, _repo.lastConfigWasLive);
    } catch (_) {
      // Non-fatal if offline cache already exists or unauthenticated login handles retry.
    }

    if (token == null || token.isEmpty) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        config: config ?? state.config,
        isWakingServer: false,
      );
      return;
    }

    try {
      final user = await runWithColdStartRetry<UserOut>(
        operation: _repo.getMe,
        config: _coldStartConfig,
        onWakingUp: (_, _) {
          if (mounted) {
            state = state.copyWith(
              status: AuthStatus.loading,
              isWakingServer: true,
              clearError: true,
            );
          }
        },
      );
      // Refresh config with user's custom categories now that token is verified.
      try {
        final refreshedConfig = await _repo.fetchAppConfig();
        config = refreshedConfig;
        MoneyFormatter.applyCurrencySymbol(refreshedConfig.currency.symbol);
        await _onConfigLoaded?.call(refreshedConfig, _repo.lastConfigWasLive);
      } catch (_) {}
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        config: config ?? state.config,
        isWakingServer: false,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _tokenStore.clearToken();
        state = AuthState(
          status: AuthStatus.unauthenticated,
          config: config ?? state.config,
          isWakingServer: false,
        );
      } else {
        final calmMessage = isColdStartRecoverable(e)
            ? AppStrings.serverWakeFailed
            : e.detail;
        state = state.copyWith(
          status: AuthStatus.loading,
          config: config ?? state.config,
          isWakingServer: false,
          bootstrapError: calmMessage,
        );
      }
    }
  }

  Future<void> login({
    required String phone,
    required String password,
  }) async {
    final res = await _repo.login(phone: phone, password: password);
    await _tokenStore.writeToken(res.accessToken);
    AppConfigOut? config = state.config;
    try {
      config = await _repo.fetchAppConfig();
      MoneyFormatter.applyCurrencySymbol(config.currency.symbol);
      await _onConfigLoaded?.call(config, _repo.lastConfigWasLive);
    } catch (_) {}
    state = AuthState(
      status: AuthStatus.authenticated,
      user: res.user,
      config: config,
    );
  }

  Future<void> register({
    required String name,
    required String phone,
    required String zomatoId,
    required String password,
  }) async {
    final res = await _repo.register(
      name: name,
      phone: phone,
      zomatoId: zomatoId,
      password: password,
    );
    await _tokenStore.writeToken(res.accessToken);
    AppConfigOut? config = state.config;
    try {
      config = await _repo.fetchAppConfig();
      MoneyFormatter.applyCurrencySymbol(config.currency.symbol);
      await _onConfigLoaded?.call(config, _repo.lastConfigWasLive);
    } catch (_) {}
    state = AuthState(
      status: AuthStatus.authenticated,
      user: res.user,
      config: config,
    );
  }

  Future<void> refreshAppConfig() async {
    try {
      final config = await _repo.fetchAppConfig();
      MoneyFormatter.applyCurrencySymbol(config.currency.symbol);
      await _onConfigLoaded?.call(config, _repo.lastConfigWasLive);
      state = state.copyWith(config: config);
    } catch (_) {}
  }

  Future<void> updateMe(UpdateMeRequest payload) async {
    final updated = await _repo.updateMe(payload);
    state = state.copyWith(user: updated);
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _repo.changePassword(
      ChangePasswordRequest(oldPassword: oldPassword, newPassword: newPassword),
    );
    // Backend revokes all tokens by incrementing token_version; require fresh sign-in.
    await _tokenStore.clearToken();
    await _db?.clearUserOfflineData();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      clearError: true,
    );
  }

  Future<void> deleteAccount(String password) async {
    await _repo.deleteAccount(DeleteMeRequest(password: password));
    await _tokenStore.clearToken();
    await _db?.clearUserOfflineData();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      clearError: true,
    );
  }

  Future<void> logout({bool allDevices = false}) async {
    if (allDevices) {
      try {
        await _repo.logoutAll();
      } catch (_) {}
    }
    await _tokenStore.clearToken();
    await _db?.clearUserOfflineData();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      clearError: true,
    );
  }

  void markUnauthenticated({String? reason}) {
    if (state.status != AuthStatus.unauthenticated || reason != null) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        bootstrapError: reason,
        clearError: reason == null,
      );
    }
  }
}
