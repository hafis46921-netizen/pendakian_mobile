import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_config.dart';
import '../../theme/app_theme.dart';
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

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      _nameController.text = prefs.getString('name') ?? '';

      _emailController.text = prefs.getString('email') ?? '';
      _phoneController.text = prefs.getString('no_hp') ?? '';
      _addressController.text = prefs.getString('alamat') ?? '';
      _currentFotoUrl = prefs.getString('foto');
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
        _isDataChanged = true;
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? token = prefs.getString('token');

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiConfig.baseUrl}/user/profile'),
      );

      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });

      request.fields['_method'] = 'PUT';

      request.fields['name'] = _nameController.text;

      request.fields['email'] = _emailController.text;
      request.fields['phone'] = _phoneController.text;
      request.fields['alamat'] = _addressController.text;

      if (_imageFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath('foto', _imageFile!.path),
        );
      }

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        var responseData = json.decode(response.body);

        await prefs.setString('name', _nameController.text);
        await prefs.setString('email', _emailController.text);
        await prefs.setString('no_hp', _phoneController.text);
        await prefs.setString('alamat', _addressController.text);

        if (responseData['user'] != null &&
            responseData['user']['foto'] != null) {
          await prefs.setString('foto', responseData['user']['foto']);
        }

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil berhasil diperbarui!')),
        );

        _isDataChanged = true;
        Navigator.pop(context, true);
      } else {
        print("STATUS : ${response.statusCode}");
        print("BODY : ${response.body}");

        throw Exception('Gagal memperbarui profil di server');
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Terjadi kesalahan: $e')));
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
            onPressed: () => Navigator.pop(context, true),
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
                                          ? NetworkImage(
                                              "${ApiConfig.baseUrl.replaceAll('/api', '')}/storage/$_currentFotoUrl",
                                            )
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
                            TextButton(
                              onPressed: _pickImage,
                              child: const Text('Ubah foto'),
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
                              onChanged: (_) => _isDataChanged = true,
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
                              onChanged: (_) => _isDataChanged = true,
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
                              onChanged: (_) => _isDataChanged = true,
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
                          onChanged: (_) => _isDataChanged = true,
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
