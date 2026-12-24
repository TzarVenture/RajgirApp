import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/certificate_model.dart';
import '../../models/race_entry_rules.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';

/// PDFs a runner can print or save: certificate, payment receipt and the confirmation pass.
class RunnerDocuments {
  static const _ink = PdfColor.fromInt(0xFF111827);
  static const _body = PdfColor.fromInt(0xFF374151);
  static const _muted = PdfColor.fromInt(0xFF4B5563);
  static const _line = PdfColor.fromInt(0xFFE2E8F0);
  static const _red = PdfColor.fromInt(0xFFE31B23);
  static const _gold = PdfColor.fromInt(0xFFB7791F);

  static final _money = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static String money(num amount) => _money.format(amount);

  /// Opens the phone's print sheet, which can also save the PDF.
  static Future<void> printPdf(String name, Future<Uint8List> Function() pdf) =>
      Printing.layoutPdf(onLayout: (_) => pdf(), name: name);

  static Future<pw.Document> _document(String title) async {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Inter-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Inter-SemiBold.ttf'),
    );
    return pw.Document(
      title: title,
      author: RunnerEventInfo.organizerLegalName,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
  }

  static pw.TextStyle _t(
    double size, {
    PdfColor color = _body,
    bool bold = false,
    double? spacing,
  }) => pw.TextStyle(
    fontSize: size,
    color: color,
    fontWeight: bold ? pw.FontWeight.bold : null,
    letterSpacing: spacing,
  );

