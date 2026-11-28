import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; // Ikon & indikator khas iOS
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_config.dart';
import 'syarat_ketentuan_admin_page.dart';

class PendaftaranAdminGunungPage extends StatefulWidget {
  const PendaftaranAdminGunungPage({super.key});

  @override
  State<PendaftaranAdminGunungPage> createState() =>
      _PendaftaranAdminGunungPageState();
}

class _PendaftaranAdminGunungPageState
    extends State<PendaftaranAdminGunungPage> {
  final _formKey = GlobalKey<FormState>();
  final _namaGunungController = TextEditingController();
  final _lokasiController = TextEditingController();
  final _deskripsiController = TextEditingController();

  bool _isSubmitting = false;
  bool _isLoadingStatus = true;
  bool _isSuccess = false;
  bool _isRoleAdmin = false;

  Map<String, dynamic>? _latestRequest;
  String? _latestStatus;

  final List<PlatformFile> selectedFiles = [];

  static const int _maxFileSize = 4 * 1024 * 1024; // 4MB
  static const List<String> _allowedExtensions = ['pdf', 'jpg', 'jpeg', 'png'];

  bool get _isPending => _latestStatus == 'pending';
  bool get _isApproved => _latestStatus == 'approved' || _isRoleAdmin;
  bool get _isRejected => _latestStatus == 'rejected';
  bool get _isFormLocked => _isPending || _isApproved;

  @override
  void initState() {
    super.initState();
    _fetchStatus();
  }

  @override
  void dispose() {
    _namaGunungController.dispose();
    _lokasiController.dispose();
    _deskripsiController.dispose();
    super.dispose();
  }

  /// Mengambil status pengajuan terakhir dari backend.
  Future<void> _fetchStatus() async {
    setState(() => _isLoadingStatus = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';
      final role = (prefs.getString('role') ?? '').toLowerCase();

      if (token.isEmpty) {
        setState(() {
          _isLoadingStatus = false;
        });
        return;
      }

      final response = await http
          .get(
            Uri.parse("${ApiConfig.baseUrl}/user/admin-requests"),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 10));

      Map<String, dynamic>? latest;
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final raw = decoded is Map ? decoded['data'] : null;
        if (raw is List && raw.isNotEmpty) {
          latest = Map<String, dynamic>.from(raw.first);
        }
      }

      if (!mounted) return;
      setState(() {
        _latestRequest = latest;
        _latestStatus = latest?['status']?.toString();
        _isRoleAdmin = role.contains('admin_gunung');
        _isLoadingStatus = false;
      });
    } catch (e) {
      debugPrint("Gagal memuat status pengajuan: $e");
      if (!mounted) return;
      setState(() => _isLoadingStatus = false);
    }
  }

  /// Pilih dokumen pendukung (bisa menambah lebih dari satu file).
  Future<void> pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: _allowedExtensions,
    );

    if (result == null) return;

    final rejected = <String>[];
    setState(() {
      for (final file in result.files) {
        final ext = (file.extension ?? '').toLowerCase();
        if (!_allowedExtensions.contains(ext)) {
          rejected.add("${file.name} (format tidak didukung)");
          continue;
        }
        if (file.size > _maxFileSize) {
          rejected.add("${file.name} (lebih dari 4MB)");
          continue;
        }
        final exists = selectedFiles.any(
          (item) => item.name == file.name && item.size == file.size,
        );
        if (!exists) selectedFiles.add(file);
      }
    });

    if (rejected.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("File tidak ditambahkan: ${rejected.join(', ')}"),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  String _formatSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return "${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB";
    }
    if (bytes >= 1024) {
      return "${(bytes / 1024).toStringAsFixed(0)} KB";
    }
    return "$bytes B";
  }

  String _extractError(Map<String, dynamic>? body, String fallback) {
    if (body == null) return fallback;
    final message = body['message'];
    if (message is String && message.isNotEmpty) return message;

    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
      return first.toString();
    }
    return fallback;
  }

  Map<String, dynamic>? _decodeBody(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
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

  /// Buka halaman S&K lalu kirim pengajuan bila disetujui.
  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (selectedFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Upload minimal 1 dokumen pendukung.")),
      );
      return;
    }

    if (_isFormLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isPending
                ? "Pengajuan kamu masih menunggu verifikasi."
                : "Kamu sudah menjadi Admin Gunung.",
          ),
        ),
      );
      return;
    }

    final agreed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const SyaratKetentuanAdminPage()),
    );
    if (agreed != true) return;

    await _submitRequest();
  }

  Future<void> _submitRequest() async {
    setState(() => _isSubmitting = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      if (token.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Silakan login terlebih dahulu.")),
        );
        return;
      }

      final request = http.MultipartRequest(
        "POST",
        Uri.parse("${ApiConfig.baseUrl}/user/requests"),
      );

      request.headers['Accept'] = 'application/json';
      request.headers['Authorization'] = "Bearer $token";

      request.fields['request_type'] = 'admin_gunung';
      request.fields['nama_gunung'] = _namaGunungController.text.trim();
      request.fields['lokasi'] = _lokasiController.text.trim();
      request.fields['deskripsi'] = _deskripsiController.text.trim();

      for (final file in selectedFiles) {
        if (file.path == null) continue;
        request.files.add(
          await http.MultipartFile.fromPath('documents', file.path!),
        );
      }

      final response = await request.send();
      final resBody = await http.Response.fromStream(response);
      final data = _decodeBody(resBody.body);

      debugPrint("STATUS: ${response.statusCode}");
      debugPrint("BODY: ${resBody.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (!mounted) return;
        setState(() {
          _isSuccess = true;
          _latestStatus = 'pending';
          selectedFiles.clear();
          _namaGunungController.clear();
          _lokasiController.clear();
          _deskripsiController.clear();
        });
        return;
      }

      if (!mounted) return;

      if (response.statusCode == 401) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Sesi login berakhir. Silakan login ulang."),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (response.statusCode == 400) {
        // Kemungkinan besar masih ada pengajuan pending.
        await _fetchStatus();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _extractError(
                data,
                "Pengajuan kamu masih menunggu verifikasi Super Admin.",
              ),
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _extractError(data, "Gagal mengirim pengajuan. Silakan coba lagi."),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final iosBackgroundColor = isDark
        ? const Color(0xFF1C1C1E)
        : const Color(0xFFF2F2F7);
    final iosCardColor = isDark ? const Color(0xFF2C2C2E) : Colors.white;
    final iosSecondaryTextColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return Scaffold(
      backgroundColor: iosBackgroundColor,
      body: Column(
        children: [
          /// HEADER
          Stack(
            children: [
              Container(
                height: 180,
                width: double.infinity,
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/images/puncak_ciremai.jpg'),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Container(
                height: 180,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.5),
                      iosBackgroundColor.withOpacity(0.8),
                      iosBackgroundColor,
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 50,
                left: 8,
                right: 16,
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        CupertinoIcons.back,
                        color: Colors.white,
                        size: 28,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Expanded(
                      child: Text(
                        "Ajukan Admin Gunung",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: "Muat ulang status",
                      icon: const Icon(
                        CupertinoIcons.refresh,
                        color: Colors.white,
                        size: 22,
                      ),
                      onPressed: _isLoadingStatus ? null : _fetchStatus,
                    ),
                  ],
                ),
              ),
            ],
          ),

          /// BODY CONTENT
          Expanded(
            child: _isLoadingStatus
                ? const Center(child: CupertinoActivityIndicator())
                : SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: _isSuccess
                        ? _buildSuccessView(isDark, iosCardColor)
                        : _buildFormContent(
                            isDark,
                            iosCardColor,
                            iosSecondaryTextColor,
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessView(bool isDark, Color cardColor) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.check_mark_circled_solid,
                  color: Colors.green,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                "Pengajuan Berhasil Dikirim",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Pengajuan Admin Gunung kamu sedang diverifikasi oleh Super Admin. Pantau statusnya di riwayat.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  color: const Color(0xFF2F4B7C),
                  borderRadius: BorderRadius.circular(12),
                  onPressed: () async {
                    await _fetchStatus();
                    if (!mounted) return;
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/main-history',
                      (route) => false,
                    );
                  },
                  child: const Text(
                    "Lihat Riwayat Pendaftaran",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  color: isDark ? Colors.grey[800] : const Color(0xFFE9EDF5),
                  borderRadius: BorderRadius.circular(12),
                  onPressed: () => setState(() => _isSuccess = false),
                  child: Text(
                    "Tutup",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormContent(
    bool isDark,
    Color cardColor,
    Color? secondaryTextColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isPending) _buildStatusBannerPending(isDark, cardColor),
        if (_isApproved) _buildStatusBannerApproved(isDark, cardColor),
        if (_isRejected) _buildStatusBannerRejected(isDark, cardColor),
        if (!_isPending && !_isApproved) ...[
          /// INFO
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  CupertinoIcons.info_circle,
                  color: Color(0xFF2F4B7C),
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Pengajuan ini akan dikirim ke Super Admin untuk diverifikasi. Pastikan data gunung dan dokumen yang diupload valid.",
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.grey[300] : Colors.grey[800],
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _buildSectionHeader("INFORMASI PERAN"),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  CupertinoIcons.person_badge_plus,
                  color: Color(0xFF2F4B7C),
                  size: 20,
                ),
                const SizedBox(width: 12),
                const Text("Pengajuan sebagai", style: TextStyle(fontSize: 14)),
                const Spacer(),
                Text(
                  "Admin Gunung",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _buildSectionHeader("DATA GUNUNG"),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  _buildTextField(
                    controller: _namaGunungController,
                    label: "Nama Gunung",
                    hint: "Contoh: Gunung Ciremai",
                    isDark: isDark,
                    isRequired: true,
                  ),
                  Divider(height: 1, color: Colors.grey.withOpacity(0.25)),
                  _buildTextField(
                    controller: _lokasiController,
                    label: "Lokasi",
                    hint: "Contoh: Jawa Barat",
                    isDark: isDark,
                    isRequired: true,
                  ),
                  Divider(height: 1, color: Colors.grey.withOpacity(0.25)),
                  _buildTextField(
                    controller: _deskripsiController,
                    label: "Deskripsi / Keterangan",
                    hint:
                        "Jelaskan alasan pengajuan atau informasi tambahan tentang pengelolaan gunung.",
                    isDark: isDark,
                    maxLines: 4,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          _buildSectionHeader("DOKUMEN PERSYARATAN (WAJIB)"),
          _buildUploadSection(isDark, cardColor, secondaryTextColor),
          const SizedBox(height: 40),
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 14),
              color: const Color(0xFF2F4B7C),
              disabledColor: const Color(0xFF2F4B7C).withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
              onPressed: _isSubmitting ? null : _handleSubmit,
              child: _isSubmitting
                  ? const CupertinoActivityIndicator(color: Colors.white)
                  : const Text(
                      "Kirim Pengajuan",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 24),
        ],
        if (_isPending || _isApproved) ...[
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 13),
              color: cardColor,
              borderRadius: BorderRadius.circular(12),
              onPressed: _fetchStatus,
              child: const Text(
                "Muat Ulang Status",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }

  Widget _buildUploadSection(
    bool isDark,
    Color cardColor,
    Color? secondaryTextColor,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: _isSubmitting ? null : pickFiles,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(12),
              topRight: const Radius.circular(12),
              bottomLeft: Radius.circular(selectedFiles.isEmpty ? 12 : 0),
              bottomRight: Radius.circular(selectedFiles.isEmpty ? 12 : 0),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.arrow_up_doc,
                    color: Color(0xFF2F4B7C),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    "Tambah Dokumen Pendukung",
                    style: TextStyle(
                      fontSize: 16,
                      color: Color(0xFF2F4B7C),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Icon(CupertinoIcons.plus, size: 18, color: Colors.grey[400]),
                ],
              ),
            ),
          ),
          if (selectedFiles.isNotEmpty) ...[
            Divider(height: 1, thickness: 0.5, color: Colors.grey[300]),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: selectedFiles.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 0.5,
                indent: 48,
                color: Colors.grey[300],
              ),
              itemBuilder: (context, index) {
                final file = selectedFiles[index];
                return ListTile(
                  leading: const Icon(CupertinoIcons.doc, color: Colors.grey),
                  title: Text(
                    file.name,
                    style: const TextStyle(fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    _formatSize(file.size),
                    style: TextStyle(fontSize: 11, color: secondaryTextColor),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      CupertinoIcons.minus_circle_fill,
                      color: Colors.red,
                    ),
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            setState(() {
                              selectedFiles.removeAt(index);
                            });
                          },
                  ),
                );
              },
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Format: PDF/JPG/PNG, maksimal 4MB per file.",
                style: TextStyle(fontSize: 11, color: secondaryTextColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool isDark,
    bool isRequired = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label + (isRequired ? " *" : ""),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            textInputAction: maxLines == 1
                ? TextInputAction.next
                : TextInputAction.newline,
            style: TextStyle(
              fontSize: 15,
              color: isDark ? Colors.white : Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.grey[600] : Colors.grey[400],
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
            ),
            validator: isRequired
                ? (value) {
                    if (value == null || value.trim().isEmpty) {
                      return "$label wajib diisi";
                    }
                    return null;
                  }
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBannerPending(bool isDark, Color cardColor) {
    final gunung = _notesValue(
      _latestRequest?['notes']?.toString(),
      'Nama Gunung',
    );
    final lokasi = _notesValue(_latestRequest?['notes']?.toString(), 'Lokasi');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(CupertinoIcons.time, color: Colors.orange, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Pengajuan sedang diverifikasi",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Kamu masih memiliki pengajuan Admin Gunung yang menunggu keputusan Super Admin.",
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
                if (gunung.isNotEmpty || lokasi.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    [gunung, lokasi].where((e) => e.isNotEmpty).join(" • "),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.grey[300] : Colors.grey[800],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBannerApproved(bool isDark, Color cardColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            CupertinoIcons.check_mark_circled_solid,
            color: Colors.green,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Kamu sudah menjadi Admin Gunung",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Pengajuan kamu telah disetujui. Silakan kelola gunung melalui dashboard web admin.",
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBannerRejected(bool isDark, Color cardColor) {
    final reason = _latestRequest?['reason']?.toString() ?? '';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            CupertinoIcons.xmark_circle_fill,
            color: Colors.red,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Pengajuan sebelumnya ditolak",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : const Color(0xFF2F4B7C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  reason.isNotEmpty
                      ? "Alasan: $reason"
                      : "Kamu bisa memperbaiki data dan dokumen lalu mengajukan ulang.",
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 6),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          color: Colors.grey[500],
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
