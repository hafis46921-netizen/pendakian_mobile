import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_log.dart';
import 'api_client.dart';
import 'session_service.dart';

/// Sumber data profil user dari backend (`GET /user/profile`).
///
/// Backend hanya mengirim `name`, `email`, dan `role` saat login, sehingga
/// nomor telepon, alamat, serta foto tidak pernah masuk cache lokal. Service
/// ini melengkapi cache tersebut agar halaman Profil dan Ubah Profil tetap
/// terisi setelah login ulang / ganti perangkat.
class ProfileService {
  ProfileService._();

  /// Naik setiap cache profil berubah karena aksi user (login / simpan profil),
  /// sehingga halaman Profil bisa memuat ulang tanpa polling.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Ambil profil terbaru dari server lalu simpan ke cache lokal.
  ///
  /// Mengembalikan `false` jika tidak ada sesi, offline, atau server menolak.
  /// Tidak pernah melempar exception supaya aman dipanggil dari alur login.
  static Future<bool> syncFromServer() async {
    if (!await SessionService.hasSession()) return false;

    try {
      final response = await ApiClient.get(
        '/user/profile',
        timeout: const Duration(seconds: 15),
      );

      if (response.statusCode != 200) {
        AppLog.w('Gagal memuat profil (${response.statusCode})');
        return false;
      }

      final user = _extractUser(jsonDecode(response.body));
      if (user == null) return false;

      await saveUser(user);
      return true;
    } catch (e) {
      AppLog.w('Sinkronisasi profil dilewati: $e');
      return false;
    }
  }

  /// Simpan data profil ke cache lokal.
  ///
  /// [user] adalah objek user dari backend. [fallback] dipakai ketika server
  /// tidak mengirim field tertentu (mis. response tanpa `phone`).
  /// Set [notify] = true setelah aksi user agar halaman Profil refresh.
  static Future<void> saveUser(
    Map<dynamic, dynamic> user, {
    Map<String, String>? fallback,
    bool notify = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    Future<void> put(
      String key,
      dynamic serverValue,
      String? fallbackValue,
    ) async {
      final raw = serverValue ?? fallbackValue;
      if (raw == null) return;
      await prefs.setString(key, raw.toString());
    }

    await put('name', user['name'], fallback?['name']);
    await put('email', user['email'], fallback?['email']);
    await put('no_hp', user['phone'], fallback?['phone']);
    await put('alamat', user['alamat'], fallback?['alamat']);
    await put('foto', user['foto'], null);

    final role = user['role'];
    if (role is String && role.isNotEmpty) {
      await prefs.setString('role', role);
    }

    if (notify) revision.value++;
  }

  static Map<dynamic, dynamic>? _extractUser(dynamic decoded) {
    if (decoded is! Map) return null;

    final data = decoded['data'];
    if (data is Map) return data;

    final user = decoded['user'];
    if (user is Map) return user;

    if (decoded.containsKey('email')) return decoded;
    return null;
  }
}
