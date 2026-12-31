import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../config/app_theme.dart';
import '../../core/utils/tourism.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'tourism_package_screen.dart';

const _arrivalNote = 'Show this voucher and a government photo ID at check-in.';

String _receiptNote(Json b) =>
    'Collected online by the Rajgir Marathon organisers on behalf of ${b['partnerName'] ?? 'the partner'}. The partner\'s own taxes and invoice, if any, are issued by the partner. This is a computer-generated receipt and needs no signature.';

/// The voucher (once the booking is confirmed) and the payment receipt as an A4 document.
Future<Uint8List> buildTripPdf(Json b) async {
  Future<pw.Font> font(String weight) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-$weight.ttf'));
  final doc = pw.Document(
    title: 'Booking ${b['reference'] ?? ''}',
    theme: pw.ThemeData.withFont(
      base: await font('Regular'),
      bold: await font('SemiBold'),
    ),
  );
  const muted = PdfColor.fromInt(0xFF6B6B78);

  void page(String title, String number, Facts facts, String note) =>
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (_) => [
            pw.Text(
              'Rajgir Marathon Tourism',
              style: const pw.TextStyle(fontSize: 11, color: muted),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              title,
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(number, style: const pw.TextStyle(fontSize: 14)),
            pw.Divider(height: 24),
            for (final (label, value) in facts)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.SizedBox(
                      width: 150,
                      child: pw.Text(
                        label,
                        style: const pw.TextStyle(fontSize: 11, color: muted),
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        value,
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            pw.Divider(height: 24),
            pw.Text(note, style: const pw.TextStyle(fontSize: 9, color: muted)),
          ],
        ),
      );

  if (b['hasVoucher'] == true) {
    page(
      'Booking voucher',
      'Reference ${b['reference'] ?? ''}',
      voucherFacts(b),
      _arrivalNote,
    );
  }
  final receipt = receiptFacts(b);
  if (receipt.isNotEmpty) {
    page('Payment receipt', receipt.first.$2, receipt, _receiptNote(b));
  }
  return doc.save();
}

/// The guest's voucher and payment receipt, to show on arrival, print or save.
class TripVoucherScreen extends StatefulWidget {
  final Json booking;
  const TripVoucherScreen({super.key, required this.booking});

  @override
  State<TripVoucherScreen> createState() => _TripVoucherScreenState();
}

class _TripVoucherScreenState extends State<TripVoucherScreen> {
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final bytes = await buildTripPdf(widget.booking);
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'rajgir-booking-${widget.booking['reference']}.pdf',
      );
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          'Could not prepare the document. Try again.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final small = Theme.of(context).textTheme.bodySmall;
    final voucher = b['hasVoucher'] == true;
    final receipt = receiptFacts(b);
    final pin = b['mapPin'];
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Text(voucher ? 'Voucher and receipt' : 'Payment receipt'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (voucher) ...[
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Booking reference', style: small),
                  SelectableText(
                    '${b['reference'] ?? ''}',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(_arrivalNote),
                  const Divider(height: 24),
                  ..._facts(voucherFacts(b)),
                  if (pin is Map)
                    OutlinedButton(
                      onPressed: () => openMap(
                        pin['latitude'] as num,
                        pin['longitude'] as num,
                      ),
                      child: const Text('Open in maps'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Payment receipt',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                if (receipt.isEmpty)
                  Text(
                    ((b['totalInr'] as num?) ?? 0) < 1
                        ? 'This booking was free: nothing was paid.'
                        : 'No online payment is recorded for this booking.',
                  )
                else ...[
                  ..._facts(receipt),
                  Text(_receiptNote(b), style: small),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.print_outlined, size: 18),
            label: Text(_saving ? 'Preparing...' : 'Print or save as PDF'),
          ),
        ],
      ),
    );
  }

  List<Widget> _facts(Facts facts) => [
    for (final (label, value) in facts)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            SelectableText(
              value,
              style: TextStyle(fontSize: 15, color: AppTheme.obsidianHeadings),
            ),
          ],
        ),
      ),
  ];
}
