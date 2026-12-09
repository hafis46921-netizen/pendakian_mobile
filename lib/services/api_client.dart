import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../api_config.dart';
import 'session_service.dart';

/// Pembungkus HTTP terpusat.
///
/// - Menambahkan header Accept + Authorization otomatis.
/// - Memicu logout global saat menerima 401 pada request yang butuh login.
class ApiClient {
  ApiClient._();

  static const Duration _defaultTimeout = Duration(seconds: 15);

  static Uri _uri(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Uri.parse(path);
    }
    return Uri.parse('${ApiConfig.baseUrl}$path');
  }

  static Future<Map<String, String>> _headers({
    required bool auth,
    Map<String, String>? headers,
  }) async {
    final merged = <String, String>{'Accept': 'application/json'};
    if (auth) {
      merged.addAll(await SessionService.authHeaders());
    }
    if (headers != null) merged.addAll(headers);
    return merged;
  }

  static Future<http.Response> get(
    String path, {
    Map<String, String>? headers,
    Duration timeout = _defaultTimeout,
    bool auth = true,
  }) async {
    return _send(
      'GET',
      path,
      headers: headers,
      timeout: timeout,
      auth: auth,
    );
  }

  static Future<http.Response> post(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Duration timeout = _defaultTimeout,
    bool auth = true,
  }) async {
    return _send(
      'POST',
      path,
      body: body,
      headers: headers,
      timeout: timeout,
      auth: auth,
    );
  }

  static Future<http.Response> put(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Duration timeout = _defaultTimeout,
    bool auth = true,
  }) async {
    return _send(
      'PUT',
      path,
      body: body,
      headers: headers,
      timeout: timeout,
      auth: auth,
    );
  }

  static Future<http.Response> patch(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Duration timeout = _defaultTimeout,
    bool auth = true,
  }) async {
    return _send(
      'PATCH',
      path,
      body: body,
      headers: headers,
      timeout: timeout,
      auth: auth,
    );
  }

  static Future<http.Response> delete(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Duration timeout = _defaultTimeout,
    bool auth = true,
  }) async {
    return _send(
      'DELETE',
      path,
      body: body,
      headers: headers,
      timeout: timeout,
      auth: auth,
    );
  }

  /// Kirim MultipartRequest yang sudah dibuat pemanggil.
  /// Header auth & penanganan 401 tetap otomatis.
  static Future<http.Response> sendMultipart(
    http.MultipartRequest request, {
    bool auth = true,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (auth) {
      request.headers.addAll(await SessionService.authHeaders());
    }
    request.headers['Accept'] = 'application/json';

    final streamed = await request.send().timeout(timeout);
    final response = await http.Response.fromStream(streamed);
    _checkUnauthorized(response.statusCode, auth);
    return response;
  }

  static Future<http.Response> postJson(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? headers,
    Duration timeout = _defaultTimeout,
    bool auth = true,
  }) {
    return post(
      path,
      body: jsonEncode(body),
      headers: {'Content-Type': 'application/json', ...?headers},
      timeout: timeout,
      auth: auth,
    );
  }

  static Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
    Duration timeout = _defaultTimeout,
    required bool auth,
  }) async {
    final uri = _uri(path);
    final merged = await _headers(auth: auth, headers: headers);
    final client = http.Client();

    try {
      final http.Response response;
      switch (method) {
        case 'GET':
          response = await client.get(uri, headers: merged).timeout(timeout);
        case 'POST':
          response = await client
              .post(uri, headers: merged, body: body)
              .timeout(timeout);
        case 'PUT':
          response = await client
              .put(uri, headers: merged, body: body)
              .timeout(timeout);
        case 'PATCH':
          response = await client
              .patch(uri, headers: merged, body: body)
              .timeout(timeout);
        case 'DELETE':
          response = await client
              .delete(uri, headers: merged, body: body)
              .timeout(timeout);
        default:
          throw ArgumentError('Method $method tidak didukung');
      }

      _checkUnauthorized(response.statusCode, auth);
      return response;
    } finally {
      client.close();
    }
  }

  static void _checkUnauthorized(int statusCode, bool auth) {
    if (statusCode == 401 && auth) {
      unawaited(SessionService.handleUnauthorized());
    }
  }
}
