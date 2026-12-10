import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../api_config.dart';

/// Service publik untuk data katalog: gunung, basecamp, dan perlengkapan.
///
/// Endpoint yang dipakai:
/// - GET /user/gunungs
/// - GET /user/basecamps (opsional ?gunung_id=)
/// - GET /basecamps/{id}/peralatan
///
/// Data di-cache agar Beranda, daftar basecamp, dan katalog alat tidak
/// memanggil API yang sama berulang kali.
class CatalogService {
  CatalogService._();

  static List<dynamic>? _gunungs;
  static final Map<int, List<dynamic>> _basecampsByGunung = {};
  static final Map<int, List<Map<String, dynamic>>> _peralatanByBasecamp = {};
  static List<Map<String, dynamic>>? _allPeralatan;

  static const Duration _timeout = Duration(seconds: 10);

  static Future<List<dynamic>> getGunungs({bool forceRefresh = false}) async {
    if (!forceRefresh && _gunungs != null) return _gunungs!;

    try {
      final rows = await _getPaginated('${ApiConfig.baseUrl}/user/gunungs');
      _gunungs = rows;
    } catch (e) {
      debugPrint('Gagal mengambil data gunung: $e');
      _gunungs ??= <dynamic>[];
    }
    return _gunungs!;
  }

  static Future<List<dynamic>> getBasecamps({
    int? gunungId,
    bool forceRefresh = false,
  }) async {
    final key = gunungId ?? 0;
    if (!forceRefresh && _basecampsByGunung.containsKey(key)) {
      return _basecampsByGunung[key]!;
    }

    try {
      final url = gunungId == null
          ? '${ApiConfig.baseUrl}/user/basecamps'
          : '${ApiConfig.baseUrl}/user/basecamps?gunung_id=$gunungId';
      final rows = await _getPaginated(url);
      _basecampsByGunung[key] = rows;
    } catch (e) {
      debugPrint('Gagal mengambil data basecamp: $e');
      _basecampsByGunung[key] = <dynamic>[];
    }
    return _basecampsByGunung[key]!;
  }

  static Future<List<Map<String, dynamic>>> getPeralatan(
    int basecampId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _peralatanByBasecamp.containsKey(basecampId)) {
      return _peralatanByBasecamp[basecampId]!;
    }

    // Jika memaksa data baru, cache gabungan (home) juga harus dibuang
    // supaya peralatan terbaru ikut tampil di seluruh halaman.
    if (forceRefresh) _allPeralatan = null;

    final items = <Map<String, dynamic>>[];
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/basecamps/$basecampId/peralatan'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(_timeout);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final data = decoded is Map ? decoded['data'] : null;

        if (data is List) {
          for (final group in data) {
            if (group is! Map) continue;
            final category =
                group['category']?.toString() ??
                group['kategori']?['nama_kategori']?.toString() ??
                'Lainnya';
            final groupItems = group['items'];

            if (groupItems is! List) continue;
            for (final raw in groupItems) {
              if (raw is! Map) continue;
              items.add({
                'id': raw['id'],
                'category': category,
                'name': raw['nama_alat']?.toString() ?? 'Peralatan',
                'desc': raw['deskripsi']?.toString() ?? '',
                'price': raw['harga_sewa'] ?? 0,
                'stock': raw['stok'] ?? 0,
                'image': raw['foto'],
                'basecamp_id': basecampId,
              });
            }
          }
        }
      } else {
        debugPrint(
          'Gagal mengambil peralatan basecamp $basecampId: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('Gagal mengambil peralatan basecamp $basecampId: $e');
    }

    _peralatanByBasecamp[basecampId] = items;
    return items;
  }

  /// Semua perlengkapan dari seluruh basecamp, ditambah info basecamp & gunung.
  static Future<List<Map<String, dynamic>>> getAllPeralatan({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _allPeralatan != null) return _allPeralatan!;

    final gunungs = await getGunungs(forceRefresh: forceRefresh);
    final basecamps = await getBasecamps(forceRefresh: forceRefresh);
    final gunungById = <String, String>{
      for (final g in gunungs)
        if (g is Map && g['id'] != null) g['id'].toString(): g['nama']?.toString() ?? 'Gunung',
    };

    final results = await Future.wait(
      basecamps.map((basecamp) async {
        if (basecamp is! Map) return <Map<String, dynamic>>[];
        final basecampId = _asInt(basecamp['id']);
        if (basecampId == null) return <Map<String, dynamic>>[];

        final items = await getPeralatan(
          basecampId,
          forceRefresh: forceRefresh,
        );
        final gunungName =
            gunungById[basecamp['gunung_id']?.toString()] ?? 'Gunung';

        return items
            .map(
              (item) => {
                ...item,
                'basecamp_nama': basecamp['nama']?.toString() ?? 'Basecamp',
                'basecamp_foto': basecamp['foto_utama'],
                'gunung_nama': gunungName,
                'basecamp': basecamp,
              },
            )
            .toList();
      }),
    );

    _allPeralatan = results.expand((items) => items).toList();
    return _allPeralatan!;
  }

  static Future<List<dynamic>> _getPaginated(String url) async {
    final parsed = Uri.parse(url);
    final rows = <dynamic>[];
    var page = 1;
    var lastPage = 1;

    do {
      final uri = parsed.replace(
        queryParameters: {...parsed.queryParameters, 'page': '$page'},
      );
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);

      if (response.statusCode != 200) break;

      final decoded = jsonDecode(response.body);
      final payload = decoded is Map ? decoded['data'] : null;

      if (payload is Map && payload['data'] is List) {
        rows.addAll(payload['data']);
        lastPage = _asInt(payload['last_page']) ?? 1;
        page++;
      } else if (payload is List) {
        rows.addAll(payload);
        break;
      } else if (decoded is List) {
        rows.addAll(decoded);
        break;
      } else {
        break;
      }
    } while (page <= lastPage && page <= 20);

    return rows;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static int parsePrice(dynamic raw) {
    if (raw is num) return raw.toInt();
    final value = raw?.toString().trim() ?? '';
    if (value.isEmpty) return 0;

    final parsed = double.tryParse(value);
    if (parsed != null) return parsed.toInt();

    final clean = value.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(clean) ?? 0;
  }

  static String formatRupiah(dynamic raw) {
    final value = parsePrice(raw);
    final str = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      final remaining = str.length - i;
      buffer.write(str[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return 'Rp $buffer';
  }

  static bool isGunungOpen(dynamic gunung) {
    if (gunung is! Map) return false;
    final status = gunung['status'];
    if (status is bool) return status;
    if (status is num) return status == 1;
    final value = status?.toString().toLowerCase().trim();
    return value == '1' ||
        value == 'aktif' ||
        value == 'buka' ||
        value == 'dibuka' ||
        value == 'open';
  }
}
