import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Error validasi promo dengan pesan yang siap ditampilkan ke pengguna.
class PromoException implements Exception {
  PromoException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Hasil validasi kode promo dari endpoint `/user/promos/validate`.
class PromoValidationResult {
  const PromoValidationResult({
    required this.promo,
    required this.subtotal,
    required this.diskon,
    required this.totalSetelahDiskon,
    this.sisaKuota,
  });

  final Map<String, dynamic> promo;
  final int subtotal;
  final int diskon;
  final int totalSetelahDiskon;
  final int? sisaKuota;

  String get kodePromo => PromoService.kodePromo(promo);
}

/// Service fitur promo (endpoint backend Laravel).
///
/// Endpoint:
/// - GET  /user/promos           (publik, daftar promo aktif)
/// - POST /user/promos/validate  (auth, validasi kode promo)
class PromoService {
  PromoService._();

  /// Mengambil daftar promo aktif untuk beranda / halaman publik.
  /// Mengembalikan list kosong jika gagal agar UI tidak terganggu.
  static Future<List<Map<String, dynamic>>> getPromos() async {
    try {
      final response = await ApiClient.get('/user/promos', auth: false);
      if (response.statusCode != 200) {
        debugPrint('Promo gagal (${response.statusCode})');
        return [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return [];
      final data = decoded['data'];
      if (data is! List) return [];

      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (e) {
      debugPrint('Koneksi API Promo gagal: $e');
      return [];
    }
  }

  /// Validasi kode promo terhadap subtotal. Melempar [PromoException] bila
  /// kode tidak ditemukan / tidak valid / kedaluwarsa / kuota habis.
  static Future<PromoValidationResult> validatePromo({
    required String kodePromo,
    required int subtotal,
  }) async {
    final kode = kodePromo.trim().toUpperCase();
    if (kode.isEmpty) {
      throw PromoException('Masukkan kode promo terlebih dahulu.');
    }

    final response = await ApiClient.postJson(
      '/user/promos/validate',
      body: {'kode_promo': kode, 'subtotal': subtotal},
    );

    Map<String, dynamic>? decoded;
    try {
      final raw = jsonDecode(response.body);
      if (raw is Map) decoded = Map<String, dynamic>.from(raw);
    } catch (_) {}

    if (response.statusCode != 200) {
      throw PromoException(
        decoded?['message']?.toString() ?? 'Kode promo tidak valid.',
      );
    }

    final data = decoded?['data'];
    if (data is! Map) {
      throw PromoException('Promo tidak valid.');
    }
    final dataMap = Map<String, dynamic>.from(data);
    final promoRaw = dataMap['promo'];
    if (promoRaw is! Map) {
      throw PromoException('Promo tidak valid.');
    }
    final promo = Map<String, dynamic>.from(promoRaw);

    final diskon = _toInt(dataMap['diskon']);
    final subtotalResult = _toInt(dataMap['subtotal'], fallback: subtotal);

    return PromoValidationResult(
      promo: promo,
      subtotal: subtotalResult,
      diskon: diskon,
      totalSetelahDiskon: _toInt(
        dataMap['total_setelah_diskon'],
        fallback: (subtotalResult - diskon).clamp(0, subtotalResult),
      ),
      sisaKuota: dataMap['sisa_kuota'] == null
          ? null
          : _toInt(dataMap['sisa_kuota']),
    );
  }

  /// Menghitung potongan promo dari data promo, meniru logika backend
  /// (`Promo::hitungDiskon`): persen dibulatkan ke bawah, nominal langsung,
  /// lalu dibatasi maksimal sebesar subtotal.
  static int hitungDiskon(dynamic promo, int subtotal) {
    if (promo is! Map) return 0;
    if (subtotal <= 0) return 0;
    final nilai = _toInt(promo['nilai_potongan']);
    if (nilai <= 0) return 0;

    final jenis = promo['jenis_potongan']?.toString().toLowerCase() ?? '';
    final int diskon;
    if (jenis == 'persen') {
      final persen = nilai > 100 ? 100 : nilai;
      diskon = (subtotal * persen) ~/ 100;
    } else {
      diskon = nilai;
    }
    return diskon > subtotal ? subtotal : diskon;
  }

  // ---- Helper tampilan data promo ----

  static String kodePromo(dynamic promo) {
    if (promo is! Map) return '';
    return (promo['kode_promo'] ?? promo['kode'] ?? promo['code'] ?? '')
        .toString();
  }

  static String judul(dynamic promo) {
    if (promo is! Map) return 'Promo Spesial';
    final custom = promo['judul']?.toString().trim() ?? '';
    if (custom.isNotEmpty) return custom;
    return labelDiskon(promo);
  }

  static String deskripsi(dynamic promo) {
    if (promo is! Map) return '';
    final custom = promo['deskripsi']?.toString().trim() ?? '';
    if (custom.isNotEmpty) return custom;
    return 'Berlaku untuk pendakian selama periode promo masih aktif.';
  }

  static String labelDiskon(dynamic promo) {
    if (promo is! Map) return 'Promo Spesial';
    final nilai = _toInt(promo['nilai_potongan']);
    if (nilai <= 0) return 'Promo Spesial';
    final jenis = promo['jenis_potongan']?.toString().toLowerCase() ?? '';
    return jenis == 'persen' ? 'Diskon $nilai%' : 'Potongan ${formatRupiah(nilai)}';
  }

  static String? gambar(dynamic promo) {
    if (promo is! Map) return null;
    final raw = promo['gambar'] ?? promo['banner'] ?? promo['image'];
    final value = raw?.toString().trim() ?? '';
    if (value.isEmpty || value == 'null') return null;
    return value;
  }

  static String? masaBerlaku(dynamic promo) {
    if (promo is! Map) return null;
    final raw = promo['berlaku_sampai']?.toString().trim() ?? '';
    if (raw.length < 10) return raw.isEmpty ? null : raw;
    final datePart = raw.substring(0, 10);
    final parsed = DateTime.tryParse(datePart);
    if (parsed == null) return datePart;
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${parsed.day} ${bulan[parsed.month - 1]} ${parsed.year}';
  }

  static String formatRupiah(int nominal) {
    final str = nominal.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      final remaining = str.length - i;
      buffer.write(str[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return '${nominal < 0 ? '-' : ''}Rp $buffer';
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    if (value == null) return fallback;
    return int.tryParse(value.toString()) ??
        double.tryParse(value.toString())?.toInt() ??
        fallback;
  }
}
