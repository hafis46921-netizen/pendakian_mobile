import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/status_badge.dart';

class RiwayatPendakianPage extends StatelessWidget {
  const RiwayatPendakianPage({super.key});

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

    final List<Map<String, dynamic>> listRiwayat = [
      {
        "gunung": "Gunung Ciremai",
        "jalur": "Sadarehe",
        "tanggal": "11-11-2025",
        "status": "Selesai",
      },
      {
        "gunung": "Gunung Prau",
        "jalur": "Patakbanteng",
        "tanggal": "24-01-2026",
        "status": "Selesai",
      },
      {
        "gunung": "Gunung Gede",
        "jalur": "Cibodas",
        "tanggal": "18-05-2026",
        "status": "Pending",
      },
    ];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Riwayat pendakian',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textPrimary,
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
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        itemCount: listRiwayat.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = listRiwayat[index];
          final status = item['status']?.toString() ?? '';
          final tone = _statusTone(status);

          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: AppRadius.lgRadius,
              border: Border.all(color: border),
              boxShadow: isDark ? null : AppShadows.soft(Colors.black),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.terrain_rounded,
                    color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item['gunung']?.toString() ?? '-',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(label: status, tone: tone, compact: true),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _InfoRow(
                        icon: Icons.route_outlined,
                        label: 'Jalur ${item['jalur'] ?? '-'}',
                        color: textSecondary,
                      ),
                      const SizedBox(height: 4),
                      _InfoRow(
                        icon: Icons.calendar_today_outlined,
                        label: item['tanggal']?.toString() ?? '-',
                        color: textSecondary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  BadgeTone _statusTone(String status) {
    switch (status.toLowerCase()) {
      case 'selesai':
        return BadgeTone.success;
      case 'pending':
        return BadgeTone.warning;
      case 'dibatalkan':
        return BadgeTone.danger;
      default:
        return BadgeTone.neutral;
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, height: 1.4, color: color),
          ),
        ),
      ],
    );
  }
}
