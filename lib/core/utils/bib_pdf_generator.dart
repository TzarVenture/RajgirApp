import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';

/// Generates an A4 PDF containing the front & back of the runner's Digital Bib Pass
/// along with the verified Expo QR code and pickup instructions.
class BibPdfGenerator {
  static Future<Uint8List> buildPdfBytes(
    RunnerRegistration reg,
    RunnerCategoryOps ops,
  ) async {
    final doc = pw.Document(
      title: 'Digital Bib Pass - ${reg.registrationNumber}',
      author: RunnerEventInfo.organizerLegalName,
    );

    final isPaid =
        reg.paymentStatus == 'CONFIRMED' &&
        reg.qrCodeToken != null &&
        reg.qrCodeToken!.isNotEmpty;
    final qrPayload =
        'RAJGIR-MARATHON:${reg.registrationNumber}:${reg.qrCodeToken ?? ''}';
    final bibLabel = (reg.bibNumber != null && reg.bibNumber!.isNotEmpty)
        ? reg.bibNumber!
        : 'TBA';
    final hasNotes =
        reg.medicalNotes != null && reg.medicalNotes!.trim().isNotEmpty;

    final accentColor = PdfColor.fromInt(ops.bibColor.toARGB32());
    final accentInk = PdfColor.fromInt(ops.bibInk.toARGB32());
    const obsidian = PdfColor.fromInt(0xFF111827);
    const charcoal = PdfColor.fromInt(0xFF1F2937);
    const slate = PdfColor.fromInt(0xFF4B5563);
    const border = PdfColor.fromInt(0xFFE2E8F0);
    const crimson = PdfColor.fromInt(0xFFE51922);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Page Header
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      RunnerEventInfo.eventName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        color: obsidian,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Digital Bib Pass & Expo Kit Pickup',
                      style: const pw.TextStyle(fontSize: 11, color: slate),
                    ),
                  ],
                ),
                pw.Text(
                  reg.registrationNumber,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: crimson,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // FRONT OF BIB
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: border, width: 1.2),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    color: accentColor,
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          RunnerEventInfo.eventName.toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: accentInk,
                          ),
                        ),
                        pw.Text(
                          reg.distance,
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: accentInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 34,
                    ),
                    child: pw.Column(
                      children: [
                        pw.Text(
                          bibLabel,
                          style: pw.TextStyle(
                            fontSize: 52,
                            fontWeight: pw.FontWeight.bold,
                            color: obsidian,
                          ),
                        ),
                        pw.SizedBox(height: 6),
                        pw.Text(
                          reg.bibName.toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                            color: charcoal,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(top: pw.BorderSide(color: border)),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          reg.raceTitle,
                          style: const pw.TextStyle(fontSize: 10, color: slate),
                        ),
                        pw.Text(
                          ops.formattedStartTime,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: slate,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.Container(height: 6, color: accentColor),
                ],
              ),
            ),
            pw.SizedBox(height: 20),

            // BACK OF BIB (QR + EMERGENCY INFO)
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: border, width: 1.2),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                children: [
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    color: obsidian,
                    child: pw.Text(
                      'EXPO PASS AND EMERGENCY INFO',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(16),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        if (isPaid)
                          pw.Container(
                            padding: const pw.EdgeInsets.all(6),
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: border),
                            ),
                            child: pw.BarcodeWidget(
                              barcode: pw.Barcode.qrCode(),
                              data: qrPayload,
                              width: 108,
                              height: 108,
                            ),
                          )
                        else
                          pw.Container(
                            width: 108,
                            height: 108,
                            alignment: pw.Alignment.center,
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: border),
                            ),
                            child: pw.Text(
                              'QR LOCKED\nPAYMENT PENDING',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                fontSize: 9,
                                fontWeight: pw.FontWeight.bold,
                                color: crimson,
                              ),
                            ),
                          ),
                        pw.SizedBox(width: 18),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                'Runner',
                                style: const pw.TextStyle(
                                  fontSize: 9,
                                  color: slate,
                                ),
                              ),
                              pw.Text(
                                reg.fullName,
                                style: pw.TextStyle(
                                  fontSize: 12,
                                  fontWeight: pw.FontWeight.bold,
                                  color: obsidian,
                                ),
                              ),
                              pw.SizedBox(height: 6),
                              pw.Text(
                                'Blood group',
                                style: const pw.TextStyle(
                                  fontSize: 9,
                                  color: slate,
                                ),
                              ),
                              pw.Text(
                                reg.bloodGroup,
                                style: pw.TextStyle(
                                  fontSize: 12,
                                  fontWeight: pw.FontWeight.bold,
                                  color: crimson,
                                ),
                              ),
                              pw.SizedBox(height: 6),
                              pw.Text(
                                'Emergency contact',
                                style: const pw.TextStyle(
                                  fontSize: 9,
                                  color: slate,
                                ),
                              ),
                              pw.Text(
                                '${reg.emergencyName} (${reg.emergencyRelation})',
                                style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                  color: obsidian,
                                ),
                              ),
                              pw.Text(
                                '+91 ${reg.emergencyPhone}',
                                style: const pw.TextStyle(
                                  fontSize: 11,
                                  color: charcoal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(top: pw.BorderSide(color: border)),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          reg.registrationNumber,
                          style: const pw.TextStyle(fontSize: 10, color: slate),
                        ),
                        pw.Text(
                          hasNotes
                              ? 'Medical note on file'
                              : 'Scan at the bib desk',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: hasNotes ? crimson : slate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 20),

            // EXPO PICKUP & MANDATORY DOCUMENTS
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFFF8F9FA),
                border: pw.Border.all(color: border),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Expo Kit Pickup & Mandatory Documents',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: obsidian,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Expo Venue: ${RunnerEventInfo.expoVenue}  |  Fri, 19 Nov 2027 (10:00 AM - 8:00 PM) & Sat, 20 Nov 2027 (10:00 AM - 6:00 PM)',
                    style: const pw.TextStyle(fontSize: 9.5, color: charcoal),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    '- No kit distribution on race morning (21 Nov 2027).',
                    style: const pw.TextStyle(fontSize: 9.5, color: charcoal),
                  ),
                  pw.Text(
                    '- Bring this Digital Bib Pass (QR) and an original Government Photo ID (Aadhaar, Passport, Driving Licence, or Voter ID).',
                    style: const pw.TextStyle(fontSize: 9.5, color: charcoal),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }
}
