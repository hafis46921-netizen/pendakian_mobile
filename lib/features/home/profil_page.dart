import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/profile_service.dart';
import '../../services/session_service.dart';
import '../../services/ticket_cache.dart';
import '../../theme/app_theme.dart';
import '../../utils/image_helper.dart';
import '../notification/notification_center.dart';
import '../profil/edit_profile_page.dart';
import '../profil/kebijakan_privasi_page.dart';
import '../profil/tema_page.dart';
import '../profil/tentang_aplikasi_page.dart';
import '../profil/ubah_kata_sandi_page.dart';
import '../tracking/tracking_service.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String name = "";
  String email = "";
  String? fotoUrl;
  bool isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    ProfileService.revision.addListener(_onProfileRevision);
    getUser();
  }

  @override
  void dispose() {
    ProfileService.revision.removeListener(_onProfileRevision);
    super.dispose();
  }

  void _onProfileRevision() {
    if (mounted) _fillFromPrefs();
  }

  Future<void> getUser() async {
    final hasSession = await SessionService.hasSession();
    if (!mounted) return;

    if (!hasSession) {
      setState(() {
        isLoggedIn = false;
      });
      return;
    }

    setState(() {
      isLoggedIn = true;
    });
    await _fillFromPrefs();

    // Ambil data terbaru dari server (telepon, alamat, foto) lalu perbarui UI.
    final synced = await ProfileService.syncFromServer();
    if (synced && mounted) {
      await _fillFromPrefs();
    }
  }

  Future<void> _fillFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      name = prefs.getString('name') ?? "Pendaki";
      email = prefs.getString('email') ?? "pendaki@email.com";
      fotoUrl = prefs.getString('foto');
    });
  }

  Future<void> _refresh() async {
    await ProfileService.syncFromServer();
    if (mounted) await _fillFromPrefs();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;

    if (!isLoggedIn) {
      return Scaffold(backgroundColor: bg, body: _buildLoggedOutState(isDark));
    }

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              12,
              AppSpacing.page,
              120,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(isDark),
                const SizedBox(height: 20),
                _buildProfileCard(isDark),
                const SizedBox(height: 24),
                _buildSectionTitle('Pengaturan Akun', isDark),
                const SizedBox(height: 10),
                _buildMenuGroup(isDark, [
                  _MenuItemData(
                    title: 'Ubah Profil',
                    icon: Icons.person_outline_rounded,
                    onTap: () async {
                      final bool? isUpdated = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const EditProfilePage(),
                        ),
                      );
                      if (isUpdated == true) {
                        getUser();
                      }
                    },
                  ),
                  _MenuItemData(
                    title: 'Kata Sandi',
                    icon: Icons.lock_outline_rounded,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const UbahKataSandiPage(),
                        ),
                      );
                    },
                  ),
                ]),
                const SizedBox(height: 24),
                _buildSectionTitle('Seputar Aplikasi', isDark),
                const SizedBox(height: 10),
                _buildMenuGroup(isDark, [
                  _MenuItemData(
                    title: 'Tentang Aplikasi',
                    icon: Icons.info_outline_rounded,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const TentangAplikasiPage(),
                        ),
                      );
                    },
                  ),
                  _MenuItemData(
                    title: 'Kebijakan Privasi',
                    icon: Icons.privacy_tip_outlined,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const KebijakanPrivasiPage(),
                        ),
                      );
                    },
                  ),
                  _MenuItemData(
                    title: 'Tema',
                    icon: Icons.palette_outlined,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const TemaPage(),
                        ),
                      );
                    },
                  ),
                ]),
                const SizedBox(height: 24),
                _buildLogoutButton(isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.border,
            ),
          ),
          child: Image.asset(
            'assets/images/logosummitgo.png',
            fit: BoxFit.contain,
            errorBuilder: (context, e, s) => Icon(
              Icons.terrain_rounded,
              color: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Profil',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              Text(
                'Kelola akun dan preferensi kamu',
                style: TextStyle(fontSize: 13, color: textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProfileCard(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final primary = isDark ? const Color(0xFF5EA2E0) : AppColors.primary;

    final hasPhoto = fotoUrl != null && fotoUrl!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.xlRadius,
        border: Border.all(color: border),
        boxShadow: isDark ? null : AppShadows.soft(Colors.black),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: primary.withValues(alpha: 0.2),
                width: 2,
              ),
            ),
            child: CircleAvatar(
              radius: 32,
              backgroundColor: isDark
                  ? AppColors.darkSurfaceMuted
                  : AppColors.fieldFill,
              backgroundImage: hasPhoto ? resolveImageProvider(fotoUrl) : null,
              child: !hasPhoto
                  ? Icon(Icons.person_rounded, size: 34, color: primary)
                  : null,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: textSecondary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.success.withValues(alpha: 0.15)
                        : AppColors.successSoft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: isDark
                            ? const Color(0xFF4ADE80)
                            : AppColors.success,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Akun aktif',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFF4ADE80)
                              : AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildMenuGroup(bool isDark, List<_MenuItemData> items) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final divider = isDark ? AppColors.darkBorder : AppColors.border;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(color: border),
        boxShadow: isDark ? null : AppShadows.soft(Colors.black),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            _buildMenuItem(items[i], isDark),
            if (i != items.length - 1)
              Divider(height: 1, indent: 56, endIndent: 16, color: divider),
          ],
        ],
      ),
    );
  }

  Widget _buildMenuItem(_MenuItemData item, bool isDark) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final primary = isDark ? const Color(0xFF5EA2E0) : AppColors.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: AppRadius.lgRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.14 : 0.08),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(item.icon, size: 20, color: primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton(bool isDark) {
    final danger = isDark ? const Color(0xFFF87171) : AppColors.danger;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () async {
          if (TrackingService.instance.isTracking) {
            await TrackingService.instance.stopTracking();
          }
          await NotificationCenter.instance.unregisterDevice();
          await SessionService.clear();
          await TicketCache.cleanup();
          if (!mounted) return;
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/login',
            (route) => false,
          );
        },
        icon: Icon(Icons.logout_rounded, size: 18, color: danger),
        label: Text(
          'Keluar Akun',
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: danger,
          ),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          backgroundColor: isDark
              ? AppColors.danger.withValues(alpha: 0.08)
              : AppColors.dangerSoft.withValues(alpha: 0.4),
          side: BorderSide(color: danger.withValues(alpha: 0.25)),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.mdRadius),
        ),
      ),
    );
  }

  Widget _buildLoggedOutState(bool isDark) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final primary = isDark ? const Color(0xFF5EA2E0) : AppColors.primary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.lock_outline_rounded, size: 42, color: primary),
            ),
            const SizedBox(height: 20),
            Text(
              'Kamu belum login',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Silakan login untuk melihat profil dan mengelola akunmu.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: textSecondary, height: 1.5),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  await Navigator.pushNamed(context, '/login');
                  getUser();
                },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: primary,
                  foregroundColor: isDark
                      ? const Color(0xFF082033)
                      : Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.mdRadius,
                  ),
                ),
                child: const Text(
                  'Login Sekarang',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuItemData {
  const _MenuItemData({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;
}
