import 'package:flutter/material.dart';
import '../features/home/main_navigator.dart';
//import '../features/home/home_page.dart';
import '../features/auth/login_page.dart';
import '../features/auth/register_page.dart';
import '../features/home/daftar_gunung_page.dart';
import '../features/auth/splash_screen.dart';
import '../features/notification/notification_page.dart';
import '../features/ticket/invoice_pembayaran_page.dart';
import '../features/home/history_page.dart';
import '../features/auth/forgot_password_page.dart';
import '../features/ticket/sewa_peralatan_page.dart';
import '../features/chatbot/chatbot_page.dart';

class AppRoutes {
  static Map<String, WidgetBuilder> routes = {
    '/': (context) => const SplashScreen(),
    '/main': (context) => MainNavigation(),
    '/login': (context) => LoginPage(),
    '/register': (context) => RegisterPage(),
    '/ticket': (context) => DaftarGunungPage(),
    '/invoice_pembayaran': (context) => const InvoicePembayaranPage(),
    '/history': (context) => const HistoryPage(),
    '/forgot_password': (context) => const ForgotPasswordPage(),
    '/main-history': (context) => const MainNavigation(initialIndex: 1),
    '/sewa_peralatan': (context) {
      // 1. Tangkap argumen yang dikirim dari halaman sebelumnya
      final args =
          ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
      // 2. Lempar data tersebut ke dalam parameter SewaPeralatanPage
      return SewaPeralatanPage(dataTiket: args ?? {});
    },
    '/chatbot': (context) => const ChatbotPage(),
    '/notifications': (context) => const NotificationPage(),
  };
}
