import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';
import '../../utils/image_helper.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/section_header.dart';
import '../auth/login_page.dart';
import 'peraturan_dialog.dart';

class RegistrasiTiketPage extends StatefulWidget {
  const RegistrasiTiketPage({super.key, required this.gunungData});

  final Map<String, dynamic> gunungData;

  @override
  State<RegistrasiTiketPage> createState() => _RegistrasiTiketPageState();
}

class _RegistrasiTiketPageState extends State<RegistrasiTiketPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _jumlahPendakiController = TextEditingController(
    text: "1",
  );
  DateTime? _tanggalMasuk;
  DateTime? _tanggalKeluar;

  bool _isLoggedIn = false;

  @override
  void initState() {
    super.initState();
    _cekStatusLogin();
    _jumlahPendakiController.addListener(() {
      setState(() {});
    });
  }

  Future<void> _cekStatusLogin() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? token = prefs.getString('token');
    if (token != null && token.isNotEmpty) {
      setState(() {
        _isLoggedIn = true;
      });
    }
  }

  @override
  void dispose() {
    _jumlahPendakiController.dispose();
    super.dispose();
  }

  int _parseHarga(String hargaStr) {
    String cleanString = hargaStr.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(cleanString) ?? 0;
  }

  int _hitungDurasiHari() {
    if (_tanggalMasuk == null || _tanggalKeluar == null) return 1;

    DateTime dateMasuk = DateTime(
      _tanggalMasuk!.year,
      _tanggalMasuk!.month,
      _tanggalMasuk!.day,
    );
    DateTime dateKeluar = DateTime(
      _tanggalKeluar!.year,
      _tanggalKeluar!.month,
      _tanggalKeluar!.day,
    );

    int selisihHari = dateKeluar.difference(dateMasuk).inDays;
    return selisihHari <= 0 ? 1 : selisihHari;
  }

  int _hitungTotalBiaya(int tarifDasar) {
    int jumlahPendaki = int.tryParse(_jumlahPendakiController.text) ?? 1;
    if (jumlahPendaki < 1) jumlahPendaki = 1;
    int durasi = _hitungDurasiHari();

    return tarifDasar * jumlahPendaki * durasi;
  }

  String _formatRupiah(int nominal) {
    String str = nominal.toString();
    String hasil = "";
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      hasil = str[i] + hasil;
      count++;
      if (count == 3 && i != 0) {
        hasil = ".$hasil";
        count = 0;
      }
    }
    return "Rp $hasil";
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Pilih tanggal';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _pickTanggalMasuk() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tanggalMasuk ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null) {
      setState(() {
        _tanggalMasuk = picked;
        _tanggalKeluar = picked.add(const Duration(days: 1));
      });
    }
  }

  Future<void> _pickTanggalKeluar() async {
    if (_tanggalMasuk == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih tanggal masuk terlebih dahulu!')),
      );
      return;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _tanggalKeluar ?? _tanggalMasuk!.add(const Duration(days: 1)),
      firstDate: _tanggalMasuk!.add(const Duration(days: 1)),
      lastDate: _tanggalMasuk!.add(const Duration(days: 14)),
    );
    if (picked != null) {
      setState(() => _tanggalKeluar = picked);
    }
  }

  void _submit(String namaGunung, dynamic rawImage, int tarifDasar) async {
    if (!_formKey.currentState!.validate()) return;

    if (_tanggalMasuk == null || _tanggalKeluar == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan tentukan rincian tanggal simaksi dahulu!'),
        ),
      );
      return;
    }

    if (!_isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kamu harus login terlebih dahulu untuk booking tiket!',
          ),
          backgroundColor: Colors.redAccent,
          duration: Duration(seconds: 2),
        ),
      );

      await Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );

      _cekStatusLogin();
      return;
    }

    final totalBiayaFinal = _hitungTotalBiaya(tarifDasar);
    Map<String, dynamic> dataTiketAwal = {
      "basecamp_id": widget.gunungData['basecamp_id'],
      "basecamp_nama":
          widget.gunungData['basecamp_nama'] ?? widget.gunungData['jalur'],
      "gunung": namaGunung,
      "image": rawImage,
      "tanggal_masuk":
          "${_tanggalMasuk!.day}/${_tanggalMasuk!.month}/${_tanggalMasuk!.year}",
      "tanggal_keluar":
          "${_tanggalKeluar!.day}/${_tanggalKeluar!.month}/${_tanggalKeluar!.year}",
      "jumlah_pendaki": int.tryParse(_jumlahPendakiController.text) ?? 1,
      "harga": _formatRupiah(totalBiayaFinal),
      "harga_raw": tarifDasar,
    };

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          PeraturanDialog(namaGunung: namaGunung, dataTiketAwal: dataTiketAwal),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final namaGunung = widget.gunungData['nama'] ?? "Gunung Ciremai";
    final rawImage = widget.gunungData['image'];
    final tarifDasarStr = widget.gunungData['tarif_weekday'] ?? "Rp 25.000";
    final tarifDasar = _parseHarga(tarifDasarStr);
    final totalBiayaFinal = _hitungTotalBiaya(tarifDasar);
    final durasi = _hitungDurasiHari();
    final jumlah = _jumlahPendakiController.text.isEmpty
        ? '1'
        : _jumlahPendakiController.text;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              children: [
                SizedBox(
                  height: 240,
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
                        'Pendaftaran tiket',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        namaGunung.toString(),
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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _GroupCard(
                      isDark: isDark,
                      title: 'Detail pendakian',
                      subtitle: 'Pilih tanggal dan jumlah pendaki',
                      child: Column(
                        children: [
                          _DateTile(
                            isDark: isDark,
                            label: 'Tanggal masuk',
                            value: _formatDate(_tanggalMasuk),
                            selected: _tanggalMasuk != null,
                            icon: LucideIcons.calendarDays,
                            onTap: _pickTanggalMasuk,
                          ),
                          _DividerInset(isDark: isDark),
                          _DateTile(
                            isDark: isDark,
                            label: 'Tanggal keluar',
                            value: _formatDate(_tanggalKeluar),
                            selected: _tanggalKeluar != null,
                            icon: LucideIcons.calendarCheck,
                            onTap: _pickTanggalKeluar,
                          ),
                          _DividerInset(isDark: isDark),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Jumlah pendaki',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _jumlahPendakiController,
                                  keyboardType: TextInputType.number,
                                  validator: (val) {
                                    if (val == null || val.isEmpty) {
                                      return 'Jumlah pendaki wajib diisi';
                                    }
                                    int? num = int.tryParse(val);
                                    if (num == null || num < 1) {
                                      return 'Minimal pendaki adalah 1 orang';
                                    }
                                    return null;
                                  },
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: InputDecoration(
                                    hintText:
                                        'Masukkan jumlah personil kelompok',
                                    prefixIcon: Icon(
                                      LucideIcons.users,
                                      size: 20,
                                      color: isDark
                                          ? AppColors.darkTextMuted
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionHeader(
                      title: 'Ringkasan biaya',
                      subtitle: 'Perkiraan total pembayaran tiket',
                    ),
                    const SizedBox(height: 12),
                    _GroupCard(
                      isDark: isDark,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            _SummaryRow(
                              isDark: isDark,
                              label: 'Tarif per orang',
                              value: tarifDasarStr.toString(),
                            ),
                            const SizedBox(height: 10),
                            _SummaryRow(
                              isDark: isDark,
                              label: 'Durasi',
                              value: '$durasi hari',
                            ),
                            const SizedBox(height: 10),
                            _SummaryRow(
                              isDark: isDark,
                              label: 'Jumlah pendaki',
                              value: '$jumlah orang',
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Divider(
                                height: 1,
                                color: isDark
                                    ? AppColors.darkBorder
                                    : AppColors.border,
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total pembayaran',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  _formatRupiah(totalBiayaFinal),
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: isDark
                                        ? const Color(0xFF4ADE80)
                                        : AppColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: 'Lanjutkan pendaftaran',
                      icon: LucideIcons.arrowRight,
                      onPressed: () =>
                          _submit(namaGunung, rawImage, tarifDasar),
                    ),
                  ],
                ),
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

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.isDark,
    required this.child,
    this.title,
    this.subtitle,
  });

  final bool isDark;
  final Widget child;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
        boxShadow: isDark ? null : AppShadows.soft(Colors.black),
      ),
      child: child,
    );

    if (title == null) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title!,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        card,
      ],
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.isDark,
    required this.label,
    required this.value,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  final bool isDark;
  final String label;
  final String value;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.lgRadius,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.primary.withOpacity(0.18)
                    : AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 20,
                color: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? (isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary)
                          : (isDark
                                ? AppColors.darkTextMuted
                                : AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _DividerInset extends StatelessWidget {
  const _DividerInset({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 68,
      endIndent: 16,
      color: isDark ? AppColors.darkBorder : AppColors.border,
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.isDark,
    required this.label,
    required this.value,
  });

  final bool isDark;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
