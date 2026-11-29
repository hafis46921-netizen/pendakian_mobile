import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_config.dart';
import '../../theme/app_theme.dart';
import '../../utils/image_helper.dart';
import '../../widgets/custom_button.dart';

class IsiDataDiriPage extends StatefulWidget {
  final Map<String, dynamic> dataTiket;

  const IsiDataDiriPage({super.key, required this.dataTiket});

  @override
  State<IsiDataDiriPage> createState() => _IsiDataDiriPageState();
}

class _IsiDataDiriPageState extends State<IsiDataDiriPage> {
  final _formKey = GlobalKey<FormState>();

  final List<TextEditingController> _namaControllers = [];
  final List<TextEditingController> _alamatControllers = [];
  final List<TextEditingController> _tanggalLahirControllers = [];
  final List<TextEditingController> _genderControllers = [];
  final List<TextEditingController> _identitasControllers = [];
  final List<File?> _fotoIdentitas = [];

  int _jumlahPendaki = 1;

  @override
  void initState() {
    super.initState();
    _jumlahPendaki = widget.dataTiket['jumlah_pendaki'] ?? 1;

    print("=== DEBUG DATA TIKET DI HALAMAN DATA DIRI ===");
    print(
      "Basecamp ID dari halaman sebelumnya: ${widget.dataTiket['basecamp_id']}",
    );
    print("Gunung: ${widget.dataTiket['gunung']}");
    print(
      "Jalur/Basecamp: ${widget.dataTiket['basecamp_nama'] ?? widget.dataTiket['jalur']}",
    );
    print("============================================");

    for (int i = 0; i < _jumlahPendaki; i++) {
      _namaControllers.add(TextEditingController());
      _alamatControllers.add(TextEditingController());
      _tanggalLahirControllers.add(TextEditingController());
      _genderControllers.add(TextEditingController(text: "L"));
      _identitasControllers.add(TextEditingController());
      _fotoIdentitas.add(null);
    }
  }

  @override
  void dispose() {
    for (int i = 0; i < _jumlahPendaki; i++) {
      _namaControllers[i].dispose();
      _alamatControllers[i].dispose();
      _tanggalLahirControllers[i].dispose();
      _genderControllers[i].dispose();
      _identitasControllers[i].dispose();
    }
    super.dispose();
  }

  String _formatTanggalKeDatabase(String tanggal) {
    try {
      if (tanggal.isEmpty) return '';

      if (tanggal.contains('/')) {
        List<String> parts = tanggal.split('/');
        if (parts.length == 3) {
          String hari = parts[0].padLeft(2, '0');
          String bulan = parts[1].padLeft(2, '0');
          String tahun = parts[2];
          return "$tahun-$bulan-$hari";
        }
      }

      if (tanggal.contains('-')) {
        List<String> parts = tanggal.split('-');
        if (parts.length == 3 && parts[0].length == 2) {
          String hari = parts[0].padLeft(2, '0');
          String bulan = parts[1].padLeft(2, '0');
          String tahun = parts[2];
          return "$tahun-$bulan-$hari";
        }
      }
      return tanggal;
    } catch (e) {
      print("Error format tanggal: $e");
      return tanggal;
    }
  }

  Future<Map<String, dynamic>?> storeBooking() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      String tanggalMasukMentah = widget.dataTiket['tanggal_masuk'] ?? '';

      String tanggalNaikFormatted = _formatTanggalKeDatabase(
        tanggalMasukMentah,
      );

      final hargaRaw = widget.dataTiket['harga_raw'];

      int hargaPerOrang = 25000;

      if (hargaRaw is int) {
        hargaPerOrang = hargaRaw;
      } else if (hargaRaw is String) {
        hargaPerOrang = int.tryParse(hargaRaw) ?? 25000;
      }

      int totalPrice = hargaPerOrang * _jumlahPendaki;

      final basecampIdRaw = widget.dataTiket['basecamp_id'];

      int basecampId = 1;

      if (basecampIdRaw is int) {
        basecampId = basecampIdRaw;
      } else if (basecampIdRaw is String) {
        basecampId = int.tryParse(basecampIdRaw) ?? 1;
      }

