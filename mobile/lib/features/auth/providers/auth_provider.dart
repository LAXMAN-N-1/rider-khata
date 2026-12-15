import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/offline/app_database.dart';
import 'package:rider_khata/core/offline/sync_service.dart';
import 'package:rider_khata/core/storage/token_storage.dart';
import 'package:rider_khata/features/auth/data/auth_repository.dart';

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

  const AuthState({
    required this.status,
    this.user,
    this.config,
    this.bootstrapError,
  });

  const AuthState.loading()
      : status = AuthStatus.loading,
        user = null,
        config = null,
        bootstrapError = null;

  AuthState copyWith({
    AuthStatus? status,
    UserOut? user,
    AppConfigOut? config,
    String? bootstrapError,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      config: config ?? this.config,
      bootstrapError: clearError ? null : (bootstrapError ?? this.bootstrapError),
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

final unauthorizedEventsProvider = Provider<StreamController<void>>((ref) {
  final controller = StreamController<void>.broadcast();
  ref.onDispose(controller.close);
  return controller;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStore = ref.read(tokenStoreProvider);
  final events = ref.read(unauthorizedEventsProvider);
  return ApiClient(
    readToken: tokenStore.readToken,
    onUnauthorized: () async {
      await tokenStore.clearToken();
      events.add(null);
    },
  );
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
  );
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;
  final TokenStore _tokenStore;
  final AppDatabase? _db;
  late final StreamSubscription<void> _unauthSub;

  AuthNotifier({
    required AuthRepository repo,
    required TokenStore tokenStore,
    required Stream<void> unauthorizedStream,
    AppDatabase? db,
  })  : _repo = repo,
        _tokenStore = tokenStore,
        _db = db,
        super(const AuthState.loading()) {
    _unauthSub = unauthorizedStream.listen((_) => markUnauthenticated());
  }

  @override
  void dispose() {
    _unauthSub.cancel();
    super.dispose();
  }

  Future<void> bootstrap() async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);

    AppConfigOut? config;
    try {
      config = await _repo.fetchAppConfig();
    } catch (_) {
      // Non-fatal at boot if offline; login/register will still work when network returns.
    }

    final token = await _tokenStore.readToken();
    if (token == null || token.isEmpty) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        config: config ?? state.config,
      );
      return;
    }

    try {
      final user = await _repo.getMe();
      // Refresh config with user's custom categories now that token is verified.
      try {
        config = await _repo.fetchAppConfig();
      } catch (_) {}
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        config: config ?? state.config,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _tokenStore.clearToken();
        state = AuthState(
          status: AuthStatus.unauthenticated,
          config: config ?? state.config,
        );
      } else {
        state = state.copyWith(
          status: AuthStatus.loading,
          config: config ?? state.config,
          bootstrapError: e.detail,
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

  void markUnauthenticated() {
    if (state.status != AuthStatus.unauthenticated) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        clearError: true,
      );
    }
  }
}
