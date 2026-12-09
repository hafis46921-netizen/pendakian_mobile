import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/session_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../auth/login_page.dart';
import 'notification_center.dart';
import 'notification_model.dart';
import 'notification_service.dart';

class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  final ScrollController _scrollController = ScrollController();

  final List<AppNotification> _items = [];
  bool _isLoggedIn = true;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _error;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _init();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final hasSession = await SessionService.hasSession();
    if (!mounted) return;

    if (!hasSession) {
      setState(() {
        _isLoggedIn = false;
        _isLoading = false;
      });
      return;
    }

    await _load(refresh: true);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _load({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _isLoading = true;
        _isLoadingMore = false;
        _error = null;
        _page = 1;
      });
    }

    try {
      final result = await NotificationService.fetch(page: _page);
      if (!mounted) return;

      setState(() {
        if (refresh) _items.clear();
        _items.addAll(result.items);
        _hasMore = result.hasMore;
        _isLoading = false;
        _isLoadingMore = false;
      });

      NotificationCenter.instance.refreshUnread();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!refresh && _page > 1) _page--;
        _isLoading = false;
        _isLoadingMore = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore || _isLoading) return;

    setState(() {
      _isLoadingMore = true;
      _page++;
    });

    await _load();
  }

  Future<void> _markAllRead() async {
    if (_items.every((item) => item.isRead)) return;

    try {
      await NotificationService.markAllRead();
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _items.length; i++) {
          _items[i] = _items[i].copyWith(readAt: DateTime.now());
        }
      });
      NotificationCenter.instance.markAllLocallyRead();
      if (!mounted) return;
      AppSnackbar.success(context, 'Semua notifikasi ditandai dibaca');
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, 'Gagal menandai notifikasi: $e');
    }
  }

  Future<void> _clearAll() async {
    if (_items.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus semua notifikasi?'),
        content: const Text(
          'Seluruh riwayat notifikasi akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await NotificationService.clearAll();
      if (!mounted) return;
      setState(() {
        _items.clear();
        _hasMore = false;
      });
      NotificationCenter.instance.markAllLocallyRead();
      if (!mounted) return;
      AppSnackbar.success(context, 'Semua notifikasi dihapus');
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, 'Gagal menghapus notifikasi: $e');
    }
  }

  Future<void> _openItem(AppNotification item) async {
    if (!item.isRead) {
      try {
        await NotificationService.markRead(item.id);
        final index = _items.indexWhere((e) => e.id == item.id);
        if (index >= 0) {
          setState(() {
            _items[index] = _items[index].copyWith(readAt: DateTime.now());
          });
        }
        NotificationCenter.instance.markLocallyRead();
      } catch (_) {
        // Tetap buka detail walau penandaan gagal.
      }
    }

    if (!mounted) return;

    if (item.bookingId != null) {
      Navigator.pushNamed(context, '/main-history');
      return;
    }

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.title),
        content: Text(item.message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteItem(AppNotification item, int index) async {
    setState(() => _items.removeAt(index));

    try {
      await NotificationService.delete(item.id);
      if (!item.isRead) {
        NotificationCenter.instance.markLocallyRead();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _items.insert(index, item));
      AppSnackbar.error(context, 'Gagal menghapus notifikasi: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? AppColors.darkBackground : AppColors.background;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Notifikasi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Tandai semua dibaca',
            onPressed: _items.isEmpty ? null : _markAllRead,
            icon: Icon(LucideIcons.checkCheck, color: textPrimary, size: 20),
          ),
          IconButton(
            tooltip: 'Hapus semua',
            onPressed: _items.isEmpty ? null : _clearAll,
            icon: Icon(LucideIcons.trash2, color: textPrimary, size: 20),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: !_isLoggedIn
          ? _buildLoginPrompt(isDark, textPrimary)
          : RefreshIndicator(
              onRefresh: () => _load(refresh: true),
              child: _buildBody(isDark, textPrimary),
            ),
    );
  }

  Widget _buildLoginPrompt(bool isDark, Color textPrimary) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.bellOff,
              size: 56,
              color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Masuk untuk melihat notifikasi',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginPage()),
                );
              },
              child: const Text('Masuk'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(bool isDark, Color textPrimary) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.cloudOff,
                    size: 48,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.textMuted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton(
                    onPressed: () => _load(refresh: true),
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (_items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.bellOff,
                    size: 56,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.textMuted,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Belum ada notifikasi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Info tiket, pembayaran, dan pengumuman akan muncul di sini.',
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
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.page,
        AppSpacing.md,
        AppSpacing.page,
        AppSpacing.xxl,
      ),
      itemCount: _items.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (context, index) {
        if (index >= _items.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final item = _items[index];
        return Dismissible(
          key: ValueKey(item.id),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.danger,
              borderRadius: AppRadius.mdRadius,
            ),
            child: const Icon(LucideIcons.trash2, color: Colors.white),
          ),
          onDismissed: (_) => _deleteItem(item, index),
          child: _NotificationTile(
            item: item,
            isDark: isDark,
            onTap: () => _openItem(item),
          ),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  final AppNotification item;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final titleColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final bodyColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final accent = _accentColor(item.type);

    return Material(
      color: surface,
      borderRadius: AppRadius.mdRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdRadius,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdRadius,
            border: Border.all(
              color: item.isRead
                  ? border
                  : accent.withValues(alpha: isDark ? 0.5 : 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: AppRadius.smRadius,
                ),
                child: Icon(_iconFor(item.type), size: 20, color: accent),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: item.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w800,
                              color: titleColor,
                            ),
                          ),
                        ),
                        if (!item.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.message,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: bodyColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _relativeTime(item.createdAt),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.textMuted,
                      ),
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

  IconData _iconFor(String type) {
    switch (type) {
      case 'booking':
        return LucideIcons.calendarCheck;
      case 'payment':
        return LucideIcons.creditCard;
      case 'checkin':
        return LucideIcons.logIn;
      case 'checkout':
        return LucideIcons.logOut;
      case 'admin_request':
        return LucideIcons.userCheck;
      case 'broadcast':
        return LucideIcons.megaphone;
      default:
        return LucideIcons.bell;
    }
  }

  Color _accentColor(String type) {
    switch (type) {
      case 'payment':
        return AppColors.success;
      case 'checkin':
        return AppColors.info;
      case 'checkout':
        return AppColors.primary;
      case 'admin_request':
        return AppColors.accent;
      case 'broadcast':
        return AppColors.primarySoft;
      default:
        return AppColors.primary;
    }
  }

  String _relativeTime(DateTime? time) {
    if (time == null) return '';

    final local = time.toLocal();
    final diff = DateTime.now().difference(local);

    if (diff.inSeconds < 60) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}
