import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/app_keys.dart';
import 'core/routes.dart';
import 'features/notification/notification_center.dart';
import 'features/profil/theme_notifier.dart';
import 'features/tracking/tracking_service.dart';
import 'firebase_options.dart';
import 'services/session_service.dart';
import 'services/ticket_cache.dart';
import 'theme/app_theme.dart';

final ThemeNotifier themeNotifier =
    ThemeNotifier(); // Inisialisasi ThemeNotifier global

/// Handler push notification saat aplikasi di background / terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var firebaseReady = false;

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestProvider(),
    );

    firebaseReady = true;
  } on FirebaseException catch (e) {
    if (e.code != 'already-initialized') {
      debugPrint('Firebase/AppCheck init failed: $e');
    }
  } catch (e, st) {
    debugPrint('Firebase/AppCheck init failed: $e');
    debugPrint('$st');
  }

  if (firebaseReady) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  await SessionService.init();
  unawaited(TicketCache.cleanup());
  await TrackingService.instance.initialize();
  runApp(const MyApp());

  // Notifikasi disiapkan setelah UI tampil agar startup tetap cepat.
  unawaited(NotificationCenter.instance.initialize());

  // Lanjutkan sesi tracking yang masih aktif tanpa menampilkan dialog izin.
  unawaited(TrackingService.instance.resumeIfActive());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // WAJIB: Dibungkus dengan AnimatedBuilder agar MaterialApp mendengarkan perubahan tema
    return AnimatedBuilder(
      animation: themeNotifier,
      builder: (context, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'SummitGo',
          navigatorKey: appNavigatorKey,
          scaffoldMessengerKey: appScaffoldMessengerKey,

          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeNotifier.isDarkMode
              ? ThemeMode.dark
              : ThemeMode.light,

          initialRoute: '/',
          routes: AppRoutes.routes,
        );
      },
    );
  }
}
