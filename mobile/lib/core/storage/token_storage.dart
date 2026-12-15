import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class TokenStore {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> clearToken();
}

class SecureTokenStore implements TokenStore {
  static const String _tokenKey = 'auth_access_token';
  final FlutterSecureStorage _storage;

  SecureTokenStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  @override
  Future<String?> readToken() => _storage.read(key: _tokenKey);

  @override
  Future<void> writeToken(String token) => _storage.write(key: _tokenKey, value: token);

  @override
  Future<void> clearToken() => _storage.delete(key: _tokenKey);
}

class ThemePrefs {
  static const String _themeModeKey = 'theme_mode';
  static const String _serverUrlKey = 'api_base_url_override';

  Future<ThemeMode> readThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_themeModeKey);
      return switch (raw) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      return ThemeMode.system;
    }
  }

  Future<void> writeThemeMode(ThemeMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      };
      await prefs.setString(_themeModeKey, value);
    } catch (_) {}
  }

  Future<String?> readServerUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_serverUrlKey)?.trim();
      return (raw == null || raw.isEmpty) ? null : raw;
    } catch (_) {
      return null;
    }
  }

  Future<void> writeServerUrl(String? url) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cleaned = url?.trim() ?? '';
      if (cleaned.isEmpty) {
        await prefs.remove(_serverUrlKey);
      } else {
        await prefs.setString(_serverUrlKey, cleaned.replaceAll(RegExp(r'/+$'), ''));
      }
    } catch (_) {}
  }
}
