import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../api_config.dart';

/// Service untuk fitur rekomendasi gunung (endpoint backend Laravel).
///
/// Endpoint:
/// - GET  /user/recommendations?refresh=&gunung_id=&basecamp_id=
/// - POST /user/recommendations/events
class RecommendationService {
  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    if (token == null || token.isEmpty) return null;
    return token;
  }

  /// Mengambil daftar gunung yang direkomendasikan untuk user yang login.
  /// Mengembalikan list kosong jika belum login atau terjadi error.
  static Future<List<dynamic>> getRecommendations({
    bool refresh = false,
    int? gunungId,
    int? basecampId,
  }) async {
    final token = await _getToken();
    if (token == null) return [];

    final params = <String, String>{};
    if (refresh) params['refresh'] = '1';
    if (gunungId != null) params['gunung_id'] = gunungId.toString();
    if (basecampId != null) params['basecamp_id'] = basecampId.toString();

    try {
      final uri = Uri.parse(
        '${ApiConfig.baseUrl}/user/recommendations',
      ).replace(queryParameters: params.isEmpty ? null : params);

      final response = await http
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        debugPrint(
          'Rekomendasi gagal (${response.statusCode}): ${response.body}',
        );
        return [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return [];

      final data = decoded['data'];
      if (data is! Map) return [];

      final mountains = data['mountains'];
      if (mountains is! List) return [];

      return List<dynamic>.from(mountains);
    } catch (e) {
      debugPrint('Koneksi API Rekomendasi gagal: $e');
      return [];
    }
  }

  /// Mencatat event interaksi rekomendasi (click/booking/dismiss).
  /// Bersifat fire-and-forget, error tidak mengganggu UI.
  static Future<void> logEvent({
    required String eventType,
    String? targetType,
    int? targetId,
    Map<String, dynamic>? metadata,
  }) async {
    final token = await _getToken();
    if (token == null) return;

    try {
      await http
          .post(
            Uri.parse('${ApiConfig.baseUrl}/user/recommendations/events'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'event_type': eventType,
              if (targetType != null) 'target_type': targetType,
              if (targetId != null) 'target_id': targetId,
              if (metadata != null) 'metadata': metadata,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Gagal mencatat event rekomendasi: $e');
    }
  }
}
