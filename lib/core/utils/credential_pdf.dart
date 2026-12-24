import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Printable volunteer certificate and creator media pass.

const _ink = PdfColor.fromInt(0xFF16161A);
const _muted = PdfColor.fromInt(0xFF5F6068);
const _red = PdfColor.fromInt(0xFFE31B23);
const _line = PdfColor.fromInt(0xFFE4E4E9);

Future<pw.Document> _document(String title) async {
  Future<pw.Font> font(String weight) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-$weight.ttf'));
  return pw.Document(
    title: title,
    author: 'Rajgir Marathon Organizing Committee',
    theme: pw.ThemeData.withFont(
      base: await font('Regular'),
      bold: await font('SemiBold'),
    ),
  );
}

pw.Widget _fact(String label, String value) => pw.Column(
  children: [
    pw.Text(
      value,
      style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
    ),
    pw.SizedBox(height: 3),
    pw.Text(label, style: const pw.TextStyle(fontSize: 10, color: _muted)),
  ],
);

Future<Uint8List> certificatePdf({
  required String name,
  required String role,
  required String volunteerId,
  required String hours,
  required int shifts,
  required String station,
  required String issuedOn,
}) async {
  final doc = await _document('Certificate of Appreciation - $name');
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Container(
        padding: const pw.EdgeInsets.all(32),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _red, width: 2),
        ),
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              children: [
                pw.Text(
                  'Rajgir Marathon 2027',
                  style: const pw.TextStyle(fontSize: 14, color: _red),
                ),
                pw.SizedBox(height: 10),
                pw.Text(
                  'Certificate of Appreciation',
                  style: pw.TextStyle(
                    fontSize: 32,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
              ],
            ),
            pw.Column(
              children: [
                pw.Text(
                  name,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 12),
                pw.Text(
                  'served as a volunteer in the $role team at the Rajgir Marathon 2027, '
                  'Rajgir, Nalanda, Bihar, on 21 Nov 2027. Thank you for keeping our runners safe and supported.',
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 13,
                    lineSpacing: 4,
                    color: _ink,
                  ),
                ),
              ],
            ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
              children: [
                _fact('Hours served', hours),
                _fact('Shifts', '$shifts'),
                if (station.isNotEmpty)
                  pw.Flexible(child: _fact('Station', station)),
              ],
            ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Certificate $volunteerId\nIssued $issuedOn',
                  style: const pw.TextStyle(fontSize: 10, color: _muted),
                ),
                pw.Text(
                  'Volunteer Coordinator, Rajgir Marathon',
                  style: const pw.TextStyle(fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}

Future<Uint8List> mediaPassPdf({
  required String name,
  required String stageName,
  required String platform,
  required String passNumber,
  required String reference,
  required String clearance,
  required String qr,
}) async {
  final doc = await _document('Media pass $passNumber');
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a6,
      margin: const pw.EdgeInsets.all(14),
      build: (_) => pw.Container(
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: _line)),
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              children: [
                pw.Text(
                  'Rajgir Marathon 2027',
                  style: const pw.TextStyle(fontSize: 10, color: _red),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'PRESS & CREATOR PASS',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
            pw.Column(
              children: [
                pw.Text(
                  name,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  [
                    stageName,
                    '$platform Creator',
                  ].where((s) => s.isNotEmpty).join(' - '),
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ],
            ),
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: qr,
              width: 110,
              height: 110,
            ),
            pw.Column(
              children: [
                pw.Text(
                  passNumber,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(clearance, style: const pw.TextStyle(fontSize: 8)),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Ref: $reference   Valid: Race Weekend 2027',
                  style: const pw.TextStyle(fontSize: 8, color: _muted),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}

/// Opens the phone's print sheet, which can also save the file as a PDF.
Future<void> printPdf(Future<Uint8List> file, String name) async {
  final bytes = await file;
  await Printing.layoutPdf(onLayout: (_) async => bytes, name: '$name.pdf');
}
