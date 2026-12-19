import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';

import '../../api_config.dart';
import '../../theme/app_theme.dart';
import '../../utils/image_helper.dart';
import '../../widgets/section_header.dart';
import '../../widgets/status_badge.dart';
import 'registrasi_tiket_page.dart';

class PencarianBasecampPage extends StatelessWidget {
  final Map<String, dynamic> gunung;

  const PencarianBasecampPage({super.key, required this.gunung});

  Future<List<dynamic>> fetchBasecampsByGunung(int gunungId) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              "${ApiConfig.baseUrl}/user/basecamps?gunung_id=$gunungId",
            ),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        debugPrint("BASECAMP RESPONSE: ${response.body}");
        final decodedData = jsonDecode(response.body);
        return decodedData['data']['data'] ?? [];
      }
    } catch (e) {
      debugPrint("Koneksi API Basecamp Gagal: $e");
    }

    return [];
  }

  String _formatHarga(dynamic raw) {
    final harga = double.tryParse(raw.toString())?.toInt() ?? 0;
    final value = harga > 0 ? harga : 25000;
    final formatted = value.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $formatted';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gunungId = gunung['id'] ?? 0;
    final fotoGunung = gunung['foto_utama'] ?? '';
    final namaGunung = gunung['nama']?.toString() ?? 'Gunung';
    final deskripsi =
        gunung['deskripsi']?.toString() ??
        'Belum ada deskripsi untuk gunung ini.';

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              children: [
                SizedBox(
                  height: 260,
                  width: double.infinity,
                  child: AppNetworkImage(raw: fotoGunung, fit: BoxFit.cover),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.15),
                          Colors.black.withValues(alpha: 0.05),
                          Colors.black.withValues(alpha: 0.45),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: MediaQuery.of(context).padding.top + 8,
                  left: 16,
                  child: _CircleIconButton(
                    icon: LucideIcons.arrowLeft,
                    onTap: () => Navigator.pop(context),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 24,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        namaGunung,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Pilih basecamp resmi untuk memulai pendaftaran',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _InfoCard(
                    isDark: isDark,
                    title: 'Tentang gunung',
                    child: Text(
                      deskripsi,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.6,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const SectionHeader(
                    title: 'Pilih jalur basecamp',
                    subtitle: 'Basecamp resmi yang tersedia untuk pendakian',
                  ),
                  const SizedBox(height: 14),
                  FutureBuilder<List<dynamic>>(
                    future: fetchBasecampsByGunung(gunungId),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: isDark
                                  ? const Color(0xFF5EA2E0)
                                  : AppColors.primary,
                            ),
                          ),
                        );
                      }

                      final jalurBasecamp = snapshot.data ?? [];
                      debugPrint("DATA BASECAMP: $jalurBasecamp");

                      if (jalurBasecamp.isEmpty) {
                        return _EmptyState(isDark: isDark);
                      }

                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: jalurBasecamp.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final basecamp = jalurBasecamp[index];
                          final harga = _formatHarga(
                            basecamp['harga_tiket'] ?? 0,
                          );
                          final imagePath =
                              (basecamp['foto_utama']?.toString().isNotEmpty ??
                                  false)
                              ? basecamp['foto_utama']
                              : '';

                          return _BasecampCard(
                            isDark: isDark,
                            namaBasecamp:
                                "Basecamp ${basecamp['nama'] ?? 'Unknown'}",
                            harga: harga,
                            imagePath: imagePath,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => RegistrasiTiketPage(
                                    gunungData: {
                                      "basecamp_id": basecamp['id'] ?? 0,
                                      "basecamp_nama":
                                          "Basecamp ${basecamp['nama'] ?? 'Unknown'}",
                                      "nama": namaGunung,
                                      "tarif_weekday": harga,
                                      "tarif_weekend": harga,
                                      "image": imagePath,
                                    },
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.isDark,
    required this.title,
    required this.child,
  });

  final bool isDark;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
        boxShadow: isDark ? null : AppShadows.soft(Colors.black),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.mountain,
                size: 18,
                color: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _BasecampCard extends StatelessWidget {
  const _BasecampCard({
    required this.isDark,
    required this.namaBasecamp,
    required this.harga,
    required this.imagePath,
    required this.onTap,
  });

  final bool isDark;
  final String namaBasecamp;
  final String harga;
  final dynamic imagePath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? AppColors.darkSurface : AppColors.surface,
      borderRadius: AppRadius.lgRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgRadius,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgRadius,
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.border,
            ),
            boxShadow: isDark ? null : AppShadows.soft(Colors.black),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.lg),
                ),
                child: SizedBox(
                  height: 148,
                  width: double.infinity,
                  child: AppNetworkImage(raw: imagePath, fit: BoxFit.cover),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            namaBasecamp,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        StatusBadge(
                          label: harga,
                          tone: BadgeTone.primary,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          LucideIcons.ticket,
                          size: 16,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Tarif masuk per orang',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Icon(
            LucideIcons.mapPinOff,
            size: 28,
            color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            'Belum ada jalur basecamp resmi tersedia.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
