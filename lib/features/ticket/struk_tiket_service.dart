import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Ukuran kertas struk thermal yang didukung.
enum StrukPaperSize {
  mm58('58 mm', 58),
  mm80('80 mm', 80);

  const StrukPaperSize(this.label, this.millimeters);

  final String label;
  final double millimeters;

  double get width => millimeters * PdfPageFormat.mm;
}

/// Membuat struk e-ticket pendakian dalam bentuk PDF.
///
/// Struk sengaja dibuat gaya printer thermal (monospace, garis putus-putus,
/// QR code) supaya bisa dicetak ke printer struk 58mm maupun 80mm.
class StrukTiketService {
  StrukTiketService._();

  static const PdfColor _ink = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _blue = PdfColor.fromInt(0xFF0F4C81);
  static const PdfColor _muted = PdfColor.fromInt(0xFF475569);

  static Future<Uint8List> buildPdf(
    Map<String, dynamic> booking, {
    required StrukPaperSize size,
  }) async {
    final narrow = size == StrukPaperSize.mm58;
    final rented = _rentedEquipment(booking);
    final diskon = _parsePrice(booking['diskon']);
    final kodePromo = _textOr(
      booking['kode_promo'] ??
          (booking['promo'] is Map ? booking['promo']['kode_promo'] : null),
      '',
    );
    final subtotal = _parsePrice(booking['total_price']) + diskon;

    final baseSize = narrow ? 7.2 : 8.4;
    final smallSize = narrow ? 6.4 : 7.4;
    final labelWidth = (narrow ? 20 : 25) * PdfPageFormat.mm;
    final qrSize = narrow ? 96.0 : 124.0;

    // Tinggi struk menyesuaikan jumlah alat yang disewa agar tidak ada
    // halaman kosong di bagian bawah kertas.
    final fixedHeightMm = narrow ? 140.0 : 152.0;
    final promoHeightMm = diskon > 0 ? (narrow ? 8.0 : 9.0) : 0.0;
    final perItemMm = narrow ? 4.4 : 4.8;
    final height =
        (fixedHeightMm + promoHeightMm + rented.length * perItemMm) *
        PdfPageFormat.mm;

    final kodeBooking = _kodeBooking(booking);
    final status = _statusLabel(booking['status']?.toString());

    final doc = pw.Document(
      compress: true,
      theme: pw.ThemeData.withFont(base: pw.Font.courier()),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(size.width, height),
        margin: pw.EdgeInsets.symmetric(
          horizontal: (narrow ? 4 : 5) * PdfPageFormat.mm,
          vertical: 4 * PdfPageFormat.mm,
        ),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                'SUMMITGO',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: narrow ? 13 : 16,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 1.5,
                  color: _blue,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'E-TICKET PENDAKIAN',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: smallSize,
                  letterSpacing: 1,
                  color: _muted,
                ),
              ),
              pw.SizedBox(height: 6),
              _dashedDivider(),
              pw.SizedBox(height: 6),
              _infoRow(
                'No. booking',
                kodeBooking,
                width: labelWidth,
                fontSize: baseSize,
                bold: true,
              ),
              _infoRow(
                'Status',
                status,
                width: labelWidth,
                fontSize: baseSize,
              ),
              _infoRow(
                'Gunung',
                _textOr(booking['gunung'], 'SummitGo'),
                width: labelWidth,
                fontSize: baseSize,
              ),
              _infoRow(
                'Basecamp',
                _textOr(booking['basecamp'], '-'),
                width: labelWidth,
                fontSize: baseSize,
              ),
              _infoRow(
                'Jadwal',
                _jadwal(booking),
                width: labelWidth,
                fontSize: baseSize,
              ),
              _infoRow(
                'Durasi',
                '${_textOr(booking['durasi'], '-')} hari',
                width: labelWidth,
                fontSize: baseSize,
              ),
              _infoRow(
                'Pendaki',
                '${_textOr(booking['jumlah_pendaki'], '1')} orang',
                width: labelWidth,
                fontSize: baseSize,
              ),
              pw.SizedBox(height: 6),
              _dashedDivider(),
              pw.SizedBox(height: 6),
              pw.Text(
                'ALAT DISEWA',
                style: pw.TextStyle(
                  fontSize: smallSize,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.4,
                  color: _muted,
                ),
              ),
              pw.SizedBox(height: 4),
              if (rented.isEmpty)
                pw.Text(
                  '- Tidak ada alat disewa -',
                  style: pw.TextStyle(fontSize: smallSize, color: _muted),
                )
              else
                ...rented.map(
                  (item) => pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 3),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            _equipmentName(item),
                            style: pw.TextStyle(fontSize: baseSize),
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Text(
                          'x${_equipmentQty(item)}',
                          style: pw.TextStyle(
                            fontSize: baseSize,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              pw.SizedBox(height: 5),
              _dashedDivider(),
              pw.SizedBox(height: 6),
              if (diskon > 0) ...[
                _infoRow(
                  'Subtotal',
                  _rupiah(subtotal),
                  width: labelWidth,
                  fontSize: baseSize,
                ),
                _infoRow(
                  kodePromo.isEmpty ? 'Potongan promo' : 'Promo $kodePromo',
                  '- ${_rupiah(diskon)}',
                  width: labelWidth,
                  fontSize: baseSize,
                ),
                pw.SizedBox(height: 3),
              ],
              pw.Row(
                children: [
                  pw.Text(
                    'TOTAL',
                    style: pw.TextStyle(
                      fontSize: narrow ? 9 : 10.5,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                  pw.Spacer(),
                  pw.Text(
                    _rupiah(booking['total_price']),
                    style: pw.TextStyle(
                      fontSize: narrow ? 9 : 10.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              _dashedDivider(),
              pw.SizedBox(height: 10),
              pw.Center(
                child: pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: kodeBooking,
                  width: qrSize,
                  height: qrSize,
                  drawText: false,
                  color: _ink,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                kodeBooking,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: narrow ? 8 : 9.5,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                'Tunjukkan struk ini ke petugas basecamp saat check-in.',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: smallSize,
                  color: _muted,
                  lineSpacing: 1.5,
                ),
              ),
              pw.SizedBox(height: 8),
              _dashedDivider(),
              pw.SizedBox(height: 6),
              pw.Text(
                'Dicetak: ${_timestamp()}',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: smallSize, color: _muted),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Terima kasih & selamat mendaki!',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: smallSize, color: _muted),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _infoRow(
    String label,
    String value, {
    required double width,
    required double fontSize,
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: width,
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: fontSize, color: _muted),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: fontSize,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _dashedDivider() {
    return pw.LayoutBuilder(
      builder: (context, constraints) {
        const dash = 3.0;
        const gap = 2.0;
        final maxWidth = constraints?.maxWidth ?? 0;
        final count = (maxWidth / (dash + gap)).floor();
        return pw.Row(
          children: List.generate(
            count,
            (_) => pw.Container(
              width: dash,
              height: 1,
              color: _ink,
              margin: const pw.EdgeInsets.only(right: gap),
            ),
          ),
        );
      },
    );
  }

  static String _kodeBooking(Map<String, dynamic> booking) {
    return _textOr(
      booking['kode_booking'] ?? booking['order_id'],
      'BOOK-${booking['id']}',
    );
  }

  static String _jadwal(Map<String, dynamic> booking) {
    final naik = _formatTanggal(booking['date']);
    final rawTurun = booking['tanggal_turun']?.toString();
    if (rawTurun == null || rawTurun.isEmpty || rawTurun == 'null') {
      return naik;
    }
    return '$naik - ${_formatTanggal(rawTurun)}';
  }

  static String _formatTanggal(dynamic raw) {
    final text = _textOr(raw, '-');
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return text;
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${parsed.day.toString().padLeft(2, '0')} '
        '${bulan[parsed.month - 1]} ${parsed.year}';
  }

  static String _timestamp() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(now.day)}/${two(now.month)}/${now.year} '
        '${two(now.hour)}:${two(now.minute)}';
  }

  static String _rupiah(dynamic raw) {
    final value = _parsePrice(raw);
    final str = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      final remaining = str.length - i;
      buffer.write(str[i]);
      if (remaining > 1 && remaining % 3 == 1) buffer.write('.');
    }
    return 'Rp $buffer';
  }

  static int _parsePrice(dynamic raw) {
    if (raw is num) return raw.toInt();
    final value = raw?.toString().trim() ?? '';
    if (value.isEmpty) return 0;

    final parsed = double.tryParse(value);
    if (parsed != null) return parsed.toInt();

    final clean = value.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(clean) ?? 0;
  }

  static List<Map<String, dynamic>> _rentedEquipment(
    Map<String, dynamic> booking,
  ) {
    final raw =
        booking['detail_sewa'] ??
        booking['detailSewa'] ??
        booking['rented_equipment'] ??
        booking['rented_equipments'] ??
        booking['alat_sewa'] ??
        booking['rented_items'] ??
        booking['equipment'] ??
        booking['items'];
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((e) {
      final map = Map<String, dynamic>.from(e);
      final peralatan = map['peralatan'];
      if (peralatan is Map) {
        final alat = Map<String, dynamic>.from(peralatan);
        final nama = alat['nama_alat'] ?? alat['nama'] ?? alat['name'];
        if (nama != null) map['nama'] ??= nama;
      }
      final namaAlat = map['nama_alat'] ?? map['nama'];
      if (namaAlat != null) map['nama'] ??= namaAlat;
      final qty = map['jumlah'] ?? map['quantity'] ?? map['qty'];
      if (qty != null) map['qty'] ??= qty;
      return map;
    }).toList();
  }

  static String _equipmentName(Map<String, dynamic> item) {
    final peralatan = item['peralatan'];
    final nested = peralatan is Map
        ? Map<String, dynamic>.from(peralatan)
        : const <String, dynamic>{};
    return _textOr(
      item['nama'] ??
          item['nama_alat'] ??
          item['name'] ??
          item['equipment_name'] ??
          item['alat'] ??
          nested['nama_alat'] ??
          nested['nama'] ??
          nested['name'],
      'Alat',
    );
  }

  static String _equipmentQty(Map<String, dynamic> item) {
    return _textOr(
      item['qty'] ?? item['jumlah'] ?? item['quantity'] ?? item['jml'],
      '1',
    );
  }

  static String _textOr(dynamic value, String fallback) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty || text == 'null') return fallback;
    return text;
  }

  static String _statusLabel(String? status) {
    switch (status?.toLowerCase()) {
      case 'checkin':
        return 'Check-in';
      case 'completed':
        return 'Selesai';
      case 'confirmed':
        return 'Dikonfirmasi';
      case 'approved':
        return 'Disetujui';
      case 'pending':
        return 'Menunggu';
      case 'cancelled':
        return 'Dibatalkan';
      case 'rejected':
        return 'Ditolak';
      case 'paid':
        return 'Lunas';
      default:
        return _textOr(status, 'Status');
    }
  }
}
