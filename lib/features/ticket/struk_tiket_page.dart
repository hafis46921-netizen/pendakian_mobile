import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../theme/app_theme.dart';
import '../../services/secure_screen.dart';
import '../../widgets/app_snackbar.dart';
import '../../widgets/custom_button.dart';
import 'struk_tiket_service.dart';

/// Halaman preview & cetak struk e-ticket.
///
/// Pengguna bisa memilih ukuran kertas thermal 58mm atau 80mm, lalu mencetak
/// lewat dialog printer bawaan perangkat atau membagikan file PDF struk.
class StrukTiketPage extends StatefulWidget {
  const StrukTiketPage({super.key, required this.booking});

  final Map<String, dynamic> booking;

  @override
  State<StrukTiketPage> createState() => _StrukTiketPageState();
}

class _StrukTiketPageState extends State<StrukTiketPage> {
  StrukPaperSize _paper = StrukPaperSize.mm80;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    SecureScreen.enable();
  }

  @override
  void dispose() {
    SecureScreen.disable();
    super.dispose();
  }

  String get _fileName {
    final kode =
        (widget.booking['kode_booking'] ?? widget.booking['order_id'])
            ?.toString()
            .trim();
    final safe = (kode == null || kode.isEmpty || kode == 'null')
        ? 'BOOK-${widget.booking['id']}'
        : kode;
    return 'struk-$safe.pdf';
  }

  Future<Uint8List> _build() {
    return StrukTiketService.buildPdf(widget.booking, size: _paper);
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    AppSnackbar.error(context, message);
  }

  Future<void> _cetak() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _build();
      await Printing.layoutPdf(
        name: _fileName,
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      debugPrint('CETAK STRUK ERROR: $e');
      _showMessage('Gagal membuka dialog cetak.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bagikan() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _build();
      await Printing.sharePdf(bytes: bytes, filename: _fileName);
    } catch (e) {
      debugPrint('BAGIKAN STRUK ERROR: $e');
      _showMessage('Gagal membagikan struk.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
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
      appBar: AppBar(title: const Text('Cetak struk')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        size: 18,
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Pilih ukuran kertas struk',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<StrukPaperSize>(
                      segments: const [
                        ButtonSegment(
                          value: StrukPaperSize.mm58,
                          label: Text('58 mm'),
                        ),
                        ButtonSegment(
                          value: StrukPaperSize.mm80,
                          label: Text('80 mm'),
                        ),
                      ],
                      selected: {_paper},
                      showSelectedIcon: false,
                      onSelectionChanged: (selection) {
                        setState(() => _paper = selection.first);
                      },
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: WidgetStatePropertyAll(textPrimary),
                        side: WidgetStatePropertyAll(BorderSide(color: border)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Sesuaikan dengan printer thermal kamu. Preview di bawah '
                    'adalah hasil cetak yang sebenarnya.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: AppRadius.lgRadius,
                    border: Border.all(color: border),
                  ),
                  child: PdfPreview(
                    key: ValueKey(_paper),
                    build: (_) => _build(),
                    pdfFileName: _fileName,
                    allowPrinting: true,
                    allowSharing: true,
                    canChangePageFormat: false,
                    canChangeOrientation: false,
                    canDebug: false,
                    loadingWidget: Center(
                      child: CircularProgressIndicator(
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: 'Bagikan',
                      icon: Icons.share_outlined,
                      variant: AppButtonVariant.outline,
                      onPressed: _busy ? null : _bagikan,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Cetak',
                      icon: Icons.print_rounded,
                      isLoading: _busy,
                      onPressed: _cetak,
                    ),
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
