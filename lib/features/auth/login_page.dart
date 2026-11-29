import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_config.dart';
import '../../services/app_check_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool isLoading = false;
  bool _obscurePassword = true;

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId:
        '150860744573-obqkarhhii5fj85q7tmq94i7gg4748gt.apps.googleusercontent.com',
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

      print("Mengirim Google ID Token ke Backend Laravel...");

      // 3. Kirim ID Token ke endpoint backend Laravel
      final appCheckHeaders = await AppCheckService.headers();
      final response = await http
          .post(
            Uri.parse("${ApiConfig.baseUrl}/google-login"),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              ...appCheckHeaders,
            },
            body: jsonEncode({"id_token": idToken}),
          )
          .timeout(const Duration(seconds: 15));

      print("======= STATUS CODE GOOGLE LOGIN: ${response.statusCode} =======");
      final data = jsonDecode(response.body);

      // KONDISI A: Akun Terdaftar & Berhasil Login (200 / 201)
      if (response.statusCode == 200 || response.statusCode == 201) {
        // Cek jika backend mengirim flag custom bahwa akun belum terdaftar (Alternatif selain pakai HTTP 404)
        if (data['registered'] == false) {
          _pindahKeHalamanRegister(data['name'], data['email']);
          return;
        }

        SharedPreferences prefs = await SharedPreferences.getInstance();
        String? token = data['token'] ?? data['access_token'];
        if (token != null) {
          await prefs.setString('token', token);
        }

        if (data['user'] != null) {
          await prefs.setString('name', data['user']['name'].toString());
          await prefs.setString('email', data['user']['email'].toString());
        }

        if (data['role'] != null) {
          await prefs.setString('role', data['role'].toString());
        }

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/');
      }
      // KONDISI B: Akun Belum Terdaftar (Contoh jika Backend melempar HTTP 404)
      else if (response.statusCode == 404) {
        print(
          "Akun Google belum terdaftar di sistem. Mengarahkan ke registrasi...",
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
    } catch (e) {
      print("Error detail Google Sign-In: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Google Sign-In Gagal: ${e.toString().replaceAll('Exception: ', '')}",
          ),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // Fungsi pembantu untuk mengarahkan ke halaman register dengan membawa argumen
  void _pindahKeHalamanRegister(String name, String email) {
    if (!mounted) return;

    // Tampilkan pesan info sejenak ke user
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          "Akun Google Anda belum terdaftar. Silakan lengkapi registrasi.",
        ),
        backgroundColor: AppColors.info,
      ),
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

    setState(() {
      isLoading = true;
    });

    try {
      print("Mengirim request login ke: ${ApiConfig.baseUrl}/login");

      final appCheckHeaders = await AppCheckService.headers();
      final response = await http
          .post(
            Uri.parse("${ApiConfig.baseUrl}/login"),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              ...appCheckHeaders,
            },
            body: jsonEncode({
              "email": emailController.text.trim(),
              "password": passwordController.text,
            }),
          )
          .timeout(const Duration(seconds: 10));

      print(
        "======= STATUS CODE LOGIN FROM SERVER: ${response.statusCode} =======",
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);

        try {
          SharedPreferences prefs = await SharedPreferences.getInstance();
          String? token = data['token'] ?? data['access_token'];
          if (token != null) {
            await prefs.setString('token', token);
          }

          if (data['user'] != null) {
            await prefs.setString('name', data['user']['name'].toString());
            await prefs.setString('email', data['user']['email'].toString());
          }

          if (data['role'] != null) {
            await prefs.setString('role', data['role'].toString());
          }
        } catch (e) {
          debugPrint("Gagal menyimpan session: $e");
        }

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, '/');
      } else if (response.statusCode == 429) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Terlalu banyak percobaan login. Coba lagi beberapa menit lagi.",
            ),
            backgroundColor: AppColors.warning,
          ),
        );
      } else {
        if (!mounted) return;
        try {
          final data = jsonDecode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                data['message'] ?? "Login Gagal. Periksa kredensial Anda.",
              ),
              backgroundColor: AppColors.warning,
            ),
          );
        } catch (_) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Server Error (Status: ${response.statusCode}). Hubungi backend developer.",
              ),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    } on TimeoutException catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Koneksi gagal. Waktu tunggu habis (Timeout)"),
          backgroundColor: AppColors.danger,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Tidak dapat terhubung ke server backend"),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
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
                                color: AppColors.primary.withOpacity(
                                  isDark ? 0.18 : 0.1,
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
