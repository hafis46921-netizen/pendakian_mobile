import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';

import '../../api_config.dart';
import '../../services/api_client.dart';
import '../../services/promo_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_log.dart';
import '../../utils/image_helper.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_badge.dart';

final _promoUpperCaseFormatter = TextInputFormatter.withFunction(
  (oldValue, newValue) => newValue.copyWith(
    text: newValue.text.toUpperCase(),
    selection: newValue.selection,
    composing: TextRange.empty,
  ),
);

class SewaPeralatanPage extends StatefulWidget {
  final Map<String, dynamic> dataTiket;

  const SewaPeralatanPage({super.key, required this.dataTiket});

  @override
  State<SewaPeralatanPage> createState() => _SewaPeralatanPageState();
}

class _SewaPeralatanPageState extends State<SewaPeralatanPage> {
  String _selectedCategory = "Semua";
  bool _isLoadingData = true;
  bool _isSubmitting = false;

  List<String> _categories = ["Semua"];
  List<Map<String, dynamic>> _equipments = [];
  final Map<int, int> _cart = {}; // { id_barang : jumlah }

  final TextEditingController _promoController = TextEditingController();
  final FocusNode _promoFocusNode = FocusNode();
  Map<String, dynamic>? _appliedPromo;
  bool _promoChecking = false;
  String? _promoError;

  @override
  void initState() {
    super.initState();
    _fetchPeralatan();
  }

  @override
  void dispose() {
    _promoFocusNode.dispose();
    _promoController.dispose();
    super.dispose();
  }

  void _dismissPromoKeyboard() {
    if (_promoFocusNode.hasFocus) {
      _promoFocusNode.unfocus();
    }
  }

  Future<void> _fetchPeralatan() async {
    try {
      final basecampId = widget.dataTiket['basecamp_id'];
      final response = await ApiClient.get(
        '/basecamps/$basecampId/peralatan',
        auth: false,
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final List<dynamic> data = responseData['data'];

        List<String> loadedCategories = ["Semua"];
        List<Map<String, dynamic>> loadedEquipments = [];

        for (var categoryGroup in data) {
          String categoryName = categoryGroup['category'];
          loadedCategories.add(categoryName);

          for (var item in categoryGroup['items']) {
            loadedEquipments.add({
              "id": item['id'],
              "category": categoryName,
              "name": item['nama_alat'],
              "desc": item['deskripsi'] ?? '',
              "price": item['harga_sewa'],
              "stock": item['stok'],
              "image": item['foto'],
            });
          }
        }

        setState(() {
          _categories = loadedCategories;
          _equipments = loadedEquipments;
          _isLoadingData = false;
        });
      } else {
        setState(() => _isLoadingData = false);
      }
    } catch (e) {
      AppLog.e('Gagal memuat peralatan', e);
      setState(() => _isLoadingData = false);
    }
  }

  String _formatTanggalNaik(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return value;
    if (value.contains('/')) {
      final parts = value.split('/');
      if (parts.length == 3) {
        final day = parts[0].padLeft(2, '0');
        final month = parts[1].padLeft(2, '0');
        final year = parts[2];
        return '$year-$month-$day';
      }
    }
    if (value.contains('-')) {
      final parts = value.split('-');
      if (parts.length == 3 && parts[0].length == 2) {
        final day = parts[0].padLeft(2, '0');
        final month = parts[1].padLeft(2, '0');
        final year = parts[2];
        return '$year-$month-$day';
      }
    }
    return value;
  }

