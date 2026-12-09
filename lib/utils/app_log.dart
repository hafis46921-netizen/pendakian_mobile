import 'package:flutter/foundation.dart';

/// Logger sederhana yang hanya menulis di mode debug.
///
/// Jangan pernah mengirim token, password, atau body response mentah ke sini.
class AppLog {
  AppLog._();

  static void d(String message) {
    if (kDebugMode) debugPrint(message);
  }

  static void w(String message) {
    if (kDebugMode) debugPrint('WARN: $message');
  }

  static void e(String message, [Object? error, StackTrace? stackTrace]) {
    if (!kDebugMode) return;
    debugPrint('ERROR: $message');
    if (error != null) debugPrint('$error');
    if (stackTrace != null) debugPrint('$stackTrace');
  }
}
