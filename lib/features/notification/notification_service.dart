import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../services/api_client.dart';
import '../../utils/app_log.dart';
import 'notification_model.dart';

/// Akses API notifikasi di backend Laravel.
class NotificationService {
  NotificationService._();

  static Future<NotificationPageResult> fetch({int page = 1}) async {
    final response = await ApiClient.get(
      '/notifications?page=$page',
      timeout: const Duration(seconds: 15),
    );

    if (response.statusCode != 200) {
      throw Exception('Gagal memuat notifikasi (${response.statusCode})');
    }

    final body = json.decode(response.body) as Map<String, dynamic>;
    final paginator = (body['data'] as Map?)?.cast<String, dynamic>() ?? {};
    final rawItems = (paginator['data'] as List?) ?? const [];

    return NotificationPageResult(
      items: rawItems
          .whereType<Map>()
          .map((item) => AppNotification.fromJson(item.cast<String, dynamic>()))
          .toList(),
      currentPage: (paginator['current_page'] as num?)?.toInt() ?? page,
      lastPage: (paginator['last_page'] as num?)?.toInt() ?? page,
      total: (paginator['total'] as num?)?.toInt() ?? rawItems.length,
    );
  }

  static Future<int> unreadCount() async {
    final response = await ApiClient.get(
      '/notifications/unread-count',
      timeout: const Duration(seconds: 10),
    );

    if (response.statusCode != 200) return 0;

    final body = json.decode(response.body) as Map<String, dynamic>;
    final data = (body['data'] as Map?)?.cast<String, dynamic>() ?? {};
    return (data['unread_count'] as num?)?.toInt() ?? 0;
  }

  static Future<void> markRead(String id) async {
    await ApiClient.post('/notifications/$id/read');
  }

  static Future<void> markAllRead() async {
    await ApiClient.post('/notifications/read-all');
  }

  static Future<void> delete(String id) async {
    await ApiClient.delete('/notifications/$id');
  }

  static Future<void> clearAll() async {
    await ApiClient.delete('/notifications/clear-all');
  }

  /// Daftarkan token FCM device ini ke backend.
  static Future<void> registerDevice(String token, String platform) async {
    await ApiClient.postJson(
      '/notifications/device-token',
      body: {'token': token, 'platform': platform},
    );
  }

  /// Hapus token FCM device ini (dipanggil saat logout).
  static Future<void> unregisterDevice(String token, String platform) async {
    try {
      await ApiClient.delete(
        '/notifications/device-token',
        body: jsonEncode({'token': token, 'platform': platform}),
        headers: {'Content-Type': 'application/json'},
      );
    } catch (e) {
      AppLog.w('Gagal menghapus token FCM: $e');
    }
  }

  static bool get isSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }
}