  String _apiErrorMessage(http.Response response, {String fallback = 'Gagal memproses pesanan'}) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}
    return '$fallback (${response.statusCode})';
  }

  Future<void> _submitBooking() async {
    _dismissPromoKeyboard();
    setState(() => _isSubmitting = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse("${ApiConfig.baseUrl}/user/bookings"),
      );

      final tanggalRaw =
          widget.dataTiket['tanggal_naik']?.toString() ??
          widget.dataTiket['tanggal_masuk']?.toString() ??
          widget.dataTiket['tanggal']?.toString() ??
          '';
      final tanggalNaik = _formatTanggalNaik(tanggalRaw);

      request.fields['basecamp_id'] =
          widget.dataTiket['basecamp_id'].toString();
      request.fields['tanggal_naik'] = tanggalNaik;
      request.fields['jumlah_pendaki'] =
          widget.dataTiket['jumlah_pendaki'].toString();

      final List<dynamic> anggota = widget.dataTiket['anggota'] ?? [];
      for (int i = 0; i < anggota.length; i++) {
        request.fields['anggota[$i][nama]'] = anggota[i]['nama']?.toString() ?? '';
        request.fields['anggota[$i][alamat]'] =
            anggota[i]['alamat']?.toString() ?? '';
        request.fields['anggota[$i][tanggal_lahir]'] =
            _formatTanggalNaik(anggota[i]['tanggal_lahir']?.toString() ?? '');
        request.fields['anggota[$i][jenis_kelamin]'] =
            anggota[i]['jenis_kelamin']?.toString() ?? '';
        request.fields['anggota[$i][identitas]'] =
            anggota[i]['identitas']?.toString() ?? '';

        final foto = anggota[i]['foto_identitas'];
        if (foto != null) {
          if (kIsWeb) {
            final bytes = await foto.readAsBytes();
            request.files.add(
              http.MultipartFile.fromBytes(
                'anggota[$i][foto_identitas]',
                bytes,
                filename: foto.name ?? 'foto_identitas.jpg',
              ),
            );
          } else {
            request.files.add(
              await http.MultipartFile.fromPath(
                'anggota[$i][foto_identitas]',
                foto.path,
              ),
            );
          }
        }
      }

      final response = await ApiClient.sendMultipart(request);

      if (response.statusCode != 201) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        AppSnackbar.error(context, _apiErrorMessage(response, fallback: 'Gagal membuat booking'));
        return;
      }

      final responseData = jsonDecode(response.body);
      final booking = responseData['data'];
      final bookingId = booking is Map ? booking['id'] : null;
      if (bookingId == null) {
        if (!mounted) return;
        setState(() => _isSubmitting = false);
        AppSnackbar.error(context, 'Booking dibuat, tetapi ID booking tidak ditemukan.');
        return;
      }

      final items = _cart.entries
          .where((entry) => entry.value > 0)
          .map(
            (entry) => {
              'peralatan_id': entry.key,
              'jumlah': entry.value,
            },
          )
          .toList();

      final payPayload = <String, dynamic>{
        'items': items,
        if (_appliedPromo != null &&
            PromoService.kodePromo(_appliedPromo).isNotEmpty)
          'kode_promo': PromoService.kodePromo(_appliedPromo),
      };
      final payResponse = await ApiClient.post(
        "/user/bookings/$bookingId/pay",
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payPayload),
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (payResponse.statusCode == 200) {
        final payData = jsonDecode(payResponse.body);
        final bookingData = payData is Map && payData['data'] is Map
            ? Map<String, dynamic>.from(payData['data'])
            : <String, dynamic>{};
        if (payData is Map && payData['snap_token'] != null) {
          bookingData['snap_token'] = payData['snap_token'];
        }
        if (payData is Map && payData['redirect_url'] != null) {
          bookingData['redirect_url'] = payData['redirect_url'];
        }

        final snapToken = bookingData['snap_token']?.toString();
        if (snapToken == null || snapToken.isEmpty) {
          bookingData['id'] ??= bookingId;
          bookingData['pending_items'] = items;
          bookingData['status'] =
              bookingData['status']?.toString() ?? 'pending';
          if (!mounted) return;
          AppSnackbar.warning(context, 'Booking berhasil, tetapi token pembayaran belum tersedia. Silakan buat pembayaran dari halaman ini.');
          Navigator.pushReplacementNamed(
            context,
            '/invoice_pembayaran',
            arguments: bookingData,
          );
          return;
        }

        AppSnackbar.info(context, 'Booking berhasil, lanjutkan pembayaran.');
        Navigator.pushReplacementNamed(
          context,
          '/invoice_pembayaran',
          arguments: bookingData,
        );
      } else {
        final errMsg = _apiErrorMessage(
          payResponse,
          fallback:
              'Booking dibuat, tetapi gagal membuat pembayaran. Coba lagi dari halaman ini.',
        );
        AppSnackbar.error(context, errMsg);

        final fallbackBooking = booking is Map
            ? Map<String, dynamic>.from(booking)
            : <String, dynamic>{'id': bookingId};
        fallbackBooking['status'] =
            fallbackBooking['status']?.toString() ?? 'pending';
        fallbackBooking['pending_items'] = items;
        Navigator.pushReplacementNamed(
          context,
          '/invoice_pembayaran',
          arguments: fallbackBooking,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      AppLog.e('Checkout gagal', e);
      AppSnackbar.error(context, 'Terjadi kesalahan jaringan');
    }
  }

  List<Map<String, dynamic>> get filteredEquipments {
    if (_selectedCategory == "Semua") return _equipments;
    return _equipments
        .where((item) => item["category"] == _selectedCategory)
        .toList();
  }

  Map<String, List<Map<String, dynamic>>> get groupedEquipments {
    Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var item in filteredEquipments) {
      if (!grouped.containsKey(item['category'])) {
        grouped[item['category']] = [];
      }
      grouped[item['category']]!.add(item);
    }
    return grouped;
  }

  int get _totalRental {
    int total = 0;
    _cart.forEach((id, qty) {
      final item = _equipments.cast<Map<String, dynamic>?>().firstWhere(
        (e) => e?['id'] == id,
        orElse: () => null,
      );
      if (item != null) {
        final price = (item['price'] is num)
            ? (item['price'] as num).toInt()
            : int.tryParse(item['price'].toString()) ?? 0;
        total += price * qty;
      }
    });
    return total;
  }

  int get _totalItems {
    int total = 0;
    for (final qty in _cart.values) {
      total += qty;
    }
    return total;
  }

  String _formatRupiah(int nominal) {
    final str = nominal.toString();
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

  int get _diskonPromo =>
      _appliedPromo == null ? 0 : PromoService.hitungDiskon(_appliedPromo, _totalRental);

  int get _grandTotal {
    final total = _totalRental - _diskonPromo;
    return total < 0 ? 0 : total;
  }

  Future<void> _applyPromo() async {
    final kode = _promoController.text.trim().toUpperCase();
    if (kode.isEmpty) {
      setState(() => _promoError = 'Masukkan kode promo terlebih dahulu.');
      return;
    }

    setState(() {
      _promoChecking = true;
      _promoError = null;
    });

    try {
      final result = await PromoService.validatePromo(
        kodePromo: kode,
        subtotal: _totalRental,
      );
      if (!mounted) return;
      final kodeTampil = result.kodePromo.isNotEmpty
          ? result.kodePromo
          : kode;
      if (_promoController.text != kodeTampil) {
        _promoController.value = TextEditingValue(
          text: kodeTampil,
          selection: TextSelection.collapsed(offset: kodeTampil.length),
        );
      }
      _dismissPromoKeyboard();
      setState(() {
        _appliedPromo = result.promo;
        _promoChecking = false;
      });
    } on PromoException catch (e) {
      if (!mounted) return;
      setState(() {
        _appliedPromo = null;
        _promoError = e.message;
        _promoChecking = false;
      });
    } catch (e) {
      if (!mounted) return;
      AppLog.e('Validasi promo gagal', e);
      setState(() {
        _appliedPromo = null;
        _promoError = 'Kode promo tidak valid.';
        _promoChecking = false;
      });
    }
  }

  void _removePromo() {
    _promoController.clear();
    setState(() {
      _appliedPromo = null;
      _promoError = null;
    });
  }

  void _tambahItem(int id, int stock) {
    setState(() {
      int currentQty = _cart[id] ?? 0;
      if (currentQty < stock) {
        _cart[id] = currentQty + 1;
      } else {
        AppSnackbar.warning(context, "Stok maksimum tercapai");
      }
    });
  }

  void _kurangiItem(int id) {
    setState(() {
      if (_cart.containsKey(id) && _cart[id]! > 0) {
        _cart[id] = _cart[id]! - 1;
        if (_cart[id] == 0) _cart.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rawImage = widget.dataTiket['image'];

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      body: _isLoadingData
          ? Center(
              child: CircularProgressIndicator(
                color: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
              ),
            )
          : Stack(
              children: [
                CustomScrollView(
                  slivers: [
                    SliverAppBar(
                      expandedHeight: 220,
                      pinned: true,
                      backgroundColor: isDark
                          ? AppColors.darkSurface
                          : AppColors.primary,
                      foregroundColor: Colors.white,
                      leading: IconButton(
                        icon: const Icon(LucideIcons.arrowLeft),
                        onPressed: () {
                          _dismissPromoKeyboard();
                          Navigator.pop(context);
                        },
                      ),
                      title: const Text(
                        'Sewa peralatan',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                      flexibleSpace: FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            AppNetworkImage(raw: rawImage, fit: BoxFit.cover),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.2),
                                    Colors.black.withValues(alpha: 0.15),
                                    Colors.black.withValues(alpha: 0.55),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 20,
                              right: 20,
                              bottom: 20,
                              child: Text(
                                'Tambahkan perlengkapan yang kamu butuhkan',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : AppColors.surface,
                          border: Border(
                            bottom: BorderSide(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border,
                            ),
                          ),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: _categories.map((category) {
                              final isSelected = _selectedCategory == category;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(category),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    if (selected) {
                                      setState(
                                        () => _selectedCategory = category,
                                      );
                                    }
                                  },
                                  showCheckmark: false,
                                  selectedColor: isDark
                                      ? const Color(0xFF5EA2E0)
                                      : AppColors.primary,
                                  backgroundColor: isDark
                                      ? AppColors.darkFieldFill
                                      : AppColors.fieldFill,
                                  side: BorderSide(
                                    color: isSelected
                                        ? Colors.transparent
                                        : (isDark
                                              ? AppColors.darkBorder
                                              : AppColors.border),
                                  ),
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? (isDark
                                              ? const Color(0xFF082033)
                                              : Colors.white)
                                        : (isDark
                                              ? AppColors.darkTextSecondary
                                              : AppColors.textSecondary),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          String categoryTitle = groupedEquipments.keys
                              .elementAt(index);
                          List<Map<String, dynamic>> items =
                              groupedEquipments[categoryTitle]!;

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(
                                  bottom: 12,
                                  top: index == 0 ? 0 : 8,
                                ),
                                child: Text(
                                  categoryTitle,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              ...items.map((item) {
                                final int qty = _cart[item['id']] ?? 0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: _EquipmentCard(
                                    item: item,
                                    qty: qty,
                                    isDark: isDark,
                                    formatRupiah: _formatRupiah,
                                    onAdd: () =>
                                        _tambahItem(item['id'], item['stock']),
                                    onRemove: () => _kurangiItem(item['id']),
                                  ),
                                );
                              }),
                              const SizedBox(height: 8),
                            ],
                          );
                        }, childCount: groupedEquipments.keys.length),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurface
                                : AppColors.surface,
                            borderRadius: AppRadius.lgRadius,
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kode promo',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _promoController,
                                      focusNode: _promoFocusNode,
                                      textCapitalization:
                                          TextCapitalization.characters,
                                      inputFormatters: [
                                        _promoUpperCaseFormatter,
                                      ],
                                      onTapOutside: (_) =>
                                          _dismissPromoKeyboard(),
                                      onChanged: (_) {
                                        if (_promoError != null) {
                                          setState(() => _promoError = null);
                                        }
                                      },
                                      onSubmitted: (_) {
                                        if (_appliedPromo == null &&
                                            !_promoChecking) {
                                          _applyPromo();
                                        }
                                      },
                                      decoration: const InputDecoration(
                                        hintText:
                                            'Masukkan kode promo (opsional)',
                                        prefixIcon: Icon(
                                          LucideIcons.tag,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton(
                                    key: const ValueKey('sewa-promo-action'),
                                    onPressed: _promoChecking
                                        ? null
                                        : (_appliedPromo != null
                                              ? _removePromo
                                              : _applyPromo),
                                    child: _promoChecking
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Text(
                                            _appliedPromo != null
                                                ? 'Hapus'
                                                : 'Terapkan',
                                          ),
                                  ),
                                ],
                              ),
                              SizedBox(
                                height:
                                    (_appliedPromo != null ||
                                        _promoError != null)
                                    ? 22
                                    : 0,
                                child: _appliedPromo != null
                                    ? Text(
                                        key: const ValueKey(
                                          'sewa-promo-success',
                                        ),
                                        'Promo ${PromoService.kodePromo(_appliedPromo)} berhasil diterapkan.',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? const Color(0xFF6EE7B7)
                                              : AppColors.success,
                                        ),
                                      )
                                    : _promoError != null
                                    ? Text(
                                        key: const ValueKey('sewa-promo-error'),
                                        _promoError!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.danger,
                                        ),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 170)),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      14,
                      20,
                      14 + MediaQuery.of(context).padding.bottom,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : AppColors.surface,
                      border: Border(
                        top: BorderSide(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.border,
                        ),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.06),
                          blurRadius: 16,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _totalItems > 0
                                    ? 'Total sewa ($_totalItems item)'
                                    : 'Total sewa',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                              SizedBox(
                                height: _diskonPromo > 0 ? 18 : 0,
                                child: _diskonPromo > 0
                                    ? Text(
                                        key: const ValueKey(
                                          'sewa-promo-diskon',
                                        ),
                                        'Potongan promo (${PromoService.kodePromo(_appliedPromo)}): '
                                        '-${_formatRupiah(_diskonPromo)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? const Color(0xFF6EE7B7)
                                              : AppColors.success,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                key: const ValueKey('sewa-grand-total'),
                                _formatRupiah(_grandTotal),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: PrimaryButton(
                            label: 'Lanjut pembayaran',
                            isLoading: _isSubmitting,
                            onPressed: _isSubmitting ? null : _submitBooking,
                            fullWidth: true,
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

class _EquipmentCard extends StatelessWidget {
  const _EquipmentCard({
    required this.item,
    required this.qty,
    required this.isDark,
    required this.formatRupiah,
    required this.onAdd,
    required this.onRemove,
  });

  final Map<String, dynamic> item;
  final int qty;
  final bool isDark;
  final String Function(int) formatRupiah;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final price = (item['price'] is num)
        ? (item['price'] as num).toInt()
        : int.tryParse(item['price'].toString()) ?? 0;
    final stock = (item['stock'] is num)
        ? (item['stock'] as num).toInt()
        : int.tryParse(item['stock'].toString()) ?? 0;
    final outOfStock = stock <= 0;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
        boxShadow: isDark ? null : AppShadows.soft(Colors.black),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 92,
                height: 92,
                child: AppNetworkImage(raw: item['image'], fit: BoxFit.cover),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item['name']?.toString() ?? '-',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (qty > 0)
                        StatusBadge(
                          label: '$qty dipilih',
                          tone: BadgeTone.primary,
                          compact: true,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatRupiah(price)} / hari',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFF4ADE80)
                          : AppColors.success,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    outOfStock ? 'Stok habis' : 'Stok tersedia: $stock',
                    style: TextStyle(
                      fontSize: 12,
                      color: outOfStock
                          ? (isDark
                                ? const Color(0xFFF87171)
                                : AppColors.danger)
                          : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _StepperButton(
                        isDark: isDark,
                        icon: LucideIcons.minus,
                        onTap: qty > 0 ? onRemove : null,
                      ),
                      Container(
                        width: 44,
                        alignment: Alignment.center,
                        child: Text(
                          '$qty',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      _StepperButton(
                        isDark: isDark,
                        icon: LucideIcons.plus,
                        filled: true,
                        onTap: outOfStock ? null : onAdd,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.isDark,
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  final bool isDark;
  final IconData icon;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    final bg = filled
        ? (isDark ? const Color(0xFF5EA2E0) : AppColors.primary)
        : (isDark ? AppColors.darkFieldFill : AppColors.fieldFill);
    final fg = filled
        ? (isDark ? const Color(0xFF082033) : Colors.white)
        : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary);
    return Material(
      color: disabled ? bg.withValues(alpha: 0.45) : bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(
            icon,
            size: 18,
            color: disabled ? fg.withValues(alpha: 0.5) : fg,
          ),
        ),
      ),
    );
  }
}
