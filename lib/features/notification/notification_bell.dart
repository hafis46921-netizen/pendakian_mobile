import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/session_service.dart';
import '../../theme/app_theme.dart';
import '../auth/login_page.dart';
import 'notification_center.dart';
import 'notification_page.dart';

/// Lonceng notifikasi dengan badge jumlah yang belum dibaca.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, this.size = 44});

  final double size;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationCenter.instance.refreshUnread();
      NotificationCenter.instance.openPendingIfAny();
    });
  }

  Future<void> _open() async {
    final hasSession = await SessionService.hasSession();
    if (!mounted) return;

    if (!hasSession) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationPage()),
    );
    NotificationCenter.instance.refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final iconColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;

    return ListenableBuilder(
      listenable: NotificationCenter.instance,
      builder: (context, _) {
        final unread = NotificationCenter.instance.unreadCount;

        return Semantics(
          button: true,
          label: unread > 0 ? 'Notifikasi, $unread belum dibaca' : 'Notifikasi',
          child: InkWell(
            onTap: _open,
            borderRadius: AppRadius.mdRadius,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: AppRadius.mdRadius,
                border: Border.all(color: border),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Icon(LucideIcons.bell, size: 20, color: iconColor),
                  if (unread > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        constraints: const BoxConstraints(minWidth: 16),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: surface, width: 1.5),
                        ),
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
