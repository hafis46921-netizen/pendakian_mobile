import 'dart:convert';

import '../api_config.dart';
import 'api_client.dart';
import 'session_service.dart';

class ApiService {
  // Gunakan 10.0.2.2 untuk Emulator Android, atau IP Laptop untuk HP asli
  static const String baseUrl = ApiConfig.baseUrl;

  // Fungsi Login
  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await ApiClient.post(
      '/login',
      body: {'email': email, 'password': password},
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      auth: false,
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      final token = data['token'] ?? data['access_token'];
      if (token is String && token.isNotEmpty) {
        await SessionService.saveToken(token);
      }
      return data;
    } else {
      throw Exception('Login Gagal');
    }
  }

  // Fungsi ambil data gunung (Contoh route: /user/gunungs)
  Future<List<dynamic>> getGunungs() async {
    final response = await ApiClient.get('/user/gunungs', auth: false);

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception('Gagal ambil data gunung');
    }
  }

  Future<Map<String, String>> getHeaders() async {
    return SessionService.authHeaders();
  }

  // Contoh mengambil profile user
  Future<Map<String, dynamic>> getProfile() async {
    final response = await ApiClient.get('/user/profile');
    return json.decode(response.body);
  }
}
