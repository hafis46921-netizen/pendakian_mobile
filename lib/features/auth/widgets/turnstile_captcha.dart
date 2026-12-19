import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../api_config.dart';
import '../../../theme/app_theme.dart';

/// Pengendali untuk [TurnstileCaptcha] agar halaman login bisa meminta token
/// baru (token Turnstile sekali pakai).
class TurnstileController {
  _TurnstileCaptchaState? _state;

  void _attach(_TurnstileCaptchaState state) => _state = state;

  void _detach(_TurnstileCaptchaState state) {
    if (identical(_state, state)) _state = null;
  }

  /// Muat ulang widget untuk mendapatkan token baru.
  void reset() => _state?._reset();
}

/// Widget CAPTCHA Cloudflare Turnstile untuk aplikasi mobile.
///
/// Turnstile dijalankan di dalam WebView yang memuat `assets/turnstile.html`
/// (dibundel di aplikasi) dengan base URL [ApiConfig.turnstileBaseUrl] agar
/// hostname terdaftar dikenali Cloudflare tanpa perlu hosting file di server.
/// Token dikirim balik lewat JavaScript channel `TurnstileChannel`.
class TurnstileCaptcha extends StatefulWidget {
  const TurnstileCaptcha({
    super.key,
    required this.controller,
    required this.onTokenChanged,
    this.isDark = false,
  });

  final TurnstileController controller;

  /// Dipanggil dengan token saat verifikasi berhasil, atau `null` saat token
  /// kedaluwarsa/gagal sehingga tombol login harus menunggu token baru.
  final ValueChanged<String?> onTokenChanged;

  final bool isDark;

  @override
  State<TurnstileCaptcha> createState() => _TurnstileCaptchaState();
}

class _TurnstileCaptchaState extends State<TurnstileCaptcha> {
  static const Duration _loadTimeout = Duration(seconds: 12);
  static const String _assetPath = 'assets/turnstile.html';

  late final WebViewController _webController;
  Timer? _timeoutTimer;
  int _loadGeneration = 0;

  bool _loading = true;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.controller._attach(this);

    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel(
        'TurnstileChannel',
        onMessageReceived: _handleMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            _armTimeoutIfNotReady();
          },
          onWebResourceError: (error) {
            // Hanya error halaman utama yang dianggap gagal memuat.
            if (!(error.isForMainFrame ?? true)) return;
            _showLoadError();
          },
        ),
      );
    _loadPage();
  }

  @override
  void dispose() {
    _loadGeneration++;
    _timeoutTimer?.cancel();
    widget.controller._detach(this);
    super.dispose();
  }

  /// Muat HTML Turnstile yang dibundel di aplikasi.
  ///
  /// `baseUrl` diisi origin web frontend agar Cloudflare melihat hostname yang
  /// terdaftar di allowlist widget, bukan origin lokal WebView.
  Future<void> _loadPage() async {
    final generation = ++_loadGeneration;
    _armTimeoutIfNotReady();
    try {
      final template = await rootBundle.loadString(_assetPath);
      if (!mounted || generation != _loadGeneration) return;
      final config = jsonEncode({
        'siteKey': ApiConfig.turnstileSiteKey,
        'theme': widget.isDark ? 'dark' : 'light',
        'language': 'id',
      }).replaceAll('</', r'<\/');
      final html = template.replaceAll('__TURNSTILE_CONFIG__', config);
      await _webController.loadHtmlString(
        html,
        baseUrl: ApiConfig.turnstileBaseUrl,
      );
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      _showLoadError();
    }
  }

  /// Jika halaman tidak kunjung memuat widget Turnstile, tampilkan pesan
  /// gagal alih-alih loading tanpa akhir. Timer dipasang sejak halaman mulai
  /// dimuat dan diulang saat halaman selesai dimuat.
  void _armTimeoutIfNotReady() {
    _timeoutTimer?.cancel();
    if (_ready || _error != null) return;
    _timeoutTimer = Timer(_loadTimeout, () {
      if (!mounted || _ready || _error != null) return;
      _showLoadError();
    });
  }

  void _showLoadError() {
    if (!mounted) return;
    _loadGeneration++;
    _timeoutTimer?.cancel();
    widget.onTokenChanged(null);
    setState(() {
      _loading = false;
      _error = 'Verifikasi keamanan gagal dimuat. Ketuk untuk coba lagi.';
    });
  }

  void _reset() {
    _timeoutTimer?.cancel();
    widget.onTokenChanged(null);
    if (!mounted) return;
    setState(() {
      _loading = true;
      _ready = false;
      _error = null;
    });
    _loadPage();
  }

  void _handleMessage(JavaScriptMessage message) {
    if (!mounted) return;
    final dynamic decoded;
    try {
      decoded = jsonDecode(message.message);
    } catch (_) {
      return;
    }
    if (decoded is! Map) return;

    switch (decoded['event']) {
      case 'ready':
        _timeoutTimer?.cancel();
        setState(() {
          _loading = false;
          _ready = true;
          _error = null;
        });
      case 'success':
        final token = decoded['token']?.toString() ?? '';
        if (token.isEmpty) return;
        _timeoutTimer?.cancel();
        setState(() {
          _loading = false;
          _ready = true;
          _error = null;
        });
        widget.onTokenChanged(token);
      case 'expired':
        widget.onTokenChanged(null);
        setState(() => _loading = false);
      case 'error':
        _timeoutTimer?.cancel();
        widget.onTokenChanged(null);
        setState(() {
          _loading = false;
          _error = 'Verifikasi keamanan gagal. Ketuk untuk coba lagi.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.isDark ? AppColors.darkSurface : AppColors.surface;
    final border = widget.isDark ? AppColors.darkBorder : AppColors.border;
    final textSecondary = widget.isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.verified_user_outlined, size: 14, color: textSecondary),
            const SizedBox(width: 6),
            Text(
              'Verifikasi keamanan',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 72,
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.mdRadius,
            border: Border.all(color: border),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              WebViewWidget(controller: _webController),
              if (_loading && _error == null)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              if (_error != null)
                TextButton.icon(
                  onPressed: _reset,
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 16,
                    color: textSecondary,
                  ),
                  label: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
