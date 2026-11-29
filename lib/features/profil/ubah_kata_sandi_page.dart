import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';

class UbahKataSandiPage extends StatefulWidget {
  const UbahKataSandiPage({super.key});

  @override
  State<UbahKataSandiPage> createState() => _UbahKataSandiPageState();
}

class _UbahKataSandiPageState extends State<UbahKataSandiPage> {
  final _formKey = GlobalKey<FormState>();
  final _sandiLamaController = TextEditingController();
  final _sandiBaruController = TextEditingController();
  final _konfirmasiSandiController = TextEditingController();

  bool _obscureLama = true;
  bool _obscureBaru = true;
  bool _obscureKonfirmasi = true;

  @override
  void dispose() {
    _sandiLamaController.dispose();
    _sandiBaruController.dispose();
    _konfirmasiSandiController.dispose();
    super.dispose();
  }

  void _handleSave() {
    if (_sandiBaruController.text != _konfirmasiSandiController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Konfirmasi kata sandi tidak cocok!")),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Kata sandi berhasil diperbarui!")),
    );
    Navigator.pop(context);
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
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          'Ubah kata sandi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textPrimary,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kredensial keamanan',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: AppRadius.lgRadius,
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    CustomTextField(
                      controller: _sandiLamaController,
                      label: 'Kata sandi lama',
                      hint: 'Masukkan kata sandi lama',
                      prefixIcon: Icons.lock_outline_rounded,
                      obscureText: _obscureLama,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureLama
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: textSecondary,
                        ),
                        onPressed: () =>
                            setState(() => _obscureLama = !_obscureLama),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _sandiBaruController,
                      label: 'Kata sandi baru',
                      hint: 'Masukkan kata sandi baru',
                      prefixIcon: Icons.lock_reset_outlined,
                      obscureText: _obscureBaru,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureBaru
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: textSecondary,
                        ),
                        onPressed: () =>
                            setState(() => _obscureBaru = !_obscureBaru),
                      ),
                    ),
                    const SizedBox(height: 16),
                    CustomTextField(
                      controller: _konfirmasiSandiController,
                      label: 'Konfirmasi kata sandi',
                      hint: 'Ulangi kata sandi baru',
                      prefixIcon: Icons.verified_user_outlined,
                      obscureText: _obscureKonfirmasi,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureKonfirmasi
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: textSecondary,
                        ),
                        onPressed: () => setState(
                          () => _obscureKonfirmasi = !_obscureKonfirmasi,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Pastikan kata sandi baru Anda terdiri dari minimal 8 karakter demi keamanan akun.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              PrimaryButton(label: 'Simpan perubahan', onPressed: _handleSave),
            ],
          ),
        ),
      ),
    );
  }
}
