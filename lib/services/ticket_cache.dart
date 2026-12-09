import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../utils/app_log.dart';

/// Membersihkan file tiket PDF yang pernah diunduh ke cache aplikasi.
///
/// File ini berisi data pribadi + QR, jadi tidak perlu disimpan permanen.
class TicketCache {
  TicketCache._();

  static Future<void> cleanup() async {
    try {
      final dir = await getTemporaryDirectory();
      if (!await dir.exists()) return;

      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? entity.path
            : entity.uri.pathSegments.last;
        if (name.startsWith('ticket_') && name.endsWith('.pdf')) {
          try {
            await entity.delete();
          } catch (_) {
            // File mungkin sedang dibuka PDF viewer; lewati.
          }
        }
      }
    } catch (e) {
      AppLog.w('Gagal membersihkan cache tiket: $e');
    }
  }

  static Future<void> deleteTicket(int bookingId) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/ticket_$bookingId.pdf');
      if (await file.exists()) await file.delete();
    } catch (e) {
      AppLog.w('Gagal menghapus file tiket: $e');
    }
  }
}
