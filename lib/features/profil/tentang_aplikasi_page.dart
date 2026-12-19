import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TentangAplikasiPage extends StatelessWidget {
  const TentangAplikasiPage({super.key});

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
          'Tentang aplikasi',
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
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          children: [
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: border),
                boxShadow: isDark ? null : AppShadows.soft(Colors.black),
              ),
              child: Image.asset(
                'assets/images/logosummitgo.png',
                height: 88,
                errorBuilder: (c, e, s) => Icon(
                  Icons.terrain_rounded,
                  size: 72,
                  color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'SummitGo App',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Versi 1.0.0 (Production)',
              style: TextStyle(
                color: textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 28),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: AppRadius.lgRadius,
                border: Border.all(color: border),
              ),
              child: Text(
                'SummitGo adalah platform booking online tiket pendakian gunung yang memudahkan pendaki melakukan registrasi basecamp, pengelolaan izin administrasi, dan pembayaran digital secara aman dan efisien.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: textSecondary,
                  height: 1.7,
                ),
              ),
            ),
            const Spacer(),
            Text(
              '© 2026 SummitGo Indonesia. All Rights Reserved.',
              style: TextStyle(
                color: textSecondary.withValues(alpha: 0.8),
                fontSize: 12,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
