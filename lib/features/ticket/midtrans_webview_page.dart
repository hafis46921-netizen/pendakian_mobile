import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../theme/app_theme.dart';
import '../../utils/app_log.dart';

/// Halaman pembayaran Midtrans yang dibuka di dalam aplikasi (WebView).
///
/// Setelah pembayaran terdeteksi berhasil (lewat URL redirect Midtrans atau
/// pengecekan status ke server), halaman menampilkan konfirmasi, menunggu
/// beberapa detik, lalu otomatis kembali ke halaman sebelumnya dengan hasil
/// `true`. Jika pengguna menutup lebih awal, hasilnya `false`.
class MidtransWebviewPage extends StatefulWidget {
  const MidtransWebviewPage({
    super.key,
    required this.url,
    required this.checkPaid,
    this.successDelay = const Duration(seconds: 3),
    this.pollInterval = const Duration(seconds: 3),
  });

  /// URL halaman pembayaran Midtrans (redirect_url / Snap).
  final String url;

  /// Mengecek status pembayaran ke server. Mengembalikan `true` jika lunas.
  final Future<bool> Function() checkPaid;

  /// Lama tampilan "pembayaran berhasil" sebelum kembali otomatis.
  final Duration successDelay;

  /// Interval polling status pembayaran selama WebView terbuka.
  final Duration pollInterval;

  @override
  State<MidtransWebviewPage> createState() => _MidtransWebviewPageState();
}

class _MidtransWebviewPageState extends State<MidtransWebviewPage> {
  late final WebViewController _controller;

  Timer? _pollTimer;
  Timer? _countdownTimer;

  bool _checkingPaid = false;
  bool _successDetected = false;
  bool _finishing = false;
  int _secondsLeft = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            if (_isSuccessUrl(url)) _verifyPaid();
          },
          onPageFinished: (url) {
            if (_isSuccessUrl(url)) _verifyPaid();
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            final scheme = uri?.scheme.toLowerCase();
            // Biarkan skema pembayaran non-web (bank/e-wallet) dibuka oleh
            // aplikasi eksternal yang sesuai.
            if (scheme != null &&
                scheme.isNotEmpty &&
                scheme != 'http' &&
                scheme != 'https' &&
                scheme != 'about') {
              launchUrl(uri!, mode: LaunchMode.externalApplication);
              return NavigationDecision.prevent;
            }
            if (_isSuccessUrl(request.url)) _verifyPaid();
            return NavigationDecision.navigate;
          },
          onWebResourceError: (error) {
            AppLog.w('WebView error: ${error.description}');
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));

    _pollTimer = Timer.periodic(widget.pollInterval, (_) => _verifyPaid());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  /// Deteksi cepat dari URL redirect Midtrans (status_code=200 /
  /// transaction_status=settlement|capture). Tetap diverifikasi ke server.
  bool _isSuccessUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    final query = uri.queryParameters;
    if (query['status_code'] == '200') return true;
    final txStatus = (query['transaction_status'] ?? '').toLowerCase();
    if (txStatus == 'settlement' ||
        txStatus == 'capture' ||
        txStatus == 'success') {
      return true;
    }
    return false;
  }

  Future<void> _verifyPaid() async {
    if (_checkingPaid || _successDetected || _finishing) return;
    _checkingPaid = true;
    bool paid = false;
    try {
      paid = await widget.checkPaid();
    } catch (e) {
      AppLog.w('Gagal mengecek status pembayaran: $e');
    } finally {
      _checkingPaid = false;
    }
    if (paid && mounted) _onSuccessDetected();
  }

  void _onSuccessDetected() {
    if (_successDetected || _finishing) return;
    _pollTimer?.cancel();
    final seconds = widget.successDelay.inSeconds;
    setState(() {
      _successDetected = true;
      _secondsLeft = seconds;
    });

    if (seconds <= 0) {
      _finish(true);
      return;
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _finish(true);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _finish(bool paid) {
    if (_finishing) return;
    _finishing = true;
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    if (mounted) Navigator.of(context).pop(paid);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: !_successDetected,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _successDetected) {
          _finish(true);
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
        appBar: AppBar(
          title: const Text('Pembayaran'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Tutup',
            onPressed: () => _finish(_successDetected),
          ),
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: _controller),
            if (_successDetected) _buildSuccessOverlay(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessOverlay(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Positioned.fill(
      child: ColoredBox(
        color: surface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(
                    color: AppColors.success,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.checkCircle2,
                    color: Colors.white,
                    size: 44,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Pembayaran berhasil',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tiket kamu sudah dikonfirmasi. Kembali ke aplikasi dalam '
                  '$_secondsLeft detik...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () => _finish(true),
                  child: const Text('Kembali sekarang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
