import 'dart:typed_data';

import 'package:printing/printing.dart';

import '../models/models.dart';
import 'voucher_pdf.dart';

/// Bridges the pure-Dart A4 PDF builder to Android print / share sheets.
class PdfExportService {
  /// Opens the Android system print dialog (which also offers "Save as PDF").
  static Future<bool> printVouchers({
    required List<Voucher> vouchers,
    required VoucherPdfOptions options,
    String siteName = '',
    String packageName = '',
  }) {
    return Printing.layoutPdf(
      onLayout: (format) => buildVoucherPdf(
        vouchers: vouchers,
        options: options,
        siteName: siteName,
        packageName: packageName,
      ),
    );
  }

  /// Creates the PDF and opens the Android share sheet so it can be saved or
  /// sent to Telegram, Drive, email, etc.
  static Future<bool> shareVouchers({
    required List<Voucher> vouchers,
    required VoucherPdfOptions options,
    String siteName = '',
    String packageName = '',
  }) async {
    final Uint8List bytes = await buildVoucherPdf(
      vouchers: vouchers,
      options: options,
      siteName: siteName,
      packageName: packageName,
    );
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return Printing.sharePdf(
      bytes: bytes,
      filename: 'space_rj_vouchers_$stamp.pdf',
    );
  }
}
