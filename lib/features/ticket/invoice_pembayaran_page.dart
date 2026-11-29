import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api_config.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_badge.dart';

class InvoicePembayaranPage extends StatefulWidget {
  const InvoicePembayaranPage({super.key});

  @override
  State<InvoicePembayaranPage> createState() => _InvoicePembayaranPageState();
}

class _InvoicePembayaranPageState extends State<InvoicePembayaranPage>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _bookingData;
  bool _isCreatingPayment = false;
  bool _isCheckingStatus = false;
  bool _argsLoaded = false;
  bool _hasOpenedPayment = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_argsLoaded) return;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _bookingData = Map<String, dynamic>.from(args);
    } else {
      _bookingData = <String, dynamic>{};
    }
    _argsLoaded = true;

    final status = _bookingData?['status']?.toString().toLowerCase() ?? 'pending';
    final orderId = _bookingData?['order_id']?.toString();
    if (status == 'pending' && orderId != null && orderId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkPaymentStatus(showFeedback: false);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _hasOpenedPayment) {
      _checkPaymentStatus(showFeedback: false);
    }
  }

  Future<void> _checkPaymentStatus({bool showFeedback = true}) async {
    final bookingId = _bookingData?['id'];
    if (bookingId == null || _isCheckingStatus) return;

    final status = _bookingData?['status']?.toString().toLowerCase() ?? 'pending';
    if (status == 'confirmed' || status == 'completed') return;

    setState(() => _isCheckingStatus = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/user/bookings/$bookingId/payment-status'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final bookingStatus =
            data is Map ? data['booking_status']?.toString().toLowerCase() : null;
        final txStatus =
            data is Map ? data['transaction_status']?.toString().toLowerCase() : null;

        setState(() {
          final merged = <String, dynamic>{...?_bookingData};
          if (bookingStatus != null && bookingStatus.isNotEmpty) {
            merged['status'] = bookingStatus;
          }
          if (txStatus != null && txStatus.isNotEmpty) {
            merged['transaction_status'] = txStatus;
          }
          _bookingData = merged;
          _isCheckingStatus = false;
        });

        if (showFeedback) {
          final latest = _bookingData?['status']?.toString().toLowerCase();
          if (latest == 'confirmed' || latest == 'completed') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Pembayaran berhasil dikonfirmasi.')),
            );
          } else if (latest == 'cancelled' || latest == 'expired') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Pembayaran tidak berhasil atau kedaluwarsa.'),
                backgroundColor: Colors.red,
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Pembayaran masih menunggu konfirmasi.')),
            );
          }
        }
      } else {
        setState(() => _isCheckingStatus = false);
        if (showFeedback) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_apiErrorMessage(response, fallback: 'Gagal mengecek status pembayaran')),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCheckingStatus = false);
      if (showFeedback) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengecek status pembayaran: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _mulaiPembayaran(String? snapToken) async {
    if (snapToken == null || snapToken.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Token pembayaran tidak ditemukan"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final Uri url = Uri.parse(
      "https://app.sandbox.midtrans.com/snap/v2/vtweb/$snapToken",
    );

    try {
      _hasOpenedPayment = true;
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Gagal membuka halaman pembayaran: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _apiErrorMessage(
    http.Response response, {
    String fallback = 'Gagal membuat pembayaran',
  }) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}
    return '$fallback (${response.statusCode})';
  }

  Future<void> _buatPembayaran() async {
    final bookingId = _bookingData?['id'];
    if (bookingId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ID booking tidak ditemukan.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isCreatingPayment = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token') ?? '';

      final rawPendingItems = _bookingData?['pending_items'];
      final items = rawPendingItems is List
          ? rawPendingItems
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
          : <Map<String, dynamic>>[];

      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/user/bookings/$bookingId/pay'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'items': items}),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final payData = jsonDecode(response.body);
        final merged = <String, dynamic>{...?_bookingData};
        if (payData is Map && payData['data'] is Map) {
          merged.addAll(Map<String, dynamic>.from(payData['data']));
        }
        if (payData is Map && payData['snap_token'] != null) {
          merged['snap_token'] = payData['snap_token'];
        }
        if (payData is Map && payData['redirect_url'] != null) {
          merged['redirect_url'] = payData['redirect_url'];
        }

        setState(() {
          _bookingData = merged;
          _isCreatingPayment = false;
        });

        final snapToken = merged['snap_token']?.toString();
        if (snapToken != null && snapToken.isNotEmpty) {
          await _mulaiPembayaran(snapToken);
        }
      } else {
        setState(() => _isCreatingPayment = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_apiErrorMessage(response)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCreatingPayment = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat pembayaran: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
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

  BadgeTone _statusTone(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
      case 'settlement':
      case 'success':
      case 'confirmed':
      case 'completed':
        return BadgeTone.success;
      case 'pending':
        return BadgeTone.warning;
      case 'cancel':
      case 'cancelled':
      case 'expire':
      case 'expired':
      case 'failed':
      case 'deny':
        return BadgeTone.danger;
      default:
        return BadgeTone.info;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
        return 'PEMBAYARAN BERHASIL';
      case 'completed':
        return 'SELESAI';
      case 'cancelled':
        return 'DIBATALKAN';
      case 'expired':
        return 'KEDALUWARSA';
      case 'failed':
      case 'deny':
        return 'GAGAL';
      default:
        return status.toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bookingData = _bookingData ?? <String, dynamic>{};

    final String orderId =
        bookingData['order_id']?.toString() ??
        'SG-${DateTime.now().millisecondsSinceEpoch}';

    final String status = bookingData['status']?.toString() ?? 'pending';
    final String? snapToken = bookingData['snap_token']?.toString();
    final bookingId = bookingData['id'];
    final normalizedStatus = status.toLowerCase();
    final isSuccess =
        normalizedStatus == 'confirmed' || normalizedStatus == 'completed';
    final isFailed = normalizedStatus == 'cancelled' ||
        normalizedStatus == 'expired' ||
        normalizedStatus == 'failed' ||
        normalizedStatus == 'deny';

    int totalPrice = 0;
    if (bookingData['total_price'] != null) {
      var priceRaw = bookingData['total_price'];
      if (priceRaw is num) {
        totalPrice = priceRaw.toInt();
      } else {
        totalPrice = double.tryParse(priceRaw.toString())?.toInt() ?? 0;
      }
    }

    final bool hasSnapToken = snapToken != null && snapToken.isNotEmpty;
    final bool canCreatePayment =
        !hasSnapToken && normalizedStatus == 'pending' && bookingId != null;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        title: Text(isSuccess ? 'Pembayaran berhasil' : 'Instruksi pembayaran'),
        centerTitle: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isSuccess) _buildSuccessBanner(isDark, totalPrice),
              if (isSuccess) const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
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
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.primary.withOpacity(0.18)
                                : AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            LucideIcons.receipt,
                            color: isDark
                                ? const Color(0xFF5EA2E0)
                                : AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total pembayaran',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatRupiah(totalPrice),
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Divider(
                      height: 1,
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                    ),
                    const SizedBox(height: 14),
                    _InfoRow(isDark: isDark, label: 'Order ID', value: orderId),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Status booking',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                        StatusBadge(
                          label: _statusLabel(status),
                          tone: _statusTone(status),
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Detail pembayaran',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.surface,
                  borderRadius: AppRadius.lgRadius,
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.border,
                  ),
                ),
                child: Column(
                  children: [
                    _InfoRow(
                      isDark: isDark,
                      label: 'Metode pembayaran',
                      value: 'Midtrans online gateway',
                    ),
                    const SizedBox(height: 10),
                    _InfoRow(
                      isDark: isDark,
                      label: 'Cakupan',
                      value: 'Tiket pendakian + sewa alat',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSuccess
                      ? AppColors.success.withOpacity(isDark ? 0.14 : 0.1)
                      : isFailed
                          ? AppColors.danger.withOpacity(isDark ? 0.14 : 0.1)
                          : AppColors.accent.withOpacity(isDark ? 0.14 : 0.1),
                  borderRadius: AppRadius.mdRadius,
                  border: Border.all(
                    color: isSuccess
                        ? AppColors.success.withOpacity(0.35)
                        : isFailed
                            ? AppColors.danger.withOpacity(0.35)
                            : AppColors.accent.withOpacity(0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      isSuccess
                          ? LucideIcons.checkCircle2
                          : isFailed
                              ? LucideIcons.alertCircle
                              : LucideIcons.info,
                      size: 18,
                      color: isSuccess
                          ? (isDark ? const Color(0xFF6EE7B7) : AppColors.success)
                          : isFailed
                              ? (isDark ? const Color(0xFFFCA5A5) : AppColors.danger)
                              : (isDark
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFB45309)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isSuccess
                            ? 'Pembayaran kamu sudah terkonfirmasi. Booking ini bisa kamu cek di Riwayat Pemesanan.'
                            : isFailed
                                ? 'Pembayaran gagal, dibatalkan, atau kedaluwarsa. Silakan cek Riwayat Pemesanan untuk detail booking.'
                                : 'Setelah membayar di Midtrans, kembali ke aplikasi lalu tekan "Cek status pembayaran" jika status belum berubah.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (isSuccess)
                PrimaryButton(
                  label: 'Lihat riwayat pemesanan',
                  icon: LucideIcons.history,
                  onPressed: () {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/main-history',
                      (route) => false,
                    );
                  },
                )
              else if (isFailed)
                PrimaryButton(
                  label: 'Lihat riwayat pemesanan',
                  icon: LucideIcons.history,
                  onPressed: () {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/main-history',
                      (route) => false,
                    );
                  },
                )
              else ...[
                if (hasSnapToken)
                  PrimaryButton(
                    label: kIsWeb
                        ? 'Bayar sekarang (Snap Web)'
                        : 'Bayar sekarang',
                    icon: LucideIcons.creditCard,
                    onPressed: _isCreatingPayment || _isCheckingStatus
                        ? null
                        : () => _mulaiPembayaran(snapToken),
                  )
                else if (canCreatePayment)
                  PrimaryButton(
                    label: 'Buat pembayaran',
                    icon: LucideIcons.creditCard,
                    isLoading: _isCreatingPayment,
                    onPressed: _isCreatingPayment ? null : _buatPembayaran,
                  )
                else
                  PrimaryButton(
                    label: 'Bayar sekarang',
                    icon: LucideIcons.creditCard,
                    onPressed: null,
                  ),
                if (!hasSnapToken && canCreatePayment) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Token pembayaran belum tersedia. Tekan "Buat pembayaran" untuk membuat tautan Midtrans.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Cek status pembayaran',
                  icon: LucideIcons.refreshCcw,
                  variant: AppButtonVariant.outline,
                  isLoading: _isCheckingStatus,
                  onPressed: _isCheckingStatus
                      ? null
                      : () => _checkPaymentStatus(showFeedback: true),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Lihat riwayat pemesanan',
                  icon: LucideIcons.history,
                  variant: AppButtonVariant.outline,
                  onPressed: () {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/main-history',
                      (route) => false,
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessBanner(bool isDark, int totalPrice) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF065F46), const Color(0xFF047857)]
              : [const Color(0xFF059669), const Color(0xFF10B981)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadius.lgRadius,
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.checkCircle2,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Pembayaran Berhasil',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pembayaran sebesar ${_formatRupiah(totalPrice)} sudah dikonfirmasi.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Colors.white.withOpacity(0.92),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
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
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