  static Future<pw.ImageProvider?> _logo() async {
    try {
      final data = await rootBundle.load('assets/images/rajgir_new_logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> certificate(CertificateData c) async {
    final doc = await _document('${c.heading} - ${c.recipient}');
    final logo = await _logo();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => pw.Container(
          padding: const pw.EdgeInsets.all(5),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _gold, width: 2.5),
          ),
          child: pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 48,
              vertical: 24,
            ),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFFFFBF2),
              border: pw.Border.all(color: _gold, width: 0.8),
            ),
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  children: [
                    if (logo != null) pw.Image(logo, height: 48),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      RunnerEventInfo.eventName,
                      style: _t(12, color: _gold, bold: true, spacing: 1),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(c.heading, style: _t(32, color: _ink, bold: true)),
                    pw.SizedBox(height: 16),
                    pw.Text('This is to certify that', style: _t(12)),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      c.recipient,
                      textAlign: pw.TextAlign.center,
                      style: _t(30, color: _red, bold: true),
                    ),
                    pw.SizedBox(height: 10),
                    pw.RichText(
                      textAlign: pw.TextAlign.center,
                      text: pw.TextSpan(
                        style: _t(13),
                        children: [
                          pw.TextSpan(text: '${c.action} '),
                          pw.TextSpan(
                            text: c.race,
                            style: _t(13, color: _ink, bold: true),
                          ),
                          pw.TextSpan(text: ' ${c.place}'),
                        ],
                      ),
                    ),
                  ],
                ),
                if (c.highlights.isNotEmpty)
                  pw.Row(
                    children: [
                      for (final h in c.highlights)
                        pw.Expanded(
                          child: pw.Container(
                            margin: const pw.EdgeInsets.symmetric(
                              horizontal: 5,
                            ),
                            padding: const pw.EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 6,
                            ),
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              border: pw.Border.all(
                                color: const PdfColor.fromInt(0xFFF3DFA8),
                              ),
                              borderRadius: pw.BorderRadius.circular(6),
                            ),
                            child: pw.Column(
                              children: [
                                pw.Text(
                                  h.label,
                                  textAlign: pw.TextAlign.center,
                                  style: _t(9, color: _muted),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  h.value,
                                  style: _t(17, color: _ink, bold: true),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'Certificate ID: ${c.id}',
                          style: _t(9, color: _muted),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Issued: ${c.issuedOn}',
                          style: _t(9, color: _muted),
                        ),
                      ],
                    ),
                    pw.Column(
                      children: [
                        pw.Container(width: 160, height: 0.8, color: _muted),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          CertificateData.signatory,
                          style: _t(9, bold: true),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return doc.save();
  }

  static pw.Widget _amount(String label, String value, {bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 5),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(
                label,
                style: _t(bold ? 12 : 10.5, color: _ink, bold: bold),
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Text(
              value,
              style: _t(bold ? 12 : 10.5, color: _ink, bold: bold),
            ),
          ],
        ),
      );

  static Future<Uint8List> receipt(RunnerRegistration reg) async {
    final doc = await _document('Receipt ${reg.registrationNumber}');
    final gst = GstBreakdown.compute(reg.netAmount, reg.state);
    final discount = reg.discountAmount ?? 0;
    pw.Widget rule() => pw.Divider(color: _line, height: 18);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Official Payment Receipt',
              style: _t(20, color: _ink, bold: true),
            ),
            pw.SizedBox(height: 16),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        RunnerEventInfo.organizerLegalName,
                        style: _t(12, color: _ink, bold: true),
                      ),
                      pw.Text(
                        RunnerEventInfo.organizerAddress,
                        style: _t(10, color: _muted),
                      ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Receipt no.', style: _t(9, color: _muted)),
                    pw.Text(
                      reg.registrationNumber,
                      style: _t(12, color: _ink, bold: true),
                    ),
                    pw.Text(
                      istDay(reg.createdAt) ?? '',
                      style: _t(10, color: _muted),
                    ),
                  ],
                ),
              ],
            ),
            rule(),
            pw.Text(
              'Billed to: ${reg.fullName} (${reg.city}, ${reg.state} ${reg.pincode})',
              style: _t(10.5),
            ),
            pw.Text('Place of supply: ${reg.state}', style: _t(10.5)),
            rule(),
            _amount(
              'Race entry: ${reg.distance} ${reg.raceTitle}',
              money(reg.baseFee),
            ),
            for (final a in reg.selectedAddons)
              _amount(a.title, money(a.price)),
            if (discount > 0)
              _amount(
                'Discount${(reg.couponCode ?? '').isEmpty ? '' : ' (${reg.couponCode})'}',
                '-${money(discount)}',
              ),
            rule(),
            _amount('Taxable value', money(gst.taxable)),
            for (final l in gst.lines) _amount(l.label, money(l.amount)),
            rule(),
            _amount('Total (incl. GST)', money(reg.netAmount), bold: true),
            pw.SizedBox(height: 14),
            pw.Text(
              'Status: confirmed. ${GstBreakdown.note}',
              style: _t(9, color: _muted),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  static String qrPayload(RunnerRegistration reg) =>
      'RAJGIR-MARATHON:${reg.registrationNumber}:${reg.qrCodeToken ?? ''}';

  static Future<Uint8List> pass(RunnerRegistration reg) async {
    final doc = await _document('Runner pass ${reg.registrationNumber}');
    pw.Widget detail(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: _t(9, color: _muted)),
          pw.SizedBox(height: 2),
          pw.Text(value, style: _t(12, color: _ink, bold: true)),
        ],
      ),
    );
    final hasQr = (reg.qrCodeToken ?? '').isNotEmpty;
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (_) => pw.Container(
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _line)),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.all(18),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: _red, width: 3),
                  ),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            RunnerEventInfo.eventName,
                            style: _t(15, color: _ink, bold: true),
                          ),
                          pw.Text(
                            'Official digital runner pass',
                            style: _t(10, color: _muted),
                          ),
                        ],
                      ),
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'Registration no.',
                          style: _t(9, color: _muted),
                        ),
                        pw.Text(
                          reg.registrationNumber,
                          style: _t(13, color: _red, bold: true),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(18),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          detail('Runner name', reg.fullName),
                          detail(
                            'Race category',
                            '${reg.distance} ${reg.raceTitle}',
                          ),
                          detail('Name on bib', reg.bibName.toUpperCase()),
                          detail(
                            'Blood group and jersey',
                            '${reg.bloodGroup} | Size ${reg.tshirtSize}',
                          ),
                          detail(
                            'Venue and date',
                            'Rajgir, Bihar | ${RunnerEventInfo.raceDateDisplay}',
                          ),
                          detail(
                            'Fee paid and status',
                            '${money(reg.netAmount)} | Confirmed',
                          ),
                        ],
                      ),
                    ),
                    if (hasQr)
                      pw.Column(
                        children: [
                          pw.BarcodeWidget(
                            barcode: pw.Barcode.qrCode(),
                            data: qrPayload(reg),
                            width: 130,
                            height: 130,
                          ),
                          pw.SizedBox(height: 6),
                          pw.Text('Scan at expo bib desk', style: _t(9)),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return doc.save();
  }
}
