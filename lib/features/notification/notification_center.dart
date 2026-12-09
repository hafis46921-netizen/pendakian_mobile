import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/app_keys.dart';
import '../../services/session_service.dart';
import '../../utils/app_log.dart';
import 'notification_service.dart';

/// Pusat status notifikasi aplikasi:
/// - jumlah unread untuk badge lonceng,
/// - pendaftaran token FCM,
/// - penampilan push saat aplikasi dibuka,
/// - navigasi saat notifikasi di-tap.
class NotificationCenter extends ChangeNotifier with WidgetsBindingObserver {
  NotificationCenter._();

  static final NotificationCenter instance = NotificationCenter._();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'summitgo_default',
    'Notifikasi SummitGo',
    description: 'Informasi tiket, pembayaran, dan pengumuman pendakian.',
    importance: Importance.high,
  );

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  int _unreadCount = 0;
  bool _initialized = false;
  bool _pendingOpen = false;
  String? _fcmToken;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;
  StreamSubscription<String>? _tokenRefreshSub;

  int get unreadCount => _unreadCount;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    WidgetsBinding.instance.addObserver(this);

    if (!NotificationService.isSupported) {
      await refreshUnread();
      return;
    }

    try {
      await _initLocalNotifications();
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      _onMessageSub = FirebaseMessaging.onMessage.listen(_handleForeground);
      _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((_) {
        _openNotificationsPage();
      });

      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((
        token,
      ) async {
        _fcmToken = token;
        await _registerToken(token);
      });

      final initialMessage = await FirebaseMessaging.instance
          .getInitialMessage();
      if (initialMessage != null) {
        _pendingOpen = true;
      }
    } catch (e) {
      AppLog.e('Inisialisasi notifikasi gagal', e);
    }

    await refreshUnread();
    unawaited(syncDeviceToken());
  }

  Future<void> _initLocalNotifications() async {
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/launcher_icon'),
      iOS: DarwinInitializationSettings(),
    );

    await _local.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (response) {
        _openNotificationsPage();
      },
    );

    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
  }

  Future<void> _handleForeground(RemoteMessage message) async {
    unawaited(refreshUnread());

    final notification = message.notification;
    final title =
        notification?.title ?? '${message.data['title'] ?? 'Notifikasi'}';
    final body = notification?.body ?? '${message.data['message'] ?? ''}';

    if (body.isEmpty && title.isEmpty) return;

    try {
      await _local.show(
        id: message.hashCode,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/launcher_icon',
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        payload: message.data['type'],
      );
    } catch (e) {
      AppLog.w('Gagal menampilkan notifikasi foreground: $e');
    }
  }

  Future<void> refreshUnread() async {
    if (!await SessionService.hasSession()) {
      _setUnread(0);
      return;
    }

    try {
      final count = await NotificationService.unreadCount();
      _setUnread(count);
    } catch (e) {
      AppLog.w('Gagal mengambil jumlah notifikasi: $e');
    }
  }

  void _setUnread(int value) {
    if (_unreadCount == value) return;
    _unreadCount = value;
    notifyListeners();
  }

  /// Dipanggil setelah login agar token device terhubung ke akun.
  Future<void> syncDeviceToken() async {
    if (!NotificationService.isSupported) return;
    if (!await SessionService.hasSession()) return;

    try {
      _fcmToken = await FirebaseMessaging.instance.getToken();
      if (_fcmToken != null) {
        await _registerToken(_fcmToken!);
      }
    } catch (e) {
      AppLog.w('Gagal sinkron token FCM: $e');
    }
  }

  Future<void> _registerToken(String token) async {
    if (!await SessionService.hasSession()) return;

    try {
      await NotificationService.registerDevice(token, _platformName);
    } catch (e) {
      AppLog.w('Gagal mendaftarkan token FCM: $e');
    }
  }

  /// Dipanggil sebelum sesi dihapus saat logout.
  Future<void> unregisterDevice() async {
    if (!NotificationService.isSupported) return;

    try {
      final token = _fcmToken ?? await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await NotificationService.unregisterDevice(token, _platformName);
      }
      await FirebaseMessaging.instance.deleteToken();
      _fcmToken = null;
    } catch (e) {
      AppLog.w('Gagal melepas token FCM: $e');
    }

    _setUnread(0);
  }

  String get _platformName {
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'other';
  }

  void _openNotificationsPage() {
    final navigator = appNavigatorKey.currentState;
    if (navigator == null) {
      _pendingOpen = true;
      return;
    }
    navigator.pushNamed('/notifications');
  }

  /// Dipanggil widget lonceng setelah halaman utama siap.
  void openPendingIfAny() {
    if (!_pendingOpen) return;
    _pendingOpen = false;
    _openNotificationsPage();
  }

  void markLocallyRead() {
    if (_unreadCount > 0) {
      _setUnread(_unreadCount - 1);
    }
  }

  void markAllLocallyRead() {
    _setUnread(0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refreshUnread());
      unawaited(syncDeviceToken());
    }
  }

  @override
  void dispose() {
    _onMessageSub?.cancel();
    _onOpenedSub?.cancel();
    _tokenRefreshSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