      print("=== KIRIM BOOKING ===");
      print("Basecamp ID : $basecampId");

      final request = http.MultipartRequest(
        'POST',
        Uri.parse("${ApiConfig.baseUrl}/user/bookings"),
      );

      request.headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      });

      request.fields['basecamp_id'] = basecampId.toString();
      request.fields['tanggal_naik'] = tanggalNaikFormatted;
      request.fields['jumlah_pendaki'] = _jumlahPendaki.toString();
      request.fields['harga_per_orang'] = hargaPerOrang.toString();
      request.fields['total_price'] = totalPrice.toString();

      for (int i = 0; i < _jumlahPendaki; i++) {
        request.fields['anggota[$i][nama]'] = _namaControllers[i].text;

        request.fields['anggota[$i][alamat]'] = _alamatControllers[i].text;

        request.fields['anggota[$i][tanggal_lahir]'] = _formatTanggalKeDatabase(
          _tanggalLahirControllers[i].text,
        );

        request.fields['anggota[$i][jenis_kelamin]'] =
            _genderControllers[i].text;

        request.fields['anggota[$i][identitas]'] =
            _identitasControllers[i].text;

        if (_fotoIdentitas[i] != null) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'anggota[$i][foto_identitas]',
              _fotoIdentitas[i]!.path,
            ),
          );
        }
      }

      final streamedResponse = await request.send();

      final response = await http.Response.fromStream(streamedResponse);

      print("STATUS : ${response.statusCode}");
      print("BODY : ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseData = jsonDecode(response.body);

        return responseData['data'];
      }

      return null;
    } catch (e) {
      print("STORE BOOKING ERROR : $e");
      return null;
    }
  }

  Future<void> _selectDate(BuildContext context, int index, bool isDark) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime(2005),
      firstDate: DateTime(1960),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 10)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
              onPrimary: isDark ? const Color(0xFF082033) : Colors.white,
              surface: isDark ? AppColors.darkSurface : AppColors.surface,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _tanggalLahirControllers[index].text =
            "${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}";
      });
    }
  }

  Future<void> _pickImage(int index) async {
    final picker = ImagePicker();

    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (image != null) {
      setState(() {
        _fotoIdentitas[index] = File(image.path);
      });
    }
  }

  void _showKonfirmasiBottomSheet(BuildContext context, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.xl),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF475569)
                            : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Tinjau data pendaftaran',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pastikan data tiket dan ketua rombongan sudah benar.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SheetSection(
                    isDark: isDark,
                    title: 'Data tiket',
                    child: Column(
                      children: [
                        _buildTextRow(
                          'Gunung',
                          widget.dataTiket['gunung']?.toString() ?? '-',
                          isDark,
                        ),
                        _buildTextRow(
                          'Jalur',
                          widget.dataTiket['basecamp_nama']?.toString() ??
                              widget.dataTiket['jalur']?.toString() ??
                              '-',
                          isDark,
                        ),
                        _buildTextRow(
                          'Tanggal masuk',
                          widget.dataTiket['tanggal_masuk']?.toString() ?? '-',
                          isDark,
                        ),
                        _buildTextRow(
                          'Tanggal keluar',
                          widget.dataTiket['tanggal_keluar']?.toString() ?? '-',
                          isDark,
                        ),
                        _buildTextRow(
                          'Jumlah pendaki',
                          '$_jumlahPendaki Orang',
                          isDark,
                        ),
                        _buildTextRow(
                          'Harga tiket',
                          widget.dataTiket['harga']?.toString() ?? '-',
                          isDark,
                          isBold: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SheetSection(
                    isDark: isDark,
                    title: 'Ketua rombongan',
                    child: Column(
                      children: [
                        _buildTextRow(
                          'Nama ketua',
                          _namaControllers[0].text.isEmpty
                              ? 'Pendaki'
                              : _namaControllers[0].text,
                          isDark,
                        ),
                        _buildTextRow(
                          'No ID / KTP',
                          _identitasControllers[0].text.isEmpty
                              ? '-'
                              : _identitasControllers[0].text,
                          isDark,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                    label: 'Lanjut ke sewa peralatan',
                    icon: LucideIcons.arrowRight,
                    onPressed: () {
                      final navigator = Navigator.of(context);
                      navigator.pop();

                      List<Map<String, dynamic>> dataAnggota = [];
                      for (int i = 0; i < _jumlahPendaki; i++) {
                        dataAnggota.add({
                          'nama': _namaControllers[i].text,
                          'alamat': _alamatControllers[i].text,
                          'tanggal_lahir': _formatTanggalKeDatabase(
                            _tanggalLahirControllers[i].text,
                          ),
                          'jenis_kelamin': _genderControllers[i].text,
                          'identitas': _identitasControllers[i].text,
                          'foto_identitas': _fotoIdentitas[i],
                        });
                      }

                      Map<String, dynamic> combinedData = Map.from(
                        widget.dataTiket,
                      );
                      combinedData['anggota'] = dataAnggota;

                      navigator.pushNamed(
                        '/sewa_peralatan',
                        arguments: combinedData,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rawImage = widget.dataTiket['image'];

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Form(
          key: _formKey,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Stack(
                  children: [
                    SizedBox(
                      height: 230,
                      width: double.infinity,
                      child: AppNetworkImage(raw: rawImage, fit: BoxFit.cover),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.2),
                              Colors.black.withOpacity(0.05),
                              Colors.black.withOpacity(0.5),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      left: 16,
                      child: _CircleIconButton(
                        icon: LucideIcons.arrowLeft,
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 24,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Data pendaki',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.dataTiket['gunung']?.toString() ??
                                'Pendaftaran',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _MemberCard(
                        isDark: isDark,
                        index: index,
                        namaController: _namaControllers[index],
                        alamatController: _alamatControllers[index],
                        tanggalLahirController: _tanggalLahirControllers[index],
                        genderController: _genderControllers[index],
                        identitasController: _identitasControllers[index],
                        fotoIdentitas: _fotoIdentitas[index],
                        onPickDate: () => _selectDate(context, index, isDark),
                        onPickImage: () => _pickImage(index),
                        onGenderChanged: (value) {
                          setState(
                            () => _genderControllers[index].text = value,
                          );
                        },
                      ),
                    );
                  }, childCount: _jumlahPendaki),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: PrimaryButton(
                    label: 'Tinjau pendaftaran',
                    icon: LucideIcons.clipboardCheck,
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        bool semuaFotoAda = _fotoIdentitas.every(
                          (foto) => foto != null,
                        );

                        if (!semuaFotoAda) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Semua pendaki wajib upload foto identitas',
                              ),
                            ),
                          );
                          return;
                        }

                        _showKonfirmasiBottomSheet(context, isDark);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextRow(
    String title,
    String value,
    bool isDark, {
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
                color: isBold
                    ? (isDark ? const Color(0xFF5EA2E0) : AppColors.primary)
                    : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withOpacity(0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.isDark,
    required this.index,
    required this.namaController,
    required this.alamatController,
    required this.tanggalLahirController,
    required this.genderController,
    required this.identitasController,
    required this.fotoIdentitas,
    required this.onPickDate,
    required this.onPickImage,
    required this.onGenderChanged,
  });

  final bool isDark;
  final int index;
  final TextEditingController namaController;
  final TextEditingController alamatController;
  final TextEditingController tanggalLahirController;
  final TextEditingController genderController;
  final TextEditingController identitasController;
  final File? fotoIdentitas;
  final VoidCallback onPickDate;
  final VoidCallback onPickImage;
  final ValueChanged<String> onGenderChanged;

  @override
  Widget build(BuildContext context) {
    final title = index == 0 ? 'Data ketua kelompok' : 'Data anggota #$index';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
        boxShadow: isDark ? null : AppShadows.soft(Colors.black),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.primary.withOpacity(0.18)
                      : AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  index == 0 ? LucideIcons.userCircle2 : LucideIcons.user,
                  size: 18,
                  color: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _LabeledField(
            label: 'Nama lengkap',
            isDark: isDark,
            child: TextFormField(
              controller: namaController,
              validator: (val) =>
                  val == null || val.isEmpty ? 'Nama wajib diisi' : null,
              decoration: const InputDecoration(
                hintText: 'Masukkan nama lengkap',
                prefixIcon: Icon(LucideIcons.user, size: 20),
              ),
            ),
          ),
          _LabeledField(
            label: 'Alamat',
            isDark: isDark,
            child: TextFormField(
              controller: alamatController,
              maxLines: 2,
              validator: (val) =>
                  val == null || val.isEmpty ? 'Alamat wajib diisi' : null,
              decoration: const InputDecoration(
                hintText: 'Masukkan alamat lengkap dan kota asal',
                prefixIcon: Icon(LucideIcons.mapPin, size: 20),
              ),
            ),
          ),
          _LabeledField(
            label: 'Tanggal lahir',
            isDark: isDark,
            child: TextFormField(
              controller: tanggalLahirController,
              readOnly: true,
              onTap: onPickDate,
              validator: (val) => val == null || val.isEmpty
                  ? 'Tanggal lahir belum dipilih'
                  : null,
              decoration: const InputDecoration(
                hintText: 'Pilih tanggal lahir',
                prefixIcon: Icon(LucideIcons.calendar, size: 20),
                suffixIcon: Icon(LucideIcons.chevronDown, size: 18),
              ),
            ),
          ),
          _LabeledField(
            label: 'Jenis kelamin',
            isDark: isDark,
            child: Row(
              children: [
                Expanded(
                  child: _GenderOption(
                    isDark: isDark,
                    label: 'Laki-laki',
                    selected: genderController.text == 'L',
                    onTap: () => onGenderChanged('L'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _GenderOption(
                    isDark: isDark,
                    label: 'Perempuan',
                    selected: genderController.text == 'P',
                    onTap: () => onGenderChanged('P'),
                  ),
                ),
              ],
            ),
          ),
          _LabeledField(
            label: 'Nomor identitas',
            isDark: isDark,
            child: TextFormField(
              controller: identitasController,
              maxLength: 16,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: (val) {
                if (val == null || val.isEmpty) {
                  return 'Nomor identitas wajib diisi';
                }
                if (val.length < 12) {
                  return 'Nomor identitas minimal 12-16 digit';
                }
                return null;
              },
              decoration: const InputDecoration(
                hintText: 'NIK KTP / kartu pelajar (16 digit)',
                prefixIcon: Icon(LucideIcons.creditCard, size: 20),
                counterText: '',
              ),
            ),
          ),
          Text(
            'Foto identitas',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onPickImage,
            borderRadius: AppRadius.mdRadius,
            child: Container(
              height: 140,
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkFieldFill : AppColors.fieldFill,
                borderRadius: AppRadius.mdRadius,
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.border,
                ),
              ),
              child: fotoIdentitas != null
                  ? ClipRRect(
                      borderRadius: AppRadius.mdRadius,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          kIsWeb
                              ? Image.network(
                                  fotoIdentitas!.path,
                                  fit: BoxFit.cover,
                                )
                              : Image.file(
                                  File(fotoIdentitas!.path),
                                  fit: BoxFit.cover,
                                ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.55),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.upload,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Ganti foto',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.imagePlus,
                          size: 28,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Upload foto KTP / kartu pelajar',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pastikan foto jelas dan terbaca',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.isDark,
    required this.child,
  });

  final String label;
  final bool isDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _GenderOption extends StatelessWidget {
  const _GenderOption({
    required this.isDark,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final bool isDark;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = isDark ? const Color(0xFF5EA2E0) : AppColors.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mdRadius,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withOpacity(isDark ? 0.2 : 0.1)
              : (isDark ? AppColors.darkFieldFill : AppColors.fieldFill),
          borderRadius: AppRadius.mdRadius,
          border: Border.all(
            color: selected
                ? activeColor
                : (isDark ? AppColors.darkBorder : Colors.transparent),
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected
                  ? activeColor
                  : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetSection extends StatelessWidget {
  const _SheetSection({
    required this.isDark,
    required this.title,
    required this.child,
  });

  final bool isDark;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceMuted : AppColors.surfaceMuted,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
