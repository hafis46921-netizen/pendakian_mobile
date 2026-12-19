class ApiConfig {
  static const String baseUrl = "https://pendakian.cicd.my.id/api";

  static String get storageUrl => baseUrl.replaceAll('/api', '');

  /// Basis URL Snap Midtrans, hanya dipakai sebagai fallback jika API tidak
  /// mengembalikan `redirect_url`. Ganti ke https://app.midtrans.com untuk
  /// lingkungan produksi.
  static const String midtransSnapBaseUrl = "https://app.sandbox.midtrans.com";

  /// Site key publik Cloudflare Turnstile (sama dengan yang dipakai web).
  /// Bisa dioverride saat build: --dart-define=TURNSTILE_SITE_KEY=...
  static const String turnstileSiteKey = String.fromEnvironment(
    'TURNSTILE_SITE_KEY',
    defaultValue: '0x4AAAAAAGlWQjxk-Y8P-z9V',
  );

  /// Origin web frontend yang terdaftar di Hostname Management Cloudflare
  /// Turnstile. HTML widget Turnstile dibundel di aplikasi
  /// (`assets/turnstile.html`) dan dimuat ke WebView dengan base URL ini agar
  /// Turnstile mengenali hostname yang diizinkan tanpa perlu hosting file
  /// tambahan di server.
  /// Override saat build: --dart-define=TURNSTILE_BASE_URL=https://domain-web/
  static const String turnstileBaseUrl = String.fromEnvironment(
    'TURNSTILE_BASE_URL',
    defaultValue: 'https://summitgo.cicd.my.id/',
  );
}
