import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../api_config.dart';
import '../../services/app_check_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  _RegisterPageState createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController namaController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  bool isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _argsHandled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsHandled) return;
    _argsHandled = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      final name = args['name']?.toString();
      final email = args['email']?.toString();
      if (name != null && name.isNotEmpty && namaController.text.isEmpty) {
        namaController.text = name;
      }
      if (email != null && email.isNotEmpty && emailController.text.isEmpty) {
        emailController.text = email;
      }
    }
  }

  @override
  void dispose() {
    // Mencegah memory leak dengan menghancurkan controller saat page ditutup
    namaController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  // Validasi format email menggunakan Regex
  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  // Menampilkan Pop-up Dialog Adaptif
  void _showResultDialog(
    String title,
    String message, {
    bool isSuccess = false,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
          shape: RoundedRectangleBorder(borderRadius: AppRadius.xlRadius),
          title: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Tutup dialog
                if (isSuccess) {
                  Navigator.pop(
                    context,
                  ); // Kembali ke Login jika registrasi berhasil
                }
              },
              child: const Text("OK"),
            ),
          ],
        );
      },
    );
  }

  Future<void> handleRegister() async {
    final nama = namaController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    // 1. Validasi Field Kosong
    if (nama.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      _showResultDialog(
        "Field Kosong",
        "Semua field wajib diisi sebelum mendaftar.",
      );
      return;
    }

    // 2. Validasi Format Email
    if (!_isValidEmail(email)) {
      _showResultDialog(
        "Email Tidak Valid",
        "Silakan masukkan format email yang benar.",
      );
      return;
    }

    // 3. Validasi Panjang Password (Standar Laravel min 8 karakter)
    if (password.length < 8) {
      _showResultDialog(
        "Password Terlalu Pendek",
        "Password minimal harus terdiri dari 8 karakter.",
      );
      return;
    }

    // 4. Validasi Kecocokan Password
    if (password != confirmPassword) {
      _showResultDialog(
        "Password Tidak Cocok",
        "Konfirmasi password harus sama dengan password.",
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      print("Mengirim request registrasi ke: ${ApiConfig.baseUrl}/register");

      final appCheckHeaders = await AppCheckService.headers();
      final response = await http
          .post(
            Uri.parse("${ApiConfig.baseUrl}/register"),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              ...appCheckHeaders,
            },
            body: jsonEncode({
              "name": nama,
              "email": email,
              "password": password,
              "password_confirmation": confirmPassword,
            }),
          )
          .timeout(const Duration(seconds: 10));

      print("======= STATUS CODE REGISTER: ${response.statusCode} =======");
      print("======= RESPONSE BODY: ${response.body} =======");

      final data = jsonDecode(response.body);

      if (response.statusCode == 201 || response.statusCode == 200) {
        if (!mounted) return;
        _showResultDialog(
          "Registrasi Berhasil",
          "Akun SummitGo kamu sudah aktif. Silakan login.",
          isSuccess: true,
        );
      } else if (response.statusCode == 429) {
        if (!mounted) return;
        _showResultDialog(
          "Terlalu Banyak Percobaan",
          "Terlalu banyak percobaan registrasi. Coba lagi beberapa menit lagi.",
        );
      } else {
        if (!mounted) return;

        String errorMessage = data['message'] ?? "Terjadi kesalahan sistem.";

        // Membaca object error dari Laravel agar tidak tampil berantakan
        if (data['errors'] != null && data['errors'] is Map) {
          var firstErrorList = (data['errors'] as Map).values.first;
          if (firstErrorList is List && firstErrorList.isNotEmpty) {
            errorMessage = firstErrorList.first.toString();
          }
        }

        _showResultDialog("Registrasi Gagal", errorMessage);
      }
    } on TimeoutException catch (_) {
      if (!mounted) return;
      _showResultDialog(
        "Waktu Tunggu Habis",
        "Koneksi ke server timeout. Cek jaringan kamu.",
      );
    } catch (e) {
      if (!mounted) return;
      print("Error detail pada handleRegister: $e");
      _showResultDialog(
        "Masalah Koneksi",
        "Tidak dapat terhubung ke server. Pastikan IP backend benar.",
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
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
                            'Buat akun',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Daftar untuk mulai merencanakan pendakian dengan lebih aman.',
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
                        children: [
                          CustomTextField(
                            controller: namaController,
                            label: 'Nama',
                            hint: 'Masukkan nama',
                            prefixIcon: Icons.person_outline_rounded,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: emailController,
                            label: 'Email',
                            hint: 'Masukkan email',
                            prefixIcon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: passwordController,
                            label: 'Password',
                            hint: 'Masukkan password',
                            prefixIcon: Icons.lock_outline_rounded,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.next,
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: textSecondary,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          CustomTextField(
                            controller: confirmPasswordController,
                            label: 'Konfirmasi password',
                            hint: 'Ulangi password',
                            prefixIcon: Icons.lock_reset_outlined,
                            obscureText: _obscureConfirmPassword,
                            textInputAction: TextInputAction.done,
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: textSecondary,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscureConfirmPassword =
                                      !_obscureConfirmPassword;
                                });
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                          PrimaryButton(
                            label: 'Buat akun',
                            onPressed: handleRegister,
                            isLoading: isLoading,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Sudah punya akun? ',
                          style: TextStyle(color: textSecondary, fontSize: 14),
                        ),
                        GestureDetector(
                          onTap: isLoading
                              ? null
                              : () => Navigator.pop(context),
                          child: Text(
                            'Masuk',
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
            );
          },
        ),
      ),
    );
  }
}
