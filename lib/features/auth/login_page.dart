import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../services/api_client.dart';
import '../../services/app_check_service.dart';
import '../../services/profile_service.dart';
import '../../services/session_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_log.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';
import '../notification/notification_center.dart';
import 'widgets/turnstile_captcha.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  LoginPageState createState() => LoginPageState();
}

class LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool isLoading = false;
  bool _obscurePassword = true;

  // CAPTCHA Cloudflare Turnstile (mobile). Token dikirim ke endpoint web
  // `/web/login` yang sudah mewajibkan Turnstile di backend.
  final TurnstileController _captchaController = TurnstileController();
  String? _captchaToken;

  bool get _pakaiCaptcha =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const String _googleWebClientId =
      '150860744573-obqkarhhii5fj85q7tmq94i7gg4748gt.apps.googleusercontent.com';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    // Di Android `serverClientId` dipakai untuk meminta ID Token.
    // `clientId` disediakan untuk platform yang membutuhkannya (iOS/web).
    clientId: _googleWebClientId,
    serverClientId: _googleWebClientId,
    scopes: ['email', 'profile'],
  );

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // 🛠️ FUNGSI HANDLER GOOGLE SIGN IN (UPDATED)
  Future<void> handleGoogleSignIn() async {
    setState(() {
      isLoading = true;
    });

    try {
      // 1. Memicu dialog pop-up akun Google
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        setState(() => isLoading = false);
        return;
      }

      // 2. Mengambil detail autentikasi (ID Token)
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null) {
        throw Exception("Gagal mendapatkan ID Token dari Google.");
      }

      AppLog.d('Mengirim Google ID Token ke backend');

      // 3. Kirim ID Token ke endpoint backend Laravel
      final appCheckHeaders = await AppCheckService.headers();
      final response = await ApiClient.post(
        '/google-login',
        headers: {'Content-Type': 'application/json', ...appCheckHeaders},
        body: jsonEncode({"id_token": idToken}),
        timeout: const Duration(seconds: 15),
        auth: false,
      );

      AppLog.d('Google login status: ${response.statusCode}');
      final data = jsonDecode(response.body);

      // KONDISI A: Akun Terdaftar & Berhasil Login (200 / 201)
      if (response.statusCode == 200 || response.statusCode == 201) {
        // Cek jika backend mengirim flag custom bahwa akun belum terdaftar (Alternatif selain pakai HTTP 404)
        if (data['registered'] == false) {
          _pindahKeHalamanRegister(data['name'], data['email']);
          return;
        }

        final token = data['token'] ?? data['access_token'];
        if (token is String && token.isNotEmpty) {
          await SessionService.saveToken(token);
        }

        await SessionService.saveProfile(
          name: data['user']?['name']?.toString(),
          email: data['user']?['email']?.toString(),
          role: data['user']?['role']?.toString() ?? data['role']?.toString(),
        );

        // Lengkapi cache lokal (telepon, alamat, foto) dari server.
        unawaited(ProfileService.syncFromServer());

        unawaited(NotificationCenter.instance.syncDeviceToken());

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/');
      }
      // KONDISI B: Akun Belum Terdaftar (Contoh jika Backend melempar HTTP 404)
      else if (response.statusCode == 404) {
        AppLog.w(
          'Akun Google belum terdaftar di sistem. Mengarahkan ke registrasi.',
        );

        // Ambil data profil Google yang didapat dari response backend (jika dikirim oleh backend)
        // Atau bisa juga langsung ambil dari objek `googleUser` milik Flutter
        String googleName = data['name'] ?? googleUser.displayName ?? "";
        String googleEmail = data['email'] ?? googleUser.email;

        _pindahKeHalamanRegister(googleName, googleEmail);
      }
      // KONDISI C: Terlalu banyak percobaan
      else if (response.statusCode == 429) {
        throw Exception(
          "Terlalu banyak percobaan. Coba lagi beberapa menit lagi.",
        );
      }
      // KONDISI D: Terjadi Error Lain dari Backend
      else {
        throw Exception(data['message'] ?? "Gagal autentikasi via backend.");
      }
    } catch (e, st) {
      AppLog.e('Google Sign-In gagal', e);
      AppLog.d('Detail Google Sign-In: $st');
      if (!mounted) return;
      AppSnackbar.error(context, _googleErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  /// Pesan ramah untuk error Google Sign-In.
  ///
  /// `sign_in_failed` dengan kode 10 (DEVELOPER_ERROR) berarti SHA-1 keystore
  /// APK yang terpasang belum terdaftar di OAuth client Android Google Cloud.
  String _googleErrorMessage(Object error) {
    if (error is PlatformException) {
      switch (error.code) {
        case 'network_error':
          return 'Tidak ada koneksi internet. Periksa jaringan lalu coba lagi.';
        case 'sign_in_canceled':
          return 'Login Google dibatalkan.';
        case 'sign_in_failed':
          final detail = error.message ?? '';
          if (detail.contains(':10:') || detail.contains(':10')) {
            AppLog.e(
              'Google Sign-In DEVELOPER_ERROR (10): SHA-1 APK ini belum '
              'terdaftar di OAuth client Android Google Cloud.',
              detail,
            );
            return 'Login Google belum tersedia untuk versi aplikasi ini. '
                'Gunakan email & password, atau hubungi admin.';
          }
          return 'Login Google gagal. Coba lagi atau masuk dengan email & password.';
      }
    }
    final text = error.toString().replaceAll('Exception: ', '');
    return 'Google Sign-In Gagal: $text';
  }

  // Fungsi pembantu untuk mengarahkan ke halaman register dengan membawa argumen
  void _pindahKeHalamanRegister(String name, String email) {
    if (!mounted) return;

    // Tampilkan pesan info sejenak ke user
    AppSnackbar.info(
      context,
      "Akun Google Anda belum terdaftar. Silakan lengkapi registrasi.",
    );

    // Navigasi ke Halaman Register sambil melempar data Google
    Navigator.pushNamed(
      context,
      '/register',
      arguments: {'name': name, 'email': email, 'isFromGoogle': true},
    );
  }

  Future<void> handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_pakaiCaptcha && (_captchaToken == null || _captchaToken!.isEmpty)) {
      AppSnackbar.warning(
        context,
        "Silakan selesaikan verifikasi keamanan terlebih dahulu.",
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    var loginBerhasil = false;
    try {
      AppLog.d('Mengirim request login');

      final appCheckHeaders = await AppCheckService.headers();
      final response = await ApiClient.post(
        _pakaiCaptcha ? '/web/login' : '/login',
        headers: {'Content-Type': 'application/json', ...appCheckHeaders},
        body: jsonEncode({
          "email": emailController.text.trim(),
          "password": passwordController.text,
          if (_pakaiCaptcha) "captcha_token": _captchaToken,
        }),
        timeout: const Duration(seconds: 10),
        auth: false,
      );

      AppLog.d('Login status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        loginBerhasil = true;
        final data = jsonDecode(response.body);

        try {
          final token = data['token'] ?? data['access_token'];
          if (token is String && token.isNotEmpty) {
            await SessionService.saveToken(token);
          }

          await SessionService.saveProfile(
            name: data['user']?['name']?.toString(),
            email: data['user']?['email']?.toString(),
            role: data['user']?['role']?.toString() ?? data['role']?.toString(),
          );

          // Lengkapi cache lokal (telepon, alamat, foto) dari server.
          unawaited(ProfileService.syncFromServer());

          unawaited(NotificationCenter.instance.syncDeviceToken());
        } catch (e) {
          AppLog.e('Gagal menyimpan session', e);
        }

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/');
      } else if (response.statusCode == 429) {
        if (!mounted) return;
        AppSnackbar.warning(
          context,
          "Terlalu banyak percobaan login. Coba lagi beberapa menit lagi.",
        );
      } else {
        if (!mounted) return;
        try {
          final data = jsonDecode(response.body);
          AppSnackbar.warning(
            context,
            data['message'] ?? "Login Gagal. Periksa kredensial Anda.",
          );
        } catch (_) {
          AppSnackbar.error(
            context,
            "Server Error (Status: ${response.statusCode}). Hubungi backend developer.",
          );
        }
      }
    } on TimeoutException catch (_) {
      if (!mounted) return;
      AppSnackbar.error(context, "Koneksi gagal. Waktu tunggu habis (Timeout)");
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, "Tidak dapat terhubung ke server backend");
    } finally {
      // Token Turnstile sekali pakai; minta token baru jika login gagal.
      if (_pakaiCaptcha && !loginBerhasil) {
        _captchaToken = null;
        _captchaController.reset();
      }
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 44,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Center(
                        child: Column(
                          children: [
                            Container(
                              width: 76,
                              height: 76,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: isDark ? 0.18 : 0.1,
                                ),
                                borderRadius: BorderRadius.circular(22),
                              ),
                              child: Image.asset(
                                'assets/images/logosummitgo.png',
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    Icon(
                                      Icons.terrain_rounded,
                                      size: 38,
                                      color: isDark
                                          ? const Color(0xFF93C5FD)
                                          : AppColors.primary,
                                    ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Selamat datang',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Masuk untuk melanjutkan petualanganmu bersama SummitGo.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: AppRadius.xlRadius,
                          border: Border.all(color: border),
                          boxShadow: isDark
                              ? null
                              : AppShadows.soft(Colors.black),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CustomTextField(
                              controller: emailController,
                              label: 'Email',
                              hint: 'Masukkan email',
                              prefixIcon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return "Email tidak boleh kosong";
                                }
                                if (!RegExp(
                                  r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                                ).hasMatch(value.trim())) {
                                  return "Format email tidak valid";
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              controller: passwordController,
                              label: 'Password',
                              hint: 'Masukkan password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return "Password tidak boleh kosong";
                                }
                                if (value.length < 6) {
                                  return "Password minimal berkisar 6 karakter";
                                }
                                return null;
                              },
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: textSecondary,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                            if (_pakaiCaptcha) ...[
                              const SizedBox(height: 14),
                              TurnstileCaptcha(
                                controller: _captchaController,
                                isDark: isDark,
                                onTokenChanged: (token) {
                                  if (!mounted) return;
                                  setState(() => _captchaToken = token);
                                },
                              ),
                            ],
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: isLoading
                                    ? null
                                    : () {
                                        Navigator.pushNamed(
                                          context,
                                          '/forgot_password',
                                        );
                                      },
                                child: const Text('Lupa password?'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            PrimaryButton(
                              label: 'Masuk',
                              onPressed: handleLogin,
                              isLoading: isLoading,
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(child: Divider(color: border)),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    'atau',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Expanded(child: Divider(color: border)),
                              ],
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadius.mdRadius,
                                  ),
                                  backgroundColor: isDark
                                      ? AppColors.darkFieldFill
                                      : Colors.white,
                                ),
                                onPressed: isLoading
                                    ? null
                                    : handleGoogleSignIn,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Image.network(
                                      'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c1/Google_%22G%22_logo.svg/24px-Google_%22G%22_logo.svg.png',
                                      height: 20,
                                      width: 20,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              const Icon(
                                                Icons.g_mobiledata,
                                                size: 24,
                                                color: Colors.blue,
                                              ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      'Masuk dengan Google',
                                      style: TextStyle(
                                        color: textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Belum punya akun? ',
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 14,
                            ),
                          ),
                          GestureDetector(
                            onTap: isLoading
                                ? null
                                : () =>
                                      Navigator.pushNamed(context, '/register'),
                            child: Text(
                              'Daftar',
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFF93C5FD)
                                    : AppColors.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
