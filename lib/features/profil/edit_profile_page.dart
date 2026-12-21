import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_config.dart';
import '../../services/api_client.dart';
import '../../services/profile_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_log.dart';
import '../../utils/image_helper.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_textfield.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  File? _imageFile;
  String? _currentFotoUrl;
  bool _isLoading = false;
  bool _isDataChanged = false;
  bool _userTouched = false;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    await _fillFromPrefs();
    // Cache lokal bisa belum berisi telepon/foto (mis. baru login ulang),
    // jadi sinkronkan dulu dari server sebelum user mengisi form.
    final synced = await ProfileService.syncFromServer();
    if (synced && !_userTouched && mounted) {
      await _fillFromPrefs();
    }
  }

  Future<void> _fillFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _nameController.text = prefs.getString('name') ?? '';
      _emailController.text = prefs.getString('email') ?? '';
      _phoneController.text = prefs.getString('no_hp') ?? '';
      _addressController.text = prefs.getString('alamat') ?? '';
      _currentFotoUrl = prefs.getString('foto');
    });
  }

  void _markChanged(String _) {
    _userTouched = true;
    _isDataChanged = true;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    // Backend menolak foto > 2 MB atau dimensi > 2000 px, jadi perkecil
    // di sisi aplikasi sebelum dikirim.
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 80,
    );

    if (pickedFile != null && mounted) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _isDataChanged = true;
      });
    }
  }

  void _clearPickedImage() {
    setState(() {
      _imageFile = null;
      _isDataChanged = true;
    });
  }

  MediaType? _mediaTypeOf(String path) {
    final ext = path.split('.').last.toLowerCase();
    const subtypes = {
      'jpg': 'jpeg',
      'jpeg': 'jpeg',
      'png': 'png',
      'webp': 'webp',
    };
    final subtype = subtypes[ext];
    return subtype == null ? null : MediaType('image', subtype);
  }

  Map<String, dynamic> _decodeBody(String body) {
    if (body.trim().isEmpty) return {};
    try {
      final decoded = json.decode(body);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  String _errorMessage(int statusCode, Map<String, dynamic> data) {
    if (statusCode == 429) {
      return 'Terlalu banyak percobaan. Tunggu beberapa menit lalu coba lagi.';
    }
    if (statusCode == 413) {
      return 'Foto terlalu besar. Pilih foto lain yang lebih kecil.';
    }

    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
      if (first != null) return first.toString();
    }

    return data['message']?.toString() ??
        'Gagal memperbarui profil. Silakan coba lagi.';
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final alamat = _addressController.text.trim();

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConfig.baseUrl}/user/profile'),
      );

      // Laravel method spoofing: POST multipart + _method=PUT.
      request.fields['_method'] = 'PUT';
      request.fields['name'] = name;
      request.fields['email'] = email;
      request.fields['phone'] = phone;
      request.fields['alamat'] = alamat;

      if (_imageFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'foto',
            _imageFile!.path,
            contentType: _mediaTypeOf(_imageFile!.path),
          ),
        );
      }

      final response = await ApiClient.sendMultipart(
        request,
        timeout: const Duration(seconds: 60),
      );
      final data = _decodeBody(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final serverUser = data['user'] ?? data['data'];
        await ProfileService.saveUser(
          serverUser is Map ? serverUser : const {},
          fallback: {
            'name': name,
            'email': email,
            'phone': phone,
            'alamat': alamat,
          },
          notify: true,
        );

        if (!mounted) return;
        AppSnackbar.info(
          context,
          data['message']?.toString() ?? 'Profil berhasil diperbarui!',
        );
        Navigator.pop(context, true);
        return;
      }

      AppLog.w(
        'Gagal memperbarui profil (${response.statusCode}): ${response.body}',
      );
      if (!mounted) return;
      AppSnackbar.error(context, _errorMessage(response.statusCode, data));
    } on TimeoutException {
      if (!mounted) return;
      AppSnackbar.error(
        context,
        'Waktu unggah habis. Periksa koneksi lalu coba lagi.',
      );
    } catch (e) {
      AppLog.e('Update profil gagal', e);
      if (!mounted) return;
      AppSnackbar.error(
        context,
        'Tidak dapat memperbarui profil. Periksa koneksi lalu coba lagi.',
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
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

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && _isDataChanged) return;
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          title: Text(
            'Ubah profil',
            style: TextStyle(
              color: textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: textPrimary,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context, _isDataChanged),
          ),
        ),
        body: _isLoading
            ? const Center(child: CupertinoActivityIndicator(radius: 14))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: _pickImage,
                              child: Stack(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: border,
                                        width: 2,
                                      ),
                                      color: surface,
                                    ),
                                    child: CircleAvatar(
                                      radius: 52,
                                      backgroundColor: isDark
                                          ? AppColors.darkSurfaceMuted
                                          : AppColors.fieldFill,
                                      backgroundImage: _imageFile != null
                                          ? FileImage(_imageFile!)
                                          : (_currentFotoUrl != null &&
                                                _currentFotoUrl!.isNotEmpty)
                                          ? resolveImageProvider(
                                              _currentFotoUrl,
                                            )
                                          : null,
                                      onBackgroundImageError:
                                          _imageFile == null &&
                                              _currentFotoUrl != null &&
                                              _currentFotoUrl!.isNotEmpty
                                          ? (_, __) {}
                                          : null,
                                      child:
                                          (_imageFile == null &&
                                              (_currentFotoUrl == null ||
                                                  _currentFotoUrl!.isEmpty))
                                          ? Icon(
                                              Icons.person_rounded,
                                              size: 48,
                                              color: textSecondary,
                                            )
                                          : null,
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 2,
                                    right: 2,
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF5EA2E0)
                                            : AppColors.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: bg, width: 2),
                                      ),
                                      child: Icon(
                                        Icons.camera_alt_rounded,
                                        color: isDark
                                            ? const Color(0xFF082033)
                                            : Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                TextButton(
                                  onPressed: _pickImage,
                                  child: const Text('Ubah foto'),
                                ),
                                if (_imageFile != null)
                                  TextButton(
                                    onPressed: _clearPickedImage,
                                    child: const Text('Batalkan foto'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _SectionLabel(
                        title: 'Informasi pengguna',
                        isDark: isDark,
                      ),
                      const SizedBox(height: 10),
                      _FormCard(
                        isDark: isDark,
                        child: Column(
                          children: [
                            CustomTextField(
                              controller: _nameController,
                              label: 'Nama',
                              hint: 'Masukkan nama lengkap',
                              prefixIcon: Icons.person_outline_rounded,
                              onChanged: _markChanged,
                              validator: (v) => v == null || v.isEmpty
                                  ? 'Nama tidak boleh kosong'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              controller: _emailController,
                              label: 'Email',
                              hint: 'alamat@email.com',
                              prefixIcon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              onChanged: _markChanged,
                              validator: (v) => v == null || v.isEmpty
                                  ? 'Email tidak boleh kosong'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              controller: _phoneController,
                              label: 'Telepon',
                              hint: '08xxxxxxxxxx',
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              onChanged: _markChanged,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(13),
                              ],
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Nomor telepon tidak boleh kosong';
                                }

                                if (v.length < 10 || v.length > 13) {
                                  return 'Nomor telepon harus 10-13 digit';
                                }

                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _SectionLabel(title: 'Alamat', isDark: isDark),
                      const SizedBox(height: 10),
                      _FormCard(
                        isDark: isDark,
                        child: CustomTextField(
                          controller: _addressController,
                          label: 'Alamat lengkap',
                          hint: 'Tulis alamat lengkap rumah Anda',
                          prefixIcon: Icons.location_on_outlined,
                          maxLines: 3,
                          onChanged: _markChanged,
                          validator: (v) => v == null || v.isEmpty
                              ? 'Alamat tidak boleh kosong'
                              : null,
                        ),
                      ),
                      const SizedBox(height: 28),
                      PrimaryButton(
                        label: 'Simpan perubahan',
                        onPressed: _saveProfile,
                        isLoading: _isLoading,
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.isDark});

  final String title;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({required this.child, required this.isDark});

  final Widget child;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: child,
    );
  }
}
