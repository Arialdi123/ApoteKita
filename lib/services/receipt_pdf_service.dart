import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/order.dart';
import '../services/auth_service.dart';
import '../widgets/order_widgets.dart';

/// Service pembuat dan pengunduh struk transaksi PDF menggunakan package `pdf` dan `printing`.
class ReceiptPdfService {
  static const List<String> _indonesianMonths = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  /// Memformat tanggal ke bahasa Indonesia, misal: "9 Desember 2026, 22:10 WIB".
  static String formatIndonesianDateTime(DateTime date) {
    final monthName = _indonesianMonths[date.month - 1];
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day} $monthName ${date.year}, $hour:$minute WIB';
  }

  /// Menormalkan karakter non-ASCII umum agar kompatibel dengan font bawaan PDF Helvetica.
  static String sanitizePdfText(String input) {
    return input
        .replaceAll('\u2013', '-') // en-dash
        .replaceAll('\u2014', '-') // em-dash
        .replaceAll('\u2022', '-') // bullet
        .replaceAll('\u00A0', ' ') // non-breaking space
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll(RegExp(r'[^\x20-\x7E\n]'), '');
  }

  /// Menyelesaikan nama pelanggan dari AuthService lokal atau Firestore `users/{userId}`.
  static Future<String> resolveCustomerName(Order order) async {
    final auth = AuthService();
    for (final user in auth.allUsers) {
      if (user.id == order.userId && user.name.trim().isNotEmpty) {
        return user.name.trim();
      }
    }

    final current = auth.currentUser;
    if (current != null &&
        current.id == order.userId &&
        current.name.trim().isNotEmpty) {
      return current.name.trim();
    }

    try {
      if (Firebase.apps.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(order.userId)
            .get();
        final name = doc.data()?['name']?.toString().trim();
        if (name != null && name.isNotEmpty) {
          return name;
        }
      }
    } catch (e) {
      debugPrint('ReceiptPdfService resolveCustomerName notice: $e');
    }

    return order.userId.isNotEmpty ? order.userId : 'Pelanggan ApoteKita';
  }

  static Future<Uint8List?> _tryLoadLogoBytes() async {
    try {
      final data = await rootBundle.load('assets/logo/app_icon.png');
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// Menghasilkan byte dokumen PDF struk transaksi untuk [order].
  static Future<Uint8List> buildReceiptPdfBytes(
    Order order, {
    String? customerName,
    Uint8List? logoBytes,
    bool loadAssetLogo = true,
    bool compress = true,
  }) async {
    final resolvedCustomer =
        (customerName != null && customerName.trim().isNotEmpty)
        ? customerName.trim()
        : await resolveCustomerName(order);
    final resolvedLogo =
        logoBytes ?? (loadAssetLogo ? await _tryLoadLogoBytes() : null);

    final doc = pw.Document(
      title: 'Struk Transaksi ${order.id}',
      author: 'ApoteKita',
      compress: compress,
    );

    final brandGreen = PdfColor.fromHex('#6CE421');
    final brandCyan = PdfColor.fromHex('#0CA9BA');
    final darkText = PdfColor.fromHex('#1E293B');
    final mutedText = PdfColor.fromHex('#64748B');
    final borderGrey = PdfColor.fromHex('#CBD5E1');
    final lightBg = PdfColor.fromHex('#F8FAFC');

    final formattedDate = sanitizePdfText(
      formatIndonesianDateTime(order.createdAt),
    );
    final formattedShipping = order.shippingCost == 0
        ? 'Rp0 (Gratis)'
        : formatRupiah(order.shippingCost);
    final safeOrderId = sanitizePdfText(order.id);
    final safeCustomer = sanitizePdfText(resolvedCustomer);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header Logo + Nama ApoteKita
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: lightBg,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: borderGrey),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Row(
                  children: [
                    if (resolvedLogo != null)
                      pw.Container(
                        width: 44,
                        height: 44,
                        margin: const pw.EdgeInsets.only(right: 12),
                        child: pw.Image(pw.MemoryImage(resolvedLogo)),
                      )
                    else
                      pw.Container(
                        width: 44,
                        height: 44,
                        margin: const pw.EdgeInsets.only(right: 12),
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: brandGreen,
                          borderRadius: pw.BorderRadius.circular(10),
                        ),
                        child: pw.Text(
                          'AK',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          children: [
                            pw.Text(
                              'Apote',
                              style: pw.TextStyle(
                                fontSize: 20,
                                fontWeight: pw.FontWeight.bold,
                                color: brandGreen,
                              ),
                            ),
                            pw.Text(
                              'Kita',
                              style: pw.TextStyle(
                                fontSize: 20,
                                fontWeight: pw.FontWeight.bold,
                                color: brandCyan,
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Struk Pembelian Obat & Layanan Kesehatan',
                          style: pw.TextStyle(fontSize: 10, color: mutedText),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'BUKTI TRANSAKSI',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: brandGreen,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      safeOrderId,
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 18),

          // Informasi Transaksi & Pelanggan
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: borderGrey),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _infoRow(
                  'Nomor Pesanan',
                  safeOrderId,
                  darkText,
                  mutedText,
                  boldValue: true,
                ),
                pw.SizedBox(height: 6),
                _infoRow(
                  'Tanggal Transaksi',
                  formattedDate,
                  darkText,
                  mutedText,
                ),
                pw.SizedBox(height: 6),
                _infoRow(
                  'Nama Pelanggan',
                  safeCustomer,
                  darkText,
                  mutedText,
                  boldValue: true,
                ),
                pw.SizedBox(height: 6),
                _infoRow(
                  'Metode Pengambilan',
                  sanitizePdfText(order.pickupMethod.label),
                  darkText,
                  mutedText,
                ),
                if (order.deliveryAddress != null &&
                    order.deliveryAddress!.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 6),
                  _infoRow(
                    'Alamat Pengiriman',
                    sanitizePdfText(order.deliveryAddress!),
                    darkText,
                    mutedText,
                  ),
                ],
                pw.SizedBox(height: 6),
                _infoRow(
                  'Metode Pembayaran',
                  sanitizePdfText(order.paymentMethod.label),
                  darkText,
                  mutedText,
                ),
                pw.SizedBox(height: 6),
                _infoRow(
                  'Status Pembayaran',
                  sanitizePdfText(order.paymentStatus.label),
                  darkText,
                  mutedText,
                  boldValue: true,
                ),
                pw.SizedBox(height: 6),
                _infoRow(
                  'Status Pesanan',
                  sanitizePdfText(order.orderStatus.label),
                  darkText,
                  mutedText,
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 18),

          pw.Text(
            'Rincian Item Pesanan',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 8),

          // Tabel Item (Qty, Harga, Subtotal)
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: borderGrey, width: 0.7),
            headerDecoration: pw.BoxDecoration(color: lightBg),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
              color: darkText,
            ),
            cellStyle: pw.TextStyle(fontSize: 10, color: darkText),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 7,
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(3.4),
              1: const pw.FlexColumnWidth(0.9),
              2: const pw.FlexColumnWidth(1.6),
              3: const pw.FlexColumnWidth(1.8),
            },
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.center,
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
            },
            headers: const [
              'Nama Obat / Produk',
              'Qty',
              'Harga Satuan',
              'Subtotal',
            ],
            data: order.items.map((item) {
              final unitInfo = item.unit.isNotEmpty
                  ? ' (${sanitizePdfText(item.unit)})'
                  : '';
              return [
                '${sanitizePdfText(item.medicineName)}$unitInfo',
                '${item.quantity}',
                formatRupiah(item.price),
                formatRupiah(item.subtotal),
              ];
            }).toList(),
          ),

          pw.SizedBox(height: 16),

          // Ringkasan Biaya
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: lightBg,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: borderGrey),
            ),
            child: pw.Column(
              children: [
                _summaryRow(
                  'Subtotal Produk',
                  formatRupiah(order.subtotal),
                  darkText,
                ),
                pw.SizedBox(height: 6),
                _summaryRow('Ongkos Kirim', formattedShipping, darkText),
                pw.Divider(color: borderGrey, height: 16),
                _summaryRow(
                  'TOTAL PEMBAYARAN',
                  formatRupiah(order.total),
                  brandGreen,
                  isBold: true,
                  fontSize: 13,
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 22),

          pw.Center(
            child: pw.Text(
              'Terima kasih telah mempercayakan kebutuhan kesehatan Anda kepada ApoteKita.',
              style: pw.TextStyle(
                fontSize: 10,
                color: mutedText,
                fontStyle: pw.FontStyle.italic,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _infoRow(
    String label,
    String value,
    PdfColor darkText,
    PdfColor mutedText, {
    bool boldValue = false,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 140,
          child: pw.Text(
            label,
            style: pw.TextStyle(fontSize: 10.5, color: mutedText),
          ),
        ),
        pw.Text(': ', style: pw.TextStyle(fontSize: 10.5, color: mutedText)),
        pw.Expanded(
          child: pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 10.5,
              color: darkText,
              fontWeight: boldValue ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _summaryRow(
    String label,
    String value,
    PdfColor valueColor, {
    bool isBold = false,
    double fontSize = 11,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: fontSize,
            color: valueColor,
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    );
  }

  /// Mengunduh (Web Chrome) atau membuka dialog cetak/simpan PDF (Android/Desktop) untuk struk [order].
  static Future<void> downloadOrPrintReceipt(Order order) async {
    final bytes = await buildReceiptPdfBytes(order);
    final fileName = 'Struk_${order.id}.pdf';

    if (kIsWeb) {
      // Di Web (Chrome), sharePdf langsung mengunduh file PDF; fallback ke layoutPdf jika diperlukan.
      final shared = await Printing.sharePdf(bytes: bytes, filename: fileName);
      if (!shared) {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
      }
      return;
    }

    // Di Android / mobile, layoutPdf membuka preview PDF bawaan dengan opsi Save as PDF & Print.
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
  }

  /// Menghasilkan byte PDF Laporan & Analitik Admin ApoteKita.
  static Future<Uint8List> buildAdminReportPdfBytes({
    required String periodLabel,
    required int paidRevenue,
    required int unpaidRevenue,
    required int totalOrders,
    required int completedOrders,
    required int totalCustomers,
    required int totalStaff,
    required int lowStockCount,
    required int outOfStockCount,
    required int validatedPrescriptions,
    required int activeConsultations,
    required List<MapEntry<String, int>> topProducts,
    required Map<String, int> paymentBreakdown,
  }) async {
    final doc = pw.Document(
      title: 'Laporan Analitik ApoteKita ($periodLabel)',
      author: 'ApoteKita Admin',
    );

    final brandGreen = PdfColor.fromHex('#6CE421');
    final brandCyan = PdfColor.fromHex('#0CA9BA');
    final darkText = PdfColor.fromHex('#1E293B');
    final mutedText = PdfColor.fromHex('#64748B');
    final borderGrey = PdfColor.fromHex('#CBD5E1');
    final lightBg = PdfColor.fromHex('#F8FAFC');

    final generatedAt = sanitizePdfText(formatIndonesianDateTime(DateTime.now()));
    final safePeriod = sanitizePdfText(periodLabel);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: lightBg,
              borderRadius: pw.BorderRadius.circular(10),
              border: pw.Border.all(color: borderGrey),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'LAPORAN & ANALITIK APOTEKITA',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: brandCyan,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Periode: $safePeriod | Dicetak: $generatedAt',
                  style: pw.TextStyle(fontSize: 10, color: mutedText),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Ringkasan Keuangan & Transaksi',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 8),
          _summaryRow('Pendapatan Lunas', formatRupiah(paidRevenue), brandGreen, isBold: true),
          pw.SizedBox(height: 4),
          _summaryRow('Menunggu Pembayaran', formatRupiah(unpaidRevenue), darkText),
          pw.SizedBox(height: 4),
          _summaryRow('Total Pesanan', '$totalOrders order ($completedOrders selesai)', darkText),
          pw.SizedBox(height: 4),
          _summaryRow('Pelanggan / Staf', '$totalCustomers pelanggan, $totalStaff staf', darkText),
          pw.SizedBox(height: 4),
          _summaryRow('Stok Menipis / Habis', '$lowStockCount menipis, $outOfStockCount habis', darkText),
          pw.SizedBox(height: 4),
          _summaryRow('Aktivitas Apoteker', '$validatedPrescriptions resep divalidasi, $activeConsultations chat', darkText),
          pw.SizedBox(height: 16),
          pw.Text(
            'Performa Produk Terlaris',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 8),
          if (topProducts.isEmpty)
            pw.Text('Belum ada data penjualan produk.', style: pw.TextStyle(fontSize: 10, color: mutedText))
          else
            ...topProducts.map(
              (e) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: _summaryRow(sanitizePdfText(e.key), '${e.value} terjual', darkText),
              ),
            ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Distribusi Metode Pembayaran',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 8),
          ...paymentBreakdown.entries.map(
            (e) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: _summaryRow(sanitizePdfText(e.key), '${e.value} transaksi', darkText),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<void> downloadOrPrintAdminReport({
    required String periodLabel,
    required int paidRevenue,
    required int unpaidRevenue,
    required int totalOrders,
    required int completedOrders,
    required int totalCustomers,
    required int totalStaff,
    required int lowStockCount,
    required int outOfStockCount,
    required int validatedPrescriptions,
    required int activeConsultations,
    required List<MapEntry<String, int>> topProducts,
    required Map<String, int> paymentBreakdown,
  }) async {
    final bytes = await buildAdminReportPdfBytes(
      periodLabel: periodLabel,
      paidRevenue: paidRevenue,
      unpaidRevenue: unpaidRevenue,
      totalOrders: totalOrders,
      completedOrders: completedOrders,
      totalCustomers: totalCustomers,
      totalStaff: totalStaff,
      lowStockCount: lowStockCount,
      outOfStockCount: outOfStockCount,
      validatedPrescriptions: validatedPrescriptions,
      activeConsultations: activeConsultations,
      topProducts: topProducts,
      paymentBreakdown: paymentBreakdown,
    );
    final fileName = 'Laporan_ApoteKita_${DateTime.now().millisecondsSinceEpoch}.pdf';
    if (kIsWeb) {
      final shared = await Printing.sharePdf(bytes: bytes, filename: fileName);
      if (!shared) {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
      }
      return;
    }
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
  }
}
