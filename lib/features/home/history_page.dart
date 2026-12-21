// lib/features/ticket/history_page.dart
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api_config.dart';
import '../../services/api_client.dart';
import '../../services/secure_screen.dart';
import '../../services/session_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_log.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_badge.dart';
import '../ticket/struk_tiket_page.dart';
import '../tracking/tracking_models.dart';
import '../tracking/tracking_page.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  bool isLoggedIn = false;
  List pemesananData = [];
  List pendaftaranData = [];
  bool isLoading = true;

  // State untuk manajemen pengurutan tanggal (true = terbaru, false = terlama)
  bool _isNewestFirst = true;

  @override
  void initState() {
    super.initState();
    checkLoginStatus();
  }

  Future<void> checkLoginStatus() async {
    final hasSession = await SessionService.hasSession();

    if (hasSession) {
      setState(() {
        isLoggedIn = true;
      });
      fetchHistory();
    } else {
      setState(() {
        isLoggedIn = false;
        isLoading = false;
      });
    }
  }

  Future<void> fetchHistory() async {
    setState(() => isLoading = true);
    try {
      // 1. Ambil data untuk Tab Pemesanan
      final resPemesanan = await ApiClient.get(
        '/user/bookings',
        timeout: const Duration(seconds: 5),
      );

      // 2. Ambil data untuk Tab Pendaftaran
      final resPendaftaran = await ApiClient.get('/user/admin-requests');

      AppLog.d('Admin request status: ${resPendaftaran.statusCode}');

      if (resPemesanan.statusCode == 200) {
        final Map<String, dynamic> bodyPemesanan = json.decode(
          resPemesanan.body,
        );
        final List rawPemesanan = bodyPemesanan['data']['data'] ?? [];

        List rawPendaftaran = [];
        if (resPendaftaran.statusCode == 200) {
          AppLog.d('Admin request dimuat');

          final Map<String, dynamic> bodyPendaftaran = json.decode(
            resPendaftaran.body,
          );

          rawPendaftaran = bodyPendaftaran['data'] ?? [];
        }

        setState(() {
          pemesananData = rawPemesanan.map((item) {
            var rawPrice =
                item['total_price'] ??
                item['harga'] ??
                item['harga_total'] ??
                0;
            int parsedPrice =
                double.tryParse(rawPrice.toString())?.toInt() ?? 0;

            // API mengirim daftar sewa di `detail_sewa` dengan nama alat
            // bersarang di `peralatan.nama_alat`. Key lain dipertahankan
            // sebagai fallback agar tetap kompatibel dengan respons lama.
            final rentedRaw =
                item['detail_sewa'] ??
                item['detailSewa'] ??
                item['alat_sewa'] ??
                item['rented_equipments'] ??
                item['rented_items'] ??
                item['equipment'] ??
                item['items'] ??
                [];
            final rented = rentedRaw is List
                ? rentedRaw.map((e) {
                    if (e is! Map) return {'nama': e.toString()};
                    final map = Map<String, dynamic>.from(e);
                    final peralatan = map['peralatan'];
                    if (peralatan is Map) {
                      final alat = Map<String, dynamic>.from(peralatan);
                      final nama =
                          alat['nama_alat'] ?? alat['nama'] ?? alat['name'];
                      if (nama != null) map['nama'] ??= nama;
                      map['harga_sewa'] ??= alat['harga_sewa'];
                    }
                    final namaAlat = map['nama_alat'] ?? map['nama'];
                    if (namaAlat != null) map['nama'] ??= namaAlat;
                    final qty = map['jumlah'] ?? map['quantity'] ?? map['qty'];
                    if (qty != null) map['qty'] ??= qty;
                    return map;
                  }).toList()
                : <Map<String, dynamic>>[];

            return {
              'id': item['id'],
              'date': item['tanggal_naik'],
              'tanggal_turun': item['tanggal_turun'],
              'status': item['status'],
              'total_price': parsedPrice,
              'basecamp': item['basecamp'] != null
                  ? item['basecamp']['nama']
                  : 'Basecamp',
              'gunung':
                  item['basecamp']?['gunung']?['nama'] ??
                  item['gunung']?['nama'],
              'jumlah_pendaki': item['jumlah_pendaki'] ?? 1,
              'durasi': item['durasi_pendakian'] ?? 2,
              'order_id': item['order_id'],
              'kode_booking':
                  item['kode_booking'] ??
                  item['order_id'] ??
                  'BOOK-${item['id']}',
              'checkin_at': item['checkin_at'],
              'checkout_at': item['checkout_at'],
              'basecamp_id': item['basecamp_id'],
              'rented_equipment': rented,
              'pending_items': item['pending_items'],
              'diskon':
                  double.tryParse((item['diskon'] ?? 0).toString())?.toInt() ??
                  0,
              'kode_promo': item['kode_promo'],
              'promo': item['promo'],
            };
          }).toList();

          pendaftaranData = rawPendaftaran.map((item) {
            return {
              'id': item['id'],
              'date': item['created_at'],
              'status': item['status'],
              'type': item['request_type'],
              'basecamp': item['basecamp_id'] ?? '-',
              'notes': item['notes'],
              'reason': item['reason'],
              'documents': item['documents'] ?? [],
              'created_at': item['created_at'],
              'updated_at': item['updated_at'],
            };
          }).toList();

          // Jalankan fungsi sorting bawaan di awal load data
          _urutkanData();
          isLoading = false;
        });
        AppLog.d('Total pengajuan: ${pendaftaranData.length}');
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
      AppLog.e('Gagal memuat riwayat', e);
    }
  }

  // Fungsi Logika Mengurutkan Tanggal Pendakian
  void _urutkanData() {
    int sortLogic(dynamic a, dynamic b) {
      DateTime dateA =
          DateTime.tryParse(a['date']?.toString() ?? '') ?? DateTime(1970);
      DateTime dateB =
          DateTime.tryParse(b['date']?.toString() ?? '') ?? DateTime(1970);
      return _isNewestFirst ? dateB.compareTo(dateA) : dateA.compareTo(dateB);
    }

    pemesananData.sort(sortLogic);
    pendaftaranData.sort(sortLogic);
  }

  /// Status efektif booking: check-in/check-out menimpa status pembayaran.
  String _effectiveStatus(Map<String, dynamic> booking) {
    if (booking['checkout_at'] != null) return 'completed';
    if (booking['checkin_at'] != null) return 'checkin';
    return (booking['status'] ?? 'pending').toString().toLowerCase();
  }

  /// Booking hanya bisa dibatalkan/direschedule sebelum dibayar.
  bool _bisaDikelola(Map<String, dynamic> booking) =>
      _effectiveStatus(booking) == 'pending';

  BadgeTone _statusTone(String? status) {
    switch (status?.toLowerCase()) {
      case 'success':
      case 'confirmed':
      case 'approved':
      case 'paid':
        return BadgeTone.success;
      case 'checkin':
        return BadgeTone.primary;
      case 'completed':
        return BadgeTone.info;
      case 'pending':
        return BadgeTone.warning;
      case 'cancelled':
      case 'rejected':
      case 'failed':
        return BadgeTone.danger;
      default:
        return BadgeTone.neutral;
    }
  }

  String _statusLabel(String? status) {
    switch (status?.toLowerCase()) {
      case 'checkin':
        return 'Check-in';
      case 'completed':
        return 'Selesai';
      case 'confirmed':
        return 'Dikonfirmasi';
      case 'approved':
        return 'Disetujui';
      case 'pending':
        return 'Menunggu';
      case 'cancelled':
        return 'Dibatalkan';
      case 'rejected':
        return 'Ditolak';
      case 'paid':
        return 'Lunas';
      default:
        return (status ?? 'Status').toString();
    }
  }

  List<Map<String, dynamic>> _rentedEquipment(Map<String, dynamic> booking) {
    final raw = booking['rented_equipment'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  String _equipmentName(Map<String, dynamic> item) {
    final peralatan = item['peralatan'];
    final nested = peralatan is Map
        ? Map<String, dynamic>.from(peralatan)
        : const <String, dynamic>{};
    return (item['nama'] ??
            item['nama_alat'] ??
            item['name'] ??
            item['equipment_name'] ??
            item['alat'] ??
            nested['nama_alat'] ??
            nested['nama'] ??
            nested['name'] ??
            'Alat')
        .toString();
  }

  String _equipmentQty(Map<String, dynamic> item) {
    final qty =
        item['qty'] ?? item['jumlah'] ?? item['quantity'] ?? item['jml'] ?? 1;
    return qty.toString();
  }

  int _equipmentSubtotal(Map<String, dynamic> item) {
    final rawSubtotal = item['subtotal'] ?? item['harga_total'];
    final subtotal = double.tryParse(rawSubtotal?.toString() ?? '');
    if (subtotal != null) return subtotal.toInt();

    final rawPrice =
        item['harga_satuan'] ??
        item['harga_sewa'] ??
        item['harga'] ??
        item['price'];
    final price = double.tryParse(rawPrice?.toString() ?? '')?.toInt() ?? 0;
    final qty = double.tryParse(_equipmentQty(item))?.toInt() ?? 0;
    return price * qty;
  }

  // Fungsi Menampilkan Tiket Detail/Struk Digital untuk Bukti
  void _tampilkanDetailTiket(Map<String, dynamic> booking, bool isDark) {
    final canTrack =
        booking['checkin_at'] != null && booking['checkout_at'] == null;
    final sudahCheckin = booking['checkin_at'] != null;
    final sudahCheckout = booking['checkout_at'] != null;
    final kodeBooking =
        booking['kode_booking']?.toString() ??
        booking['order_id']?.toString() ??
        'BOOK-${booking['id']}';
    final status = booking['status']?.toString();
    final bisaDikelola = _bisaDikelola(booking);
    final rented = _rentedEquipment(booking);
    final diskonBooking =
        double.tryParse((booking['diskon'] ?? 0).toString())?.toInt() ?? 0;
    final kodePromoBooking =
        booking['kode_promo']?.toString() ??
        (booking['promo'] is Map
            ? booking['promo']['kode_promo']?.toString() ?? ''
            : '');
    final tanggalNaik = booking['date']?.toString() ?? '-';
    final tanggalTurun = booking['tanggal_turun']?.toString();
    final jadwal =
        (tanggalTurun != null &&
            tanggalTurun.isNotEmpty &&
            tanggalTurun != 'null')
        ? '$tanggalNaik - $tanggalTurun'
        : tanggalNaik;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final mutedBg = isDark
        ? AppColors.darkSurfaceMuted
        : AppColors.surfaceMuted;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    SecureScreen.enable();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9,
            ),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: AppRadius.xlRadius,
              border: Border.all(color: border),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkBorder
                          : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'E-ticket pendakian',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tunjukkan tiket ini kepada petugas basecamp',
                              style: TextStyle(
                                fontSize: 12,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      StatusBadge(
                        label: _statusLabel(status),
                        tone: _statusTone(status),
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: mutedBg,
                      borderRadius: AppRadius.lgRadius,
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (booking['gunung']?.toString().isNotEmpty ??
                                        false)
                                    ? booking['gunung'].toString()
                                    : 'SummitGo',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? const Color(0xFF93C5FD)
                                      : AppColors.primary,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                booking['basecamp']?.toString() ?? 'Basecamp',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: textPrimary,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 14),
                              _ticketInfoRow(
                                'Kode booking',
                                kodeBooking,
                                isDark,
                                valueBold: true,
                              ),
                              const SizedBox(height: 10),
                              _ticketInfoRow(
                                'Jadwal pendakian',
                                jadwal,
                                isDark,
                              ),
                              const SizedBox(height: 10),
                              _ticketInfoRow(
                                'Jumlah pendaki',
                                '${booking['jumlah_pendaki'] ?? 1} orang • ${booking['durasi'] ?? 2} hari',
                                isDark,
                              ),
                              const SizedBox(height: 10),
                              if (diskonBooking > 0) ...[
                                KeyedSubtree(
                                  key: const ValueKey('history-promo-diskon-row'),
                                  child: _ticketInfoRow(
                                    kodePromoBooking.isEmpty
                                        ? 'Potongan promo'
                                        : 'Potongan promo ($kodePromoBooking)',
                                    '- Rp $diskonBooking',
                                    isDark,
                                    valueColor: AppColors.success,
                                    valueBold: true,
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              _ticketInfoRow(
                                'Total pembayaran',
                                'Rp ${booking['total_price']}',
                                isDark,
                                valueColor: AppColors.success,
                                valueBold: true,
                              ),
                            ],
                          ),
                        ),
                        _ticketDivider(isDark),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: QrImageView(
                                  data: kodeBooking,
                                  version: QrVersions.auto,
                                  size: 170,
                                  backgroundColor: Colors.white,
                                  eyeStyle: const QrEyeStyle(
                                    eyeShape: QrEyeShape.square,
                                    color: Color(0xFF0F4C81),
                                  ),
                                  dataModuleStyle: const QrDataModuleStyle(
                                    dataModuleShape: QrDataModuleShape.square,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                kodeBooking,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                sudahCheckout
                                    ? 'Pendakian sudah selesai'
                                    : sudahCheckin
                                    ? 'Tiket sudah divalidasi (check-in)'
                                    : 'Tunjukkan QR ini ke petugas basecamp',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: sudahCheckin
                                      ? AppColors.success
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _equipmentSection(rented, isDark),
                  const SizedBox(height: 18),
                  if (bisaDikelola) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: mutedBg,
                        borderRadius: AppRadius.lgRadius,
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kelola booking',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Selesaikan pembayaran untuk mengunci tiket, atau '
                            'ubah jadwal dan batalkan sebelum membayar.',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          PrimaryButton(
                            label: 'Bayar sekarang',
                            icon: Icons.payments_outlined,
                            onPressed: () {
                              Navigator.pop(context);
                              _bukaPembayaran(booking);
                            },
                          ),
                          const SizedBox(height: 8),
                          PrimaryButton(
                            label: 'Ubah jadwal',
                            icon: Icons.edit_calendar_rounded,
                            variant: AppButtonVariant.outline,
                            onPressed: () {
                              Navigator.pop(context);
                              rescheduleBooking(booking);
                            },
                          ),
                          const SizedBox(height: 8),
                          PrimaryButton(
                            label: 'Batalkan booking',
                            icon: Icons.close_rounded,
                            variant: AppButtonVariant.danger,
                            onPressed: () {
                              Navigator.pop(context);
                              cancelBooking(parseInt(booking['id']) ?? 0);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (canTrack) ...[
                    PrimaryButton(
                      label: 'Lacak pendakian (GPS)',
                      icon: Icons.my_location_rounded,
                      variant: AppButtonVariant.outline,
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TrackingPage(
                              bookingId: parseInt(booking['id']) ?? 0,
                              bookingLabel:
                                  booking['order_id']?.toString() ??
                                  '#${booking['id']}',
                              basecampLabel: booking['basecamp']?.toString(),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  PrimaryButton(
                    label: 'Cetak struk',
                    icon: Icons.print_rounded,
                    variant: AppButtonVariant.outline,
                    onPressed: () => _bukaStruk(booking),
                  ),
                  const SizedBox(height: 10),
                  PrimaryButton(
                    label: 'Selesai & tutup',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ).whenComplete(() => SecureScreen.disable());
  }

  Widget _equipmentSection(List<Map<String, dynamic>> rented, bool isDark) {
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final surface = isDark
        ? AppColors.darkSurfaceMuted
        : AppColors.surfaceMuted;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.backpack_outlined,
                size: 18,
                color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Daftar alat disewa',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (rented.isEmpty)
            Text(
              'Tidak ada alat disewa pada pemesanan ini.',
              style: TextStyle(fontSize: 12, color: textSecondary),
            )
          else
            ...rented.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _equipmentName(item),
                            style: TextStyle(
                              fontSize: 13,
                              color: textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Builder(
                            builder: (context) {
                              final subtotal = _equipmentSubtotal(item);
                              if (subtotal <= 0) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  'Rp $subtotal',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: textSecondary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'x${_equipmentQty(item)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ticketDivider(bool isDark) {
    final color = isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1);
    return Row(
      children: [
        _notch(isDark, left: true),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dashWidth = 6.0;
              final dashCount = (constraints.maxWidth / (dashWidth * 2))
                  .floor();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(dashCount, (_) {
                  return SizedBox(
                    width: dashWidth,
                    height: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: color),
                    ),
                  );
                }),
              );
            },
          ),
        ),
        _notch(isDark, left: false),
      ],
    );
  }

  Widget _notch(bool isDark, {required bool left}) {
    final bg = isDark ? AppColors.darkSurface : AppColors.surface;
    return Container(
      width: 10,
      height: 20,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.horizontal(
          left: left ? Radius.zero : const Radius.circular(10),
          right: left ? const Radius.circular(10) : Radius.zero,
        ),
      ),
    );
  }

  Widget _ticketInfoRow(
    String label,
    String value,
    bool isDark, {
    bool valueBold = false,
    Color? valueColor,
  }) {
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: textSecondary),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13,
              fontWeight: valueBold ? FontWeight.w700 : FontWeight.w600,
              color: valueColor ?? textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  String _pesanError(String body, String fallback) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}
    return fallback;
  }

  Future<bool> _konfirmasiDialog({
    required String title,
    required String message,
    required String confirmLabel,
    Color confirmColor = AppColors.primary,
    IconData icon = Icons.help_outline_rounded,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    var tone = confirmColor;
    if (isDark && confirmColor == AppColors.danger) {
      tone = const Color(0xFFF87171);
    } else if (isDark && confirmColor == AppColors.primary) {
      tone = const Color(0xFF5EA2E0);
    }
    final confirmFg = isDark && confirmColor == AppColors.primary
        ? const Color(0xFF082033)
        : Colors.white;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.xlRadius,
            border: Border.all(color: border),
            boxShadow: AppShadows.soft(Colors.black),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(icon, color: tone, size: 22),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        foregroundColor: textPrimary,
                        side: BorderSide(color: border),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.mdRadius,
                        ),
                      ),
                      child: const Text('Kembali'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        elevation: 0,
                        backgroundColor: tone,
                        foregroundColor: confirmFg,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.mdRadius,
                        ),
                      ),
                      child: Text(confirmLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return result ?? false;
  }

  Future<void> _bukaPembayaran(Map<String, dynamic> booking) async {
    final payload = Map<String, dynamic>.from(booking)
      ..remove('snap_token')
      ..remove('redirect_url');

    await Navigator.pushNamed(
      context,
      '/invoice_pembayaran',
      arguments: payload,
    );

    if (!mounted) return;
    await fetchHistory();
  }

  Future<void> cancelBooking(int bookingId) async {
    final konfirmasi = await _konfirmasiDialog(
      title: 'Batalkan booking?',
      message:
          'Tiket pendakian ini akan dibatalkan dan tidak dapat dikembalikan. '
          'Kamu perlu membuat booking baru untuk mendaki di tanggal lain.',
      confirmLabel: 'Ya, batalkan',
      confirmColor: AppColors.danger,
      icon: Icons.close_rounded,
    );

    if (!konfirmasi || !mounted) return;

    setState(() => isLoading = true);

    try {
      final response = await ApiClient.patch(
        '/user/bookings/$bookingId/cancel',
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        AppSnackbar.success(context, 'Booking berhasil dibatalkan.');
        await fetchHistory();
      } else {
        setState(() => isLoading = false);
        AppSnackbar.error(
          context,
          _pesanError(response.body, 'Gagal membatalkan booking'),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      AppLog.e('Gagal membatalkan booking', e);
      AppSnackbar.error(
        context,
        'Gagal membatalkan booking. Periksa koneksi kamu.',
      );
    }
  }

  Future<void> rescheduleBooking(Map<String, dynamic> booking) async {
    final bookingId = parseInt(booking['id']) ?? 0;
    final currentDate = booking['date']?.toString() ?? '';
    final tanggalLama = currentDate.split('T').first;

    final now = DateTime.now();
    final firstDate = DateTime(now.year, now.month, now.day + 1);
    var lastDate = firstDate.add(const Duration(days: 365));

    // Tanggal naik baru tidak boleh melewati tanggal turun yang sudah ada.
    final tanggalTurunRaw = booking['tanggal_turun']?.toString() ?? '';
    final tanggalTurun = tanggalTurunRaw.split('T').first;
    final parsedTurun = DateTime.tryParse(tanggalTurun);
    DateTime? batasTurun;
    if (parsedTurun != null) {
      batasTurun = DateTime(
        parsedTurun.year,
        parsedTurun.month,
        parsedTurun.day,
      );
      if (batasTurun.isAfter(firstDate) && batasTurun.isBefore(lastDate)) {
        lastDate = batasTurun;
      }
    }

    DateTime initialDate = firstDate;
    final parsedCurrent = DateTime.tryParse(currentDate);
    if (parsedCurrent != null) {
      final nextDay = DateTime(
        parsedCurrent.year,
        parsedCurrent.month,
        parsedCurrent.day + 1,
      );
      if (nextDay.isAfter(firstDate)) {
        initialDate = nextDay.isAfter(lastDate) ? lastDate : nextDay;
      }
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Pilih tanggal naik baru',
    );

    if (picked == null || !mounted) return;

    String two(int v) => v.toString().padLeft(2, '0');
    final tanggal =
        '${picked.year.toString().padLeft(4, '0')}-${two(picked.month)}-${two(picked.day)}';

    if (tanggal == tanggalLama) {
      AppSnackbar.error(
        context,
        'Tanggal baru tidak boleh sama dengan tanggal sebelumnya',
      );
      return;
    }

    final pickedDate = DateTime(picked.year, picked.month, picked.day);
    if (batasTurun != null && pickedDate.isAfter(batasTurun)) {
      AppSnackbar.error(
        context,
        'Tanggal naik tidak boleh melewati tanggal turun ($tanggalTurun)',
      );
      return;
    }

    final konfirmasi = await _konfirmasiDialog(
      title: 'Ubah jadwal pendakian',
      message:
          'Tanggal naik akan diubah dari '
          '${tanggalLama.isEmpty ? '-' : tanggalLama} menjadi $tanggal.'
          '\n\nKetersediaan kuota mengikuti validasi server.',
      confirmLabel: 'Ya, ubah',
      icon: Icons.edit_calendar_rounded,
    );

    if (!konfirmasi || !mounted) return;

    setState(() => isLoading = true);

    try {
      final response = await ApiClient.patch(
        '/user/bookings/$bookingId/reschedule',
        body: jsonEncode({'tanggal_naik': tanggal}),
        headers: {'Content-Type': 'application/json'},
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        AppSnackbar.success(context, 'Jadwal pendakian berhasil diubah!');
        await fetchHistory();
      } else {
        setState(() => isLoading = false);
        AppSnackbar.error(
          context,
          _pesanError(response.body, 'Gagal mengubah jadwal'),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      AppLog.e('Gagal reschedule booking', e);
      AppSnackbar.error(
        context,
        'Gagal mengubah jadwal. Periksa koneksi kamu.',
      );
    }
  }

  Future<void> cancelAdminRequest(int requestId) async {
    final konfirmasi = await _konfirmasiDialog(
      title: 'Batalkan pengajuan?',
      message:
          'Pengajuan admin ini akan dibatalkan dan tidak dapat dikembalikan.',
      confirmLabel: 'Ya, batalkan',
      confirmColor: AppColors.danger,
      icon: Icons.close_rounded,
    );

    if (!konfirmasi || !mounted) return;

    try {
      final response = await ApiClient.delete(
        '/user/admin-requests/$requestId',
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        AppSnackbar.success(context, 'Pengajuan berhasil dibatalkan.');
        await fetchHistory();
      } else {
        AppSnackbar.warning(
          context,
          _pesanError(response.body, 'Gagal membatalkan pengajuan'),
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppLog.e('Gagal membatalkan pengajuan', e);
      AppSnackbar.error(
        context,
        'Gagal membatalkan pengajuan. Periksa koneksi kamu.',
      );
    }
  }

  String _notesValue(String? notes, String key) {
    if (notes == null || notes.isEmpty) return '';
    final prefix = "$key:";
    final buffer = StringBuffer();
    var found = false;

    for (final line in notes.split('\n')) {
      if (line.startsWith(prefix)) {
        found = true;
        buffer.write(line.substring(prefix.length).trim());
        continue;
      }
      if (found) {
        if (RegExp(r'^(Nama Gunung|Lokasi|Deskripsi):').hasMatch(line)) {
          break;
        }
        if (line.trim().isNotEmpty) {
          buffer.write(buffer.isEmpty ? line.trim() : "\n${line.trim()}");
        }
      }
    }
    return buffer.toString().trim();
  }

  Widget _pengajuanInfoLine(String label, String value, bool isDark) {
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    return Text(
      "$label: ${value.isNotEmpty ? value : '-'}",
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, color: textSecondary),
    );
  }

  Future<void> _openDocument(String? path) async {
    if (path == null || path.isEmpty) return;
    final uri = Uri.parse("${ApiConfig.storageUrl}/storage/$path");
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        AppSnackbar.info(context, "Tidak bisa membuka dokumen.");
      }
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, "Gagal membuka dokumen: $e");
    }
  }

  void _tampilkanDetailPengajuan(Map<String, dynamic> request, bool isDark) {
    final notes = request['notes']?.toString();
    final namaGunung = _notesValue(notes, 'Nama Gunung');
    final lokasi = _notesValue(notes, 'Lokasi');
    final deskripsi = _notesValue(notes, 'Deskripsi');
    final status = request['status']?.toString() ?? 'pending';
    final reason = request['reason']?.toString() ?? '';
    final documents = request['documents'] is List
        ? request['documents'] as List
        : const [];

    final isPending = status == 'pending';
    final isRejected = status == 'rejected';
    final isApproved = status == 'approved';
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(20),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.xlRadius,
            border: Border.all(color: border),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkBorder
                          : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Detail pengajuan admin',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label: _statusLabel(status),
                      tone: _statusTone(status),
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _detailRow(
                  'Nama gunung',
                  namaGunung.isNotEmpty ? namaGunung : '-',
                  isDark,
                ),
                _detailRow('Lokasi', lokasi.isNotEmpty ? lokasi : '-', isDark),
                _detailRow(
                  'Tanggal pengajuan',
                  '${request['created_at'] ?? request['date'] ?? '-'}',
                  isDark,
                ),
                if (deskripsi.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Deskripsi',
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    deskripsi,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: textPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  'Status pengajuan',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                _timelineStep(
                  title: 'Pengajuan dikirim',
                  subtitle: 'Dokumen dan data gunung diterima sistem',
                  color: AppColors.success,
                  done: true,
                  isDark: isDark,
                ),
                _timelineStep(
                  title: 'Verifikasi Super Admin',
                  subtitle: isPending
                      ? 'Sedang menunggu keputusan'
                      : 'Sudah diproses',
                  color: isPending ? AppColors.warning : AppColors.success,
                  done: !isPending,
                  isDark: isDark,
                ),
                _timelineStep(
                  title: isRejected
                      ? 'Pengajuan ditolak'
                      : isApproved
                      ? 'Pengajuan disetujui'
                      : 'Hasil verifikasi',
                  subtitle: isPending
                      ? 'Belum ada keputusan'
                      : isRejected
                      ? (reason.isNotEmpty ? reason : 'Tanpa alasan')
                      : 'Selamat, kamu sekarang Admin Gunung',
                  color: isRejected
                      ? AppColors.danger
                      : isApproved
                      ? AppColors.success
                      : (isDark
                            ? AppColors.darkTextMuted
                            : AppColors.textMuted),
                  done: isRejected || isApproved,
                  isLast: true,
                  isDark: isDark,
                ),
                if (isRejected && reason.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: isDark ? 0.14 : 0.08),
                      borderRadius: AppRadius.mdRadius,
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      'Alasan penolakan: $reason',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? const Color(0xFFFCA5A5)
                            : AppColors.danger,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  'Dokumen (${documents.length})',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                if (documents.isEmpty)
                  Text(
                    'Tidak ada dokumen.',
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  )
                else
                  ...documents.map((doc) {
                    final name = doc is Map
                        ? (doc['document_name']?.toString() ?? 'Dokumen')
                        : 'Dokumen';
                    final path = doc is Map
                        ? doc['document_path']?.toString()
                        : null;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.insert_drive_file_outlined,
                          size: 18,
                          color: isDark
                              ? const Color(0xFF93C5FD)
                              : AppColors.primary,
                        ),
                      ),
                      title: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: textPrimary),
                      ),
                      trailing: Icon(
                        Icons.open_in_new_rounded,
                        size: 16,
                        color: textSecondary,
                      ),
                      onTap: () => _openDocument(path),
                    );
                  }),
                const SizedBox(height: 10),
                if (isPending)
                  PrimaryButton(
                    label: 'Batalkan pengajuan',
                    icon: Icons.cancel_outlined,
                    variant: AppButtonVariant.danger,
                    onPressed: () {
                      Navigator.pop(context);
                      cancelAdminRequest(request['id']);
                    },
                  ),
                if (isPending) const SizedBox(height: 10),
                PrimaryButton(
                  label: 'Tutup',
                  variant: AppButtonVariant.outline,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value, bool isDark) {
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineStep({
    required String title,
    required String subtitle,
    required Color color,
    required bool done,
    required bool isDark,
    bool isLast = false,
  }) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(
                done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked,
                size: 18,
                color: done
                    ? color
                    : (isDark ? AppColors.darkTextMuted : AppColors.textMuted),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: done
                        ? color.withValues(alpha: 0.35)
                        : (isDark
                              ? AppColors.darkBorder
                              : const Color(0xFFE2E8F0)),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Buka halaman preview & cetak struk untuk tiket tertentu.
  void _bukaStruk(Map<String, dynamic> booking) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StrukTiketPage(booking: booking)),
    );
  }

  Future<void> downloadTicketPdf(int bookingId) async {
    String? tempPath;
    try {
      final token = await SessionService.token();
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        AppSnackbar.warning(context, 'Silakan login terlebih dahulu.');
        return;
      }

      // 1. Gunakan Temporary Directory agar PDF Viewer bisa membaca filenya
      final dir = await getTemporaryDirectory();
      if (!mounted) return;
      final filePath = "${dir.path}/ticket_$bookingId.pdf";
      tempPath = "${dir.path}/ticket_${bookingId}_download.tmp";

      AppSnackbar.info(context, "Sedang mengunduh tiket...");

      await Dio().download(
        "${ApiConfig.baseUrl}/user/bookings/$bookingId/pdf",
        tempPath,
        options: Options(
          headers: {
            "Authorization": "Bearer $token",
            "Accept": "application/pdf",
          },
          // 2. Cegah Dio menyimpan file jika Laravel merespons 404 (Not Found) atau 500 (Error)
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      // Ganti cache lama hanya setelah unduhan baru berhasil, agar tiket yang
      // sudah ter-cache tidak hilang jika unduhan gagal.
      final tempFile = File(tempPath);
      if (!await tempFile.exists()) {
        throw Exception('File tiket hasil unduhan tidak ditemukan');
      }
      final targetFile = File(filePath);
      if (await targetFile.exists()) await targetFile.delete();
      await tempFile.rename(filePath);

      if (!mounted) return;
      AppSnackbar.success(
        context,
        "Tiket berhasil didownload, membuka file...",
      );

      // 3. Eksekusi OpenFile dan tangkap responnya
      final result = await OpenFile.open(filePath);

      if (!mounted) return;
      if (result.type != ResultType.done) {
        AppLog.w("Gagal membuka file: ${result.message}");
        AppSnackbar.warning(context, "Tidak ada aplikasi PDF Viewer di HP ini");
      }
    } on DioException catch (e) {
      await _hapusFileSementara(tempPath);
      if (e.response?.statusCode == 401) {
        SessionService.handleUnauthorized();
        return;
      }
      AppLog.e('Download tiket gagal', e);
      if (!mounted) return;
      AppSnackbar.error(
        context,
        "Gagal download tiket. Pastikan tiket sudah diverifikasi!",
      );
    } catch (e) {
      await _hapusFileSementara(tempPath);
      AppLog.e('Download tiket gagal', e);
      if (!mounted) return;
      AppSnackbar.error(
        context,
        "Gagal download tiket. Pastikan tiket sudah diverifikasi!",
      );
    }
  }

  Future<void> _hapusFileSementara(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;

    if (!isLoggedIn) {
      return Scaffold(
        backgroundColor: bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 42,
                    color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Kamu belum login',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Silakan login untuk melihat riwayat transaksi dan pengajuan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 220,
                  child: PrimaryButton(
                    label: 'Login sekarang',
                    onPressed: () => Navigator.pushNamed(context, '/login'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          title: const Text('Riwayat'),
          actions: [
            IconButton(
              onPressed: fetchHistory,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Muat ulang status tiket',
            ),
            const SizedBox(width: 4),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                dividerColor: isDark ? AppColors.darkBorder : AppColors.border,
                tabs: const [
                  Tab(text: 'Pemesanan'),
                  Tab(text: 'Pendaftaran'),
                ],
              ),
            ),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isNewestFirst = !_isNewestFirst;
                        _urutkanData();
                      });
                    },
                    child: filterDropdown(
                      _isNewestFirst ? 'Urutan: Terbaru' : 'Urutan: Terlama',
                      isDark,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  buildListView(pemesananData, isDark, isPemesananTab: true),
                  buildListView(pendaftaranData, isDark, isPemesananTab: false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildListView(List data, bool isDark, {required bool isPemesananTab}) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (data.isEmpty) {
      final textSecondary = isDark
          ? AppColors.darkTextSecondary
          : AppColors.textSecondary;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.confirmation_number_outlined,
                  size: 34,
                  color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isPemesananTab
                    ? 'Belum ada riwayat pemesanan.'
                    : 'Belum ada pengajuan admin gunung.',
                style: TextStyle(color: textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      itemCount: data.length,
      itemBuilder: (context, index) {
        final currentBooking = data[index];
        final String currentStatus = _effectiveStatus(currentBooking);

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.lgRadius,
            border: Border.all(color: border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isPemesananTab
                                ? '${currentBooking['basecamp']}'
                                : 'Pengajuan admin gunung',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isPemesananTab
                                ? 'Order ID: #${currentBooking['id']}'
                                : 'Pengajuan #${currentBooking['id']}',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: _statusLabel(currentStatus),
                      tone: _statusTone(currentStatus),
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!isPemesananTab) ...[
                  _pengajuanInfoLine(
                    'Nama gunung',
                    _notesValue(
                      currentBooking['notes']?.toString(),
                      'Nama Gunung',
                    ),
                    isDark,
                  ),
                  const SizedBox(height: 2),
                  _pengajuanInfoLine(
                    'Lokasi',
                    _notesValue(currentBooking['notes']?.toString(), 'Lokasi'),
                    isDark,
                  ),
                  const SizedBox(height: 6),
                ],
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${currentBooking['date']}',
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (isPemesananTab)
                  Column(
                    key: const ValueKey('history-list-total'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rp ${currentBooking['total_price']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.success,
                        ),
                      ),
                      if ((double.tryParse(
                                (currentBooking['diskon'] ?? 0).toString(),
                              )?.toInt() ??
                              0) >
                          0)
                        Text(
                          key: const ValueKey('history-list-savings'),
                          'Hemat Rp ${currentBooking['diskon']}'
                          '${(currentBooking['kode_promo']?.toString() ?? '')
                                  .isNotEmpty
                              ? ' • ${currentBooking['kode_promo']}'
                              : ''}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textSecondary,
                          ),
                        ),
                    ],
                  )
                else
                  StatusBadge(
                    label: 'Role: ${currentBooking['type']}',
                    tone: BadgeTone.info,
                    compact: true,
                  ),
                const SizedBox(height: 12),
                if (isPemesananTab)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (isPemesananTab && _bisaDikelola(currentBooking))
                        _actionChip(
                          icon: Icons.payments_outlined,
                          label: 'Bayar',
                          color: isDark
                              ? const Color(0xFF93C5FD)
                              : AppColors.primary,
                          onTap: () => _bukaPembayaran(currentBooking),
                        ),
                      _actionChip(
                        icon: Icons.confirmation_number_outlined,
                        label: 'Lihat detail',
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : AppColors.primary,
                        onTap: () =>
                            _tampilkanDetailTiket(currentBooking, isDark),
                      ),
                      _actionChip(
                        icon: Icons.download_rounded,
                        label: 'Download tiket',
                        color: AppColors.success,
                        onTap: () => downloadTicketPdf(currentBooking['id']),
                      ),
                      _actionChip(
                        icon: Icons.print_rounded,
                        label: 'Cetak struk',
                        color: AppColors.info,
                        onTap: () => _bukaStruk(currentBooking),
                      ),
                      if (isPemesananTab && _bisaDikelola(currentBooking))
                        _actionChip(
                          icon: Icons.edit_calendar_rounded,
                          label: 'Reschedule',
                          color: AppColors.info,
                          onTap: () => rescheduleBooking(currentBooking),
                        ),
                      if (isPemesananTab && _bisaDikelola(currentBooking))
                        _actionChip(
                          icon: Icons.close_rounded,
                          label: 'Batalkan',
                          color: AppColors.danger,
                          onTap: () => cancelBooking(currentBooking['id']),
                        ),
                    ],
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _actionChip(
                        icon: Icons.receipt_long_rounded,
                        label: 'Lihat detail pengajuan',
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : AppColors.primary,
                        onTap: () =>
                            _tampilkanDetailPengajuan(currentBooking, isDark),
                      ),
                      if (currentStatus.toLowerCase() == 'pending')
                        _actionChip(
                          icon: Icons.close_rounded,
                          label: 'Batalkan',
                          color: AppColors.danger,
                          onTap: () => cancelAdminRequest(currentBooking['id']),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _actionChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget filterDropdown(String hint, bool isDark) {
    final bg = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final text = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hint,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: text,
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.swap_vert_rounded, size: 16, color: text),
        ],
      ),
    );
  }
}
