import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/models.dart';
import '../utils/formatters.dart';

class VoucherPdfOptions {
  final String header;
  final String footer;
  final bool showPrice;

  const VoucherPdfOptions({
    this.header = 'WiFi Voucher',
    this.footer = 'Thank you for using our WiFi!',
    this.showPrice = true,
  });
}

const int kPdfPerPage = 8;

/// Builds an A4 PDF (8 tear-off vouchers per page, 2 columns × 4 rows).
/// Pure Dart — no Flutter dependency — so it can be unit-tested on a VM.
Future<Uint8List> buildVoucherPdf({
  required List<Voucher> vouchers,
  VoucherPdfOptions options = const VoucherPdfOptions(),
  String siteName = '',
  String packageName = '',
}) async {
  final doc = pw.Document();
  final totalPages = (vouchers.length / kPdfPerPage).ceil().clamp(1, 10000);
  const marginH = 10 * PdfPageFormat.mm;
  const marginTop = 9 * PdfPageFormat.mm;
  const marginBottom = 8 * PdfPageFormat.mm;

  for (var page = 0; page < totalPages; page++) {
    final items = vouchers.skip(page * kPdfPerPage).take(kPdfPerPage).toList();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(
          marginH,
          marginTop,
          marginH,
          marginBottom,
        ),
        build: (ctx) => _buildPage(
          items: items,
          options: options,
          siteName: siteName,
          packageName: packageName,
          pageNo: page + 1,
          pageCount: totalPages,
        ),
      ),
    );
  }
  return doc.save();
}

pw.Widget _buildPage({
  required List<Voucher> items,
  required VoucherPdfOptions options,
  required String siteName,
  required String packageName,
  required int pageNo,
  required int pageCount,
}) {
  final rows = <pw.Widget>[];
  for (var r = 0; r < 4; r++) {
    final leftIndex = r * 2;
    final rightIndex = r * 2 + 1;
    final left = leftIndex < items.length ? items[leftIndex] : null;
    final right = rightIndex < items.length ? items[rightIndex] : null;
    rows.add(
      pw.Expanded(
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Expanded(
              child: left == null ? pw.SizedBox() : _buildTicket(left, options),
            ),
            pw.SizedBox(width: 4 * PdfPageFormat.mm),
            pw.Expanded(
              child: right == null
                  ? pw.SizedBox()
                  : _buildTicket(right, options),
            ),
          ],
        ),
      ),
    );
    if (r < 3) rows.add(pw.SizedBox(height: 4 * PdfPageFormat.mm));
  }

  final subtitleParts = <String>[];
  final safeSite = _pdfSafe(siteName);
  final safePackage = _pdfSafe(packageName);
  if (safeSite.isNotEmpty) subtitleParts.add(safeSite);
  if (safePackage.isNotEmpty) subtitleParts.add(safePackage);
  final safeHeader = _pdfSafe(options.header, fallback: 'WiFi Voucher');
  final safeFooter = _pdfSafe(options.footer);

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  safeHeader,
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromInt(0xFF0F2A5F),
                  ),
                ),
                if (subtitleParts.isNotEmpty) ...[
                  pw.SizedBox(height: 1.2 * PdfPageFormat.mm),
                  pw.Text(
                    subtitleParts.join('  ·  '),
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ],
            ),
          ),
          pw.Text(
            'Page $pageNo / $pageCount',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
      pw.SizedBox(height: 2.5 * PdfPageFormat.mm),
      pw.Container(height: 0.8, color: PdfColor.fromInt(0xFF0F2A5F)),
      pw.SizedBox(height: 4 * PdfPageFormat.mm),
      pw.Expanded(child: pw.Column(children: rows)),
      pw.SizedBox(height: 3 * PdfPageFormat.mm),
      pw.Center(
        child: pw.Text(
          safeFooter,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ),
    ],
  );
}

