import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_config.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../../widgets/status_badge.dart';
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
    final bg = isDark ? AppColors.darkBackground : AppColors.background;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('Ajukan admin gunung'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang status',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoadingStatus ? null : _fetchStatus,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoadingStatus
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.page,
                AppSpacing.page,
                120,
              ),
              child: _isSuccess
                  ? _buildSuccessView(isDark)
                  : _buildFormContent(isDark),
            ),
    );
  }

  Widget _buildSuccessView(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.xlRadius,
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(isDark ? 0.16 : 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: AppColors.success,
              size: 40,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Pengajuan berhasil dikirim',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pengajuan Admin Gunung kamu sedang diverifikasi oleh Super Admin. Pantau statusnya di riwayat.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, height: 1.55, color: textSecondary),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Lihat riwayat pendaftaran',
            onPressed: () async {
              await _fetchStatus();
              if (!mounted) return;
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/main-history',
                (route) => false,
              );
            },
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'Tutup',
            variant: AppButtonVariant.outline,
            onPressed: () => setState(() => _isSuccess = false),
          ),
        ],
      ),
    );
  }

  Widget _buildFormContent(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isPending) _buildStatusBannerPending(isDark),
        if (_isApproved) _buildStatusBannerApproved(isDark),
        if (_isRejected) _buildStatusBannerRejected(isDark),
        if (!_isPending && !_isApproved) ...[
          _buildInfoCard(isDark),
          const SizedBox(height: AppSpacing.xl),
          _buildSectionLabel('Informasi peran'),
          _buildRoleCard(isDark),
          const SizedBox(height: AppSpacing.xl),
          _buildSectionLabel('Data gunung'),
          _buildFormCard(isDark),
          const SizedBox(height: AppSpacing.xl),
          _buildSectionLabel('Dokumen persyaratan'),
          _buildUploadSection(isDark),
          const SizedBox(height: 28),
          PrimaryButton(
            label: 'Kirim pengajuan',
            isLoading: _isSubmitting,
            onPressed: _isSubmitting ? null : _handleSubmit,
          ),
          const SizedBox(height: 24),
        ],
        if (_isPending || _isApproved) ...[
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Muat ulang status',
            variant: AppButtonVariant.outline,
            icon: Icons.refresh_rounded,
            onPressed: _fetchStatus,
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }

  Widget _buildInfoCard(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Pengajuan ini akan dikirim ke Super Admin untuk diverifikasi. Pastikan data gunung dan dokumen yang diupload valid.',
              style: TextStyle(fontSize: 13, height: 1.5, color: textSecondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            Icons.badge_outlined,
            color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
            size: 20,
          ),
          const SizedBox(width: 12),
          Text(
            'Pengajuan sebagai',
            style: TextStyle(fontSize: 14, color: textPrimary),
          ),
          const Spacer(),
          const StatusBadge(
            label: 'Admin Gunung',
            tone: BadgeTone.primary,
            compact: true,
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(color: border),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            CustomTextField(
              controller: _namaGunungController,
              label: 'Nama gunung *',
              hint: 'Contoh: Gunung Ciremai',
              prefixIcon: Icons.terrain_rounded,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama gunung wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _lokasiController,
              label: 'Lokasi *',
              hint: 'Contoh: Jawa Barat',
              prefixIcon: Icons.location_on_outlined,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Lokasi wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _deskripsiController,
              label: 'Deskripsi / keterangan',
              hint:
                  'Jelaskan alasan pengajuan atau informasi tambahan tentang pengelolaan gunung.',
              maxLines: 4,
              minLines: 3,
              textInputAction: TextInputAction.newline,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadSection(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: _isSubmitting ? null : pickFiles,
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(AppRadius.lg),
              bottom: Radius.circular(selectedFiles.isEmpty ? AppRadius.lg : 0),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(
                        isDark ? 0.18 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.upload_file_rounded,
                      color: isDark
                          ? const Color(0xFF93C5FD)
                          : AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tambah dokumen pendukung',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'PDF/JPG/PNG, maksimal 4MB per file',
                          style: TextStyle(fontSize: 12, color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.add_circle_outline_rounded,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (selectedFiles.isNotEmpty) ...[
            Divider(height: 1, color: border),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: selectedFiles.length,
              separatorBuilder: (_, __) => Divider(height: 1, color: border),
              itemBuilder: (context, index) {
                final file = selectedFiles[index];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.info.withOpacity(isDark ? 0.14 : 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.description_outlined,
                      size: 18,
                      color: AppColors.info,
                    ),
                  ),
                  title: Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    _formatSize(file.size),
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.remove_circle_outline_rounded,
                      color: AppColors.danger,
                    ),
                    onPressed: _isSubmitting
                        ? null
                        : () => setState(() => selectedFiles.removeAt(index)),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBannerPending(bool isDark) {
    final gunung = _notesValue(
      _latestRequest?['notes']?.toString(),
      'Nama Gunung',
    );
    final lokasi = _notesValue(_latestRequest?['notes']?.toString(), 'Lokasi');
    return _statusBanner(
      isDark: isDark,
      tone: BadgeTone.warning,
      icon: Icons.hourglass_top_rounded,
      title: 'Pengajuan sedang diverifikasi',
      message:
          'Kamu masih memiliki pengajuan Admin Gunung yang menunggu keputusan Super Admin.',
      footer: [gunung, lokasi].where((e) => e.isNotEmpty).join(' • '),
    );
  }

  Widget _buildStatusBannerApproved(bool isDark) {
    return _statusBanner(
      isDark: isDark,
      tone: BadgeTone.success,
      icon: Icons.verified_rounded,
      title: 'Kamu sudah menjadi Admin Gunung',
      message:
          'Pengajuan kamu telah disetujui. Silakan kelola gunung melalui dashboard web admin.',
    );
  }

  Widget _buildStatusBannerRejected(bool isDark) {
    final reason = _latestRequest?['reason']?.toString() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: _statusBanner(
        isDark: isDark,
        tone: BadgeTone.danger,
        icon: Icons.cancel_rounded,
        title: 'Pengajuan sebelumnya ditolak',
        message: reason.isNotEmpty
            ? 'Alasan: $reason'
            : 'Kamu bisa memperbaiki data dan dokumen lalu mengajukan ulang.',
      ),
    );
  }

  Widget _statusBanner({
    required bool isDark,
    required BadgeTone tone,
    required IconData icon,
    required String title,
    required String message,
    String? footer,
  }) {
    final (bg, fg) = switch (tone) {
      BadgeTone.warning => (
        AppColors.warning.withOpacity(isDark ? 0.14 : 0.1),
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
      ),
      BadgeTone.success => (
        AppColors.success.withOpacity(isDark ? 0.14 : 0.1),
        isDark ? const Color(0xFF4ADE80) : AppColors.success,
      ),
      BadgeTone.danger => (
        AppColors.danger.withOpacity(isDark ? 0.14 : 0.1),
        isDark ? const Color(0xFFF87171) : AppColors.danger,
      ),
      _ => (AppColors.infoSoft, AppColors.info),
    };
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: textSecondary,
                  ),
                ),
                if (footer != null && footer.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    footer,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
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

  Widget _buildSectionLabel(String title) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
        ),
      ),
    );
  }
}
