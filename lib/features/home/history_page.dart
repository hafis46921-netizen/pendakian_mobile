// lib/features/ticket/history_page.dart
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../api_config.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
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
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');

    if (token != null) {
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
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      // 1. Ambil data untuk Tab Pemesanan
      final resPemesanan = await http
          .get(
            Uri.parse("${ApiConfig.baseUrl}/user/bookings"),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 5));

      // 2. Ambil data untuk Tab Pendaftaran
      final resPendaftaran = await http.get(
        Uri.parse("${ApiConfig.baseUrl}/user/admin-requests"),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      print("STATUS ADMIN REQUEST = ${resPendaftaran.statusCode}");
      print("BODY ADMIN REQUEST = ${resPendaftaran.body}");

      if (resPemesanan.statusCode == 200) {
        final Map<String, dynamic> bodyPemesanan = json.decode(
          resPemesanan.body,
        );
        final List rawPemesanan = bodyPemesanan['data']['data'] ?? [];

        List rawPendaftaran = [];
        if (resPendaftaran.statusCode == 200) {
          print("ADMIN REQUEST BODY:");
          print(resPendaftaran.body);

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

            return {
              'id': item['id'],
              'date': item['tanggal_naik'],
              'status': item['status'],
              'total_price': parsedPrice,
              'basecamp': item['basecamp'] != null
                  ? item['basecamp']['nama']
                  : 'Basecamp',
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
        print("TOTAL REQUEST: ${pendaftaranData.length}");
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      setState(() => isLoading = false);
      debugPrint("Error fetchHistory: $e");
    }
  }

  // Fungsi Logika Mengurutkan Tanggal Pendakian
  void _urutkanData() {
    int Function(dynamic, dynamic) sortLogic = (a, b) {
      DateTime dateA =
          DateTime.tryParse(a['date']?.toString() ?? '') ?? DateTime(1970);
      DateTime dateB =
          DateTime.tryParse(b['date']?.toString() ?? '') ?? DateTime(1970);
      return _isNewestFirst ? dateB.compareTo(dateA) : dateA.compareTo(dateB);
    };

    pemesananData.sort(sortLogic);
    pendaftaranData.sort(sortLogic);
  }

  // Fungsi Menampilkan Tiket Detail/Struk Digital untuk Bukti
  void _tampilkanDetailTiket(Map<String, dynamic> booking, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final statusColor = _getStatusColor(booking['status']);
        final canTrack =
            booking['checkin_at'] != null && booking['checkout_at'] == null;
        final sudahCheckin = booking['checkin_at'] != null;
        final sudahCheckout = booking['checkout_at'] != null;
        final kodeBooking =
            booking['kode_booking']?.toString() ??
            booking['order_id']?.toString() ??
            'BOOK-${booking['id']}';
        return Container(
          margin: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  "E-TIKET PENDAKIAN",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  "Tunjukkan bukti ini kepada petugas basecamp",
                  style: TextStyle(color: Colors.grey[500], fontSize: 11),
                ),
                const SizedBox(height: 20),

                // Pembatas Garis Putus-putus Atas
                Text(
                  "--------------------------------------------------",
                  style: TextStyle(color: Colors.grey[300]),
                ),

                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Nama Basecamp",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      "${booking['basecamp']}",
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2F4B7C),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Kode Booking",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        kodeBooking,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Tanggal Naik",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      "${booking['date']}",
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Status Pembayaran",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        "${booking['status']}".toUpperCase(),
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 15),
                // Pembatas Garis Putus-putus Bawah
                Text(
                  "--------------------------------------------------",
                  style: TextStyle(color: Colors.grey[300]),
                ),
                const SizedBox(height: 15),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Total Pembayaran",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      "Rp ${booking['total_price']}",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),

                // QR E-TIKET (untuk scan validasi petugas basecamp)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: QrImageView(
                    data: kodeBooking,
                    version: QrVersions.auto,
                    size: 170,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF2F4B7C),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF2F4B7C),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  sudahCheckout
                      ? "Pendakian sudah selesai"
                      : sudahCheckin
                      ? "Tiket sudah divalidasi (check-in)"
                      : "Tunjukkan QR ini ke petugas basecamp",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: sudahCheckin ? Colors.green : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 20),

                // Tombol Lacak GPS (aktif setelah check-in basecamp)
                if (canTrack) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TrackingPage(
                              bookingId: (booking['id'] as num).toInt(),
                              bookingLabel:
                                  booking['order_id']?.toString() ??
                                  '#${booking['id']}',
                              basecampLabel: booking['basecamp']?.toString(),
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2F4B7C),
                        side: const BorderSide(
                          color: Color(0xFF2F4B7C),
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      icon: const Icon(Icons.my_location),
                      label: const Text(
                        "Lacak Pendakian (GPS)",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Tombol Tutup Struk
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2F4B7C),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      "Selesai & Tutup",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> cancelBooking(int bookingId) async {
    bool konfirmasi =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              "Batalkan Booking",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            content: const Text(
              "Apakah kamu yakin ingin membatalkan pesanan tiket pendakian ini?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Kembali"),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  "Ya, Batalkan",
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!konfirmasi) return;

    setState(() => isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final response = await http.patch(
        Uri.parse("${ApiConfig.baseUrl}/user/bookings/$bookingId/cancel"),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Booking sukses dibatalkan!")),
        );
        fetchHistory();
      } else {
        final errorResponse = jsonDecode(response.body);
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              errorResponse['message'] ?? "Gagal membatalkan booking",
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      setState(() => isLoading = false);
      debugPrint("Error cancelBooking: $e");
    }
  }

  Future<void> cancelAdminRequest(int requestId) async {
    bool konfirmasi =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Batalkan Pengajuan"),
            content: const Text(
              "Apakah Anda yakin ingin membatalkan pengajuan admin ini?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Kembali"),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  "Ya, Batalkan",
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (!konfirmasi) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final response = await http.delete(
        Uri.parse("${ApiConfig.baseUrl}/user/admin-requests/$requestId"),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Pengajuan berhasil dibatalkan")),
        );

        fetchHistory();
      } else {
        final body = jsonDecode(response.body);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(body['message'] ?? "Gagal membatalkan pengajuan"),
          ),
        );
      }
    } catch (e) {
      debugPrint("ERROR CANCEL REQUEST: $e");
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
    return Text(
      "$label: ${value.isNotEmpty ? value : '-'}",
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        color: isDark ? Colors.grey[400] : Colors.grey[600],
      ),
    );
  }

  Future<void> _openDocument(String? path) async {
    if (path == null || path.isEmpty) return;
    final uri = Uri.parse("${ApiConfig.storageUrl}/storage/$path");
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Tidak bisa membuka dokumen.")),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Gagal membuka dokumen: $e")));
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
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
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
                      color: Colors.grey[400],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Detail Pengajuan Admin",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF2F4B7C),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _getStatusColor(status).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        status.toUpperCase(),
                        style: TextStyle(
                          color: _getStatusColor(status),
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _detailRow(
                  "Nama Gunung",
                  namaGunung.isNotEmpty ? namaGunung : "-",
                  isDark,
                ),
                _detailRow("Lokasi", lokasi.isNotEmpty ? lokasi : "-", isDark),
                _detailRow(
                  "Tanggal Pengajuan",
                  "${request['created_at'] ?? request['date'] ?? '-'}",
                  isDark,
                ),
                if (deskripsi.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    "Deskripsi",
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.grey[500] : Colors.grey[500],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    deskripsi,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: isDark ? Colors.grey[300] : Colors.grey[800],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  "Status Pengajuan",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                  ),
                ),
                const SizedBox(height: 10),
                _timelineStep(
                  title: "Pengajuan dikirim",
                  subtitle: "Dokumen dan data gunung diterima sistem",
                  color: Colors.green,
                  done: true,
                  isDark: isDark,
                ),
                _timelineStep(
                  title: "Verifikasi Super Admin",
                  subtitle: isPending
                      ? "Sedang menunggu keputusan"
                      : "Sudah diproses",
                  color: isPending ? Colors.orange : Colors.green,
                  done: !isPending,
                  isDark: isDark,
                ),
                _timelineStep(
                  title: isRejected
                      ? "Pengajuan ditolak"
                      : isApproved
                      ? "Pengajuan disetujui"
                      : "Hasil verifikasi",
                  subtitle: isPending
                      ? "Belum ada keputusan"
                      : isRejected
                      ? (reason.isNotEmpty ? reason : "Tanpa alasan")
                      : "Selamat, kamu sekarang Admin Gunung",
                  color: isRejected
                      ? Colors.red
                      : isApproved
                      ? Colors.green
                      : Colors.grey,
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
                      color: Colors.red.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.withOpacity(0.3)),
                    ),
                    child: Text(
                      "Alasan penolakan: $reason",
                      style: const TextStyle(fontSize: 12, color: Colors.red),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  "Dokumen (${documents.length})",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                  ),
                ),
                const SizedBox(height: 6),
                if (documents.isEmpty)
                  Text(
                    "Tidak ada dokumen.",
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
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
                      leading: const Icon(
                        Icons.insert_drive_file_outlined,
                        size: 20,
                        color: Color(0xFF2F4B7C),
                      ),
                      title: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                      trailing: const Icon(Icons.open_in_new, size: 16),
                      onTap: () => _openDocument(path),
                    );
                  }),
                const SizedBox(height: 10),
                if (isPending)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        cancelAdminRequest(request['id']);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text(
                        "Batalkan Pengajuan",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2F4B7C),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      "Tutup",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey[500] : Colors.grey[500],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.grey[200] : Colors.grey[900],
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
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(
                done ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 18,
                color: done ? color : Colors.grey,
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: done ? color.withOpacity(0.4) : Colors.grey[300],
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
                      color: isDark ? Colors.white : Colors.grey[900],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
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

  Future<void> downloadTicketPdf(int bookingId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      // 1. Gunakan Temporary Directory agar PDF Viewer bisa membaca filenya
      final dir = await getTemporaryDirectory();
      final filePath = "${dir.path}/ticket_$bookingId.pdf";

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Sedang mengunduh tiket...")),
      );

      await Dio().download(
        "${ApiConfig.baseUrl}/user/bookings/$bookingId/pdf",
        filePath,
        options: Options(
          headers: {
            "Authorization": "Bearer $token",
            "Accept": "application/pdf",
          },
          // 2. Cegah Dio menyimpan file jika Laravel merespons 404 (Not Found) atau 500 (Error)
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Tiket berhasil didownload, membuka file..."),
        ),
      );

      // 3. Eksekusi OpenFile dan tangkap responnya
      final result = await OpenFile.open(filePath);

      if (result.type != ResultType.done) {
        debugPrint("Gagal membuka file: ${result.message}");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Tidak ada aplikasi PDF Viewer di HP ini"),
          ),
        );
      }
    } catch (e) {
      debugPrint("DOWNLOAD ERROR: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Gagal download tiket. Pastikan tiket sudah diverifikasi!",
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!isLoggedIn) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 100,
                  color: isDark ? Colors.grey[600] : Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  "Kamu belum login",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Silakan login untuk melihat riwayat transaksi.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isDark ? Colors.grey[400] : Colors.grey[700],
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.pushNamed(context, '/login'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF1E1E1E)
                        : const Color(0xFF2F4B7C),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                  child: const Text(
                    "Login Sekarang",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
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
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Column(
          children: [
            // 1. TOP HEADER AREA
            Stack(
              children: [
                Container(
                  height: 175,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF1E3A8A), Color(0xFF2F4B7C)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.elliptical(200, 20),
                    ),
                  ),
                ),
                Positioned(
                  top: -40,
                  right: -20,
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.04),
                    ),
                  ),
                ),
                Positioned(
                  top: 30,
                  left: -30,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.03),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Image.asset(
                                'assets/images/logosummitgo.png',
                                height: 35,
                                errorBuilder: (context, e, s) => const Icon(
                                  Icons.landscape,
                                  color: Colors.white,
                                ),
                              ),
                              const Text(
                                "Riwayat Tiket",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              IconButton(
                                onPressed: () => fetchHistory(),
                                icon: const Icon(
                                  Icons.refresh,
                                  color: Colors.white,
                                ),
                                tooltip: "Muat ulang status tiket",
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 25),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 40),
                          child: TabBar(
                            indicatorColor: Colors.white,
                            indicatorWeight: 3,
                            indicatorSize: TabBarIndicatorSize.label,
                            labelColor: Colors.white,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                            unselectedLabelColor: Colors.white70,
                            unselectedLabelStyle: TextStyle(
                              fontWeight: FontWeight.normal,
                              fontSize: 14,
                            ),
                            tabs: [
                              Tab(text: "Pemesanan"),
                              Tab(text: "Pendaftaran"),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 2. FILTER DROPDOWN AKSI (Hanya Urutkan Tanggal yang Tersisa)
            Padding(
              padding: const EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: 10,
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isNewestFirst =
                            !_isNewestFirst; // Toggle urutan tanggal
                        _urutkanData(); // Jalankan penyusunan ulang
                      });
                    },
                    child: filterDropdown(
                      _isNewestFirst ? "Urutan: Terbaru" : "Urutan: Terlama",
                      isDark,
                    ),
                  ),
                ],
              ),
            ),

            // 3. TAB CONTENT VIEWS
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
    if (isLoading)
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF2F4B7C)),
      );
    if (data.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.confirmation_number_outlined,
              size: 60,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 10),
            Text(
              isPemesananTab
                  ? "Belum ada riwayat transaksi."
                  : "Belum ada pengajuan admin gunung.",
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
      itemCount: data.length,
      itemBuilder: (context, index) {
        final currentBooking = data[index];
        final String currentStatus = currentBooking['checkout_at'] != null
            ? 'completed'
            : currentBooking['checkin_at'] != null
            ? 'checkin'
            : (currentBooking['status'] ?? 'pending');

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              title: Text(
                isPemesananTab
                    ? "${currentBooking['basecamp']}"
                    : "Pengajuan Admin Gunung",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Text(
                    isPemesananTab
                        ? "Order ID: #${currentBooking['id']}"
                        : "Pengajuan #${currentBooking['id']}",
                    style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                  ),
                  if (!isPemesananTab) ...[
                    const SizedBox(height: 4),
                    _pengajuanInfoLine(
                      "Nama Gunung",
                      _notesValue(
                        currentBooking['notes']?.toString(),
                        'Nama Gunung',
                      ),
                      isDark,
                    ),
                    const SizedBox(height: 2),
                    _pengajuanInfoLine(
                      "Lokasi",
                      _notesValue(
                        currentBooking['notes']?.toString(),
                        'Lokasi',
                      ),
                      isDark,
                    ),
                  ],
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 12,
                        color: Colors.grey[500],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        "${currentBooking['date']}",
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey[400] : Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (isPemesananTab)
                    Text(
                      "Rp ${currentBooking['total_price']}",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.teal,
                      ),
                    )
                  else
                    Text(
                      "Role: ${currentBooking['type']}",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.blue,
                      ),
                    ),
                  const SizedBox(height: 8),

                  // TOMBOL BARU: LIHAT DETAIL E-TIKET
                  if (isPemesananTab)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextButton.icon(
                          onPressed: () =>
                              _tampilkanDetailTiket(currentBooking, isDark),
                          icon: const Icon(
                            Icons.receipt_long_rounded,
                            size: 14,
                            color: Color(0xFF2F4B7C),
                          ),
                          label: const Text(
                            "Lihat Detail",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2F4B7C),
                            ),
                          ),
                        ),

                        TextButton.icon(
                          onPressed: () =>
                              downloadTicketPdf(currentBooking['id']),
                          icon: const Icon(
                            Icons.download,
                            size: 14,
                            color: Colors.green,
                          ),
                          label: const Text(
                            "Download Tiket",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (!isPemesananTab)
                    TextButton.icon(
                      onPressed: () =>
                          _tampilkanDetailPengajuan(currentBooking, isDark),
                      icon: const Icon(
                        Icons.receipt_long_rounded,
                        size: 14,
                        color: Color(0xFF2F4B7C),
                      ),
                      label: const Text(
                        "Lihat Detail Pengajuan",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2F4B7C),
                        ),
                      ),
                    ),
                ],
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _getStatusColor(currentStatus).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      currentStatus.toUpperCase(),
                      style: TextStyle(
                        color: _getStatusColor(currentStatus),
                        fontWeight: FontWeight.bold,
                        fontSize: 9,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  if (currentStatus.toLowerCase() == 'pending') ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () {
                        if (isPemesananTab) {
                          cancelBooking(currentBooking['id']);
                        } else {
                          cancelAdminRequest(currentBooking['id']);
                        }
                      },
                      child: const Text(
                        "Batalkan",
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget filterDropdown(String hint, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : const Color(0xFFF2F2F7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hint,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.grey[400] : Colors.grey[700],
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons
                .swap_vert_rounded, // Mengganti icon agar merepresentasikan sorting atas-bawah
            size: 16,
            color: isDark ? Colors.grey[500] : Colors.grey[600],
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'success':
      case 'confirmed':
      case 'approved':
        return Colors.green;
      case 'checkin':
        return const Color(0xFF2F4B7C);
      case 'completed':
        return Colors.blueGrey;
      case 'pending':
        return Colors.orange;
      case 'cancelled':
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