pw.Widget _buildTicket(Voucher v, VoucherPdfOptions options) {
  final package = _pdfSafe(v.packageName, fallback: 'WiFi Voucher');
  final rawCode = _pdfSafe(v.code, fallback: '-');
  final displayCode = _groupCode(rawCode);
  final codeSize = displayCode.length > 11
      ? 17.0
      : (displayCode.length > 8 ? 19.0 : 21.0);
  final navy = PdfColor.fromInt(0xFF0F2A5F);
  final blue = PdfColor.fromInt(0xFF2563EB);
  final softBlue = PdfColor.fromInt(0xFFEFF6FF);

  return pw.Container(
    padding: const pw.EdgeInsets.fromLTRB(5, 4, 5, 4),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColor.fromInt(0xFFB8C4D9), width: 0.7),
      borderRadius: pw.BorderRadius.circular(2.5 * PdfPageFormat.mm),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 3.5,
                vertical: 1.8,
              ),
              decoration: pw.BoxDecoration(
                color: navy,
                borderRadius: pw.BorderRadius.circular(1.2 * PdfPageFormat.mm),
              ),
              child: pw.Text(
                'KG MASTER',
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 6.8,
                  fontWeight: pw.FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            pw.SizedBox(width: 3),
            pw.Expanded(
              child: pw.Text(
                package,
                textAlign: pw.TextAlign.right,
                maxLines: 1,
                overflow: pw.TextOverflow.clip,
                style: pw.TextStyle(
                  fontSize: 8.5,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 2.2 * PdfPageFormat.mm),
        pw.Container(height: 0.6, color: PdfColor.fromInt(0xFFDCE5F5)),
        pw.Expanded(
          child: pw.Center(
            child: pw.Text(
              displayCode,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: codeSize,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 1.2,
                color: navy,
              ),
            ),
          ),
        ),
        pw.SizedBox(height: 2 * PdfPageFormat.mm),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Validity: ${formatValidityEn(v.timePeriodMinutes)}',
              style: const pw.TextStyle(
                fontSize: 7.2,
                color: PdfColors.grey700,
              ),
            ),
            if (options.showPrice && v.price > 0)
              pw.Text(
                'Price: ${formatNumber(v.price)}',
                style: const pw.TextStyle(
                  fontSize: 7.2,
                  color: PdfColors.grey700,
                ),
              ),
          ],
        ),
        pw.SizedBox(height: 2 * PdfPageFormat.mm),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2.2),
          decoration: pw.BoxDecoration(
            color: softBlue,
            borderRadius: pw.BorderRadius.circular(1.5 * PdfPageFormat.mm),
          ),
          child: pw.Text(
            'Connect to WiFi and enter this code',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 6.8,
              color: blue,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The built-in PDF fonts only cover Latin text. Strip anything else so a
/// Myanmar / emoji package or site name can never make PDF generation fail.
String _pdfSafe(String input, {String fallback = ''}) {
  final buf = StringBuffer();
  var lastWasSpace = false;
  for (final rune in input.runes) {
    if (rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D) {
      if (!lastWasSpace) buf.write(' ');
      lastWasSpace = true;
    } else if (rune >= 0x21 && rune <= 0x7E) {
      buf.writeCharCode(rune);
      lastWasSpace = false;
    }
  }
  final out = buf.toString().trim();
  return out.isEmpty ? fallback : out;
}

/// Visual grouping only — copied / typed voucher codes stay unchanged.
String _groupCode(String code) {
  final c = code.trim();
  if (c.contains(' ') || c.contains('-')) return c;
  if (c.length == 8) return '${c.substring(0, 4)} ${c.substring(4)}';
  if (c.length == 6) return '${c.substring(0, 3)} ${c.substring(3)}';
  if (c.length >= 9 && c.length.isOdd) {
    final mid = c.length ~/ 2;
    return '${c.substring(0, mid)} ${c.substring(mid)}';
  }
  return c;
}
