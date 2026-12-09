import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_keys.dart';
import '../widgets/app_snackbar.dart';

/// Sumber tunggal untuk sesi login.
///
/// Token disimpan di secure storage (Android Keystore / iOS Keychain).
/// Token lama di SharedPreferences dimigrasikan otomatis lalu dihapus.
class SessionService {
  SessionService._();

  static const String _tokenKey = 'token';
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static String? _cachedToken;
  static bool _initialized = false;
  static bool _usePrefsFallback = false;
  static bool _handlingUnauthorized = false;

  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final secureToken = await _storage.read(key: _tokenKey);
      if (secureToken != null && secureToken.isNotEmpty) {
        _cachedToken = secureToken;
        return;
      }
    } catch (e) {
      _usePrefsFallback = true;
      debugPrint('Secure storage tidak tersedia, memakai fallback: $e');
    }

    // Migrasi token lama dari SharedPreferences.
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacy = prefs.getString(_tokenKey);
      if (legacy != null && legacy.isNotEmpty) {
        _cachedToken = legacy;
        await _writeSecure(legacy);
        await prefs.remove(_tokenKey);
      }
    } catch (e) {
      debugPrint('Migrasi token gagal: $e');
    }
  }

  static Future<String?> token() async {
    if (_cachedToken != null) return _cachedToken;
    await init();
    if (_cachedToken != null) return _cachedToken;

    try {
      _cachedToken = await _storage.read(key: _tokenKey);
    } catch (_) {
      _usePrefsFallback = true;
    }

    if (_cachedToken == null && _usePrefsFallback) {
      final prefs = await SharedPreferences.getInstance();
      _cachedToken = prefs.getString(_tokenKey);
    }
    return _cachedToken;
  }

  static Future<bool> hasSession() async {
    final value = await token();
    return value != null && value.isNotEmpty;
  }

  static Future<void> saveToken(String value) async {
    _cachedToken = value;
    _handlingUnauthorized = false;
    await _writeSecure(value);

    // Pastikan tidak ada salinan token di SharedPreferences.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (_) {}
  }

  static Future<void> saveProfile({
    String? name,
    String? email,
    String? role,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (name != null) await prefs.setString('name', name);
    if (email != null) await prefs.setString('email', email);
    if (role != null) await prefs.setString('role', role);
  }

  static Future<Map<String, String>> authHeaders({bool json = false}) async {
    final value = await token();
    return {
      if (json) 'Content-Type': 'application/json',
      if (value != null && value.isNotEmpty) 'Authorization': 'Bearer $value',
    };
  }

  static Future<void> clear() async {
    _cachedToken = null;

    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove('name');
      await prefs.remove('email');
      await prefs.remove('role');
      await prefs.remove('foto');
      await prefs.remove('no_hp');
      await prefs.remove('alamat');
    } catch (_) {}
  }

  /// Dipanggil saat API membalas 401 (token kedaluwarsa/dicabut).
  static Future<void> handleUnauthorized() async {
    if (_handlingUnauthorized) return;
    _handlingUnauthorized = true;

    await clear();

    AppSnackbar.showOn(
      appScaffoldMessengerKey.currentState,
      'Sesi kamu sudah berakhir. Silakan login kembali.',
      type: SnackType.warning,
      duration: const Duration(seconds: 4),
    );

    appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (route) => false,
    );
  }

  static Future<void> _writeSecure(String value) async {
    if (_usePrefsFallback) {
      await _writePrefsFallback(value);
      return;
    }
    try {
      await _storage.write(key: _tokenKey, value: value);
    } catch (e) {
      _usePrefsFallback = true;
      debugPrint('Gagal menyimpan token ke secure storage: $e');
      await _writePrefsFallback(value);
    }
  }

  static Future<void> _writePrefsFallback(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, value);
  }
}
