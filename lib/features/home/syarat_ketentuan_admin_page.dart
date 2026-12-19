import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_button.dart';

/// Halaman persetujuan syarat & ketentuan sebelum mengirim pengajuan
/// Admin Gunung. Mengembalikan `true` lewat Navigator.pop jika user setuju.
class SyaratKetentuanAdminPage extends StatefulWidget {
  const SyaratKetentuanAdminPage({super.key});

  @override
  State<SyaratKetentuanAdminPage> createState() =>
      _SyaratKetentuanAdminPageState();
}

class _SyaratKetentuanAdminPageState extends State<SyaratKetentuanAdminPage> {
  bool _isAgreed = false;

  static const List<String> _syarat = [
    'Pemohon adalah pengelola atau perwakilan resmi gunung yang diajukan.',
    'Data gunung (nama, lokasi, deskripsi) yang dikirim benar dan dapat dipertanggungjawabkan.',
    'Dokumen pendukung yang diunggah valid, masih berlaku, dan bukan dokumen palsu.',
    'Pengajuan akan diverifikasi oleh Super Admin dan keputusannya bersifat final.',
    'Pemohon bersedia mengelola data gunung, basecamp, dan kuota sesuai ketentuan platform.',
    'Pemohon tidak menyalahgunakan akses admin untuk kepentingan di luar pengelolaan gunung.',
    'Platform berhak menolak atau mencabut akses admin jika terjadi pelanggaran.',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(title: const Text('Syarat & ketentuan admin')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Baca dan setujui ketentuan berikut sebelum mengirim pengajuan Admin Gunung.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: AppRadius.lgRadius,
                    border: Border.all(color: border),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(_syarat.length, (index) {
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == _syarat.length - 1 ? 0 : 14,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 
                                    isDark ? 0.18 : 0.08,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? const Color(0xFF93C5FD)
                                        : AppColors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _syarat[index],
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.55,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: isDark ? 0.12 : 0.08),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: isDark ? 0.35 : 0.25),
                  ),
                  borderRadius: AppRadius.mdRadius,
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: _isAgreed,
                      onChanged: (value) {
                        setState(() {
                          _isAgreed = value ?? false;
                        });
                      },
                    ),
                    Expanded(
                      child: Text(
                        'Saya menyetujui seluruh syarat dan ketentuan pengajuan Admin Gunung.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Setujui & kirim pengajuan',
                onPressed: _isAgreed
                    ? () => Navigator.pop(context, true)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
