import 'package:flutter/services.dart';

import '../utils/app_log.dart';

/// Mencegah screenshot / screen recording pada layar sensitif
/// (e-ticket QR dan struk) memakai FLAG_SECURE di Android.
///
/// Menggunakan ref-count agar aman saat bottom sheet dan halaman
/// bertumpuk. Di iOS method ini no-op (belum ada padanan FLAG_SECURE).
class SecureScreen {
  SecureScreen._();

  static const MethodChannel _channel = MethodChannel('summitgo/secure_screen');
  static int _active = 0;

  static Future<void> enable() async {
    _active++;
    if (_active != 1) return;
    try {
      await _channel.invokeMethod('enable');
    } catch (e) {
      AppLog.w('SecureScreen enable tidak tersedia: $e');
    }
  }

  static Future<void> disable() async {
    if (_active == 0) return;
    _active--;
    if (_active != 0) return;
    try {
      await _channel.invokeMethod('disable');
    } catch (e) {
      AppLog.w('SecureScreen disable tidak tersedia: $e');
    }
  }
}
