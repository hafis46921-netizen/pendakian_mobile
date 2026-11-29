import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class KebijakanPrivasiPage extends StatelessWidget {
  const KebijakanPrivasiPage({super.key});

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
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Kebijakan privasi',
          style: TextStyle(
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kebijakan privasi pengguna',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: AppRadius.lgRadius,
                border: Border.all(color: border),
              ),
              child: Text(
                "Kami di SummitGo berkomitmen untuk melindungi seluruh informasi pribadi serta data privasi yang Anda berikan saat melakukan registrasi akun atau pendaftaran data diri pendaki.\n\n"
                "1. Pengumpulan Data: Kami mengumpulkan data nama, nomor identitas (KTP/SIM), serta nomor telepon untuk keperluan validasi manifest keselamatan di basecamp pendakian resmi.\n\n"
                "2. Penggunaan Data: Data Anda dilindungi dan hanya akan dibagikan kepada pihak pengelola pengawasan taman nasional atau kepolisian jika terjadi kondisi darurat (SAR) di gunung terkait.\n\n"
                "Kami tidak akan pernah menjual atau menyalahgunakan data pribadi Anda kepada pihak ketiga untuk kepentingan eksternal komersial.",
                style: TextStyle(
                  fontSize: 14,
                  color: textSecondary,
                  height: 1.7,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
