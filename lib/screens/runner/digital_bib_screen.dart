import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../config/app_theme.dart';
import '../../core/utils/bib_pdf_generator.dart';
import '../../core/utils/tourism.dart' show formatInstant;
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/wallet_pass.dart';
import 'runner_payment_screen.dart';

class DigitalBibScreen extends StatefulWidget {
  final RunnerRegistration registration;
  const DigitalBibScreen({super.key, required this.registration});

  @override
  State<DigitalBibScreen> createState() => _DigitalBibScreenState();
}

class _DigitalBibScreenState extends State<DigitalBibScreen> {
  bool _isExportingPdf = false;

  RunnerRegistration get reg => widget.registration;
  late final RunnerCategoryOps ops = RunnerCategoryOps.fromRegistration(reg);

  Future<void> _downloadPdf() async {
    if (_isExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final bytes = await BibPdfGenerator.buildPdfBytes(reg, ops);
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: 'rajgir-bib-${reg.registrationNumber}.pdf',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not generate Bib Pass PDF. Please try again.'),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPaid =
        reg.paymentStatus == 'CONFIRMED' &&
        reg.qrCodeToken != null &&
        reg.qrCodeToken!.isNotEmpty;
    final hasHoodie = reg.selectedAddons.any((a) => a.id == 'hoodie');
    final kitCollected =
        reg.kitCollectedAt != null && reg.kitCollectedAt!.isNotEmpty;

    // The shirt as it is named among the race's perks, when staff listed them.
    final shirt = (reg.raceCategory?.perks ?? const <String>[]).firstWhere(
      (p) => RegExp('tee|jersey|t-shirt', caseSensitive: false).hasMatch(p),
      orElse: () => 'Event T-shirt',
    );
    final kitItems = [
      'Race bib${reg.bibNumber != null ? " #${reg.bibNumber}" : ""}${ops.isTimed ? " with RFID timing chip" : ""}',
      '$shirt (size ${reg.tshirtSize})',
      if (hasHoodie) 'Finisher hoodie (add-on)',
      'Safety pins, official route map and race-day guide',
    ];

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Race pass'),
        actions: [
          IconButton(
            tooltip: 'Download Bib Pass PDF',
            icon: _isExportingPdf
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.crimsonPrimary,
                    ),
                  )
                : const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _isExportingPdf ? null : _downloadPdf,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Payment Pending Notice if unpaid
            if (!isPaid) ...[
              StatusCard(
                backgroundColor: AppTheme.crimsonSoft,
                border: Border.all(color: AppTheme.crimsonBorder),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          color: AppTheme.crimsonPrimary,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Expo QR Pass Locked — Payment Pending',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.crimsonPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Complete your registration payment of ₹${reg.netAmount} to unlock your verified Expo QR Pass.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.charcoalBody,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CustomButton(
                      text: 'Pay ₹${reg.netAmount} Now',
                      icon: Icons.payment_rounded,
                      width: double.infinity,
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) =>
                                RunnerPaymentScreen(registration: reg),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Section 1: wallet-style race pass
            WalletPass(registration: reg),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Tilt the card with your finger',
                style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isExportingPdf ? null : _downloadPdf,
              icon: _isExportingPdf
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_rounded, size: 18),
              label: Text(_isExportingPdf ? 'Generating...' : 'Download PDF'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
            ),
            const SizedBox(height: 16),

            // Section 2: Kit & Bib Pickup Guide
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Kit & Bib Pickup Guide',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                      ),
                      _pill(
                        kitCollected ? 'Collected' : 'Pickup Pending',
                        kitCollected
                            ? AppTheme.successGreen.withValues(alpha: 0.12)
                            : AppTheme.stupaGoldLight,
                        kitCollected
                            ? AppTheme.successGreen
                            : AppTheme.stupaGoldDark,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (kitCollected)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.successGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.successGreen.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        'Kit collected ${formatInstant(reg.kitCollectedAt)}${reg.kitCollectedBy != null && reg.kitCollectedBy != "SELF" ? " by ${reg.kitCollectedBy} (authorised proxy)" : ""}.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.successGreen,
                        ),
                      ),
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.infoSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: Color(0xFF1D4ED8),
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Mandatory In-Person Pickup',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1E3A8A),
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Collect your race kit at the Marathon Expo before race day. There is strictly no kit distribution on race morning.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF1E40AF),
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),

                  _detailRow('Expo Venue', RunnerEventInfo.expoVenue),
                  ...RunnerEventInfo.expoDays.map(
                    (d) => _detailRow(d.label, d.hours),
                  ),
                  _detailRow(
                    'Bib Allotment',
                    reg.bibNumber != null
                        ? '#${reg.bibNumber}'
                        : 'Assigned before expo opens',
                    valueColor: reg.bibNumber != null
                        ? AppTheme.crimsonPrimary
                        : AppTheme.obsidianHeadings,
                    isLast: true,
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Mandatory Documents to Bring',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _bullet(
                    'This Digital Bib Pass with QR code (on your phone screen or printed copy)',
                  ),
                  _bullet(
                    'Original Government Photo ID (Aadhaar, Passport, Driving Licence, or Voter ID)',
                  ),
                  _bullet(
                    'Collecting on behalf of another runner: Signed authorisation letter, copy of their photo ID, and your original photo ID.',
                  ),
                  const SizedBox(height: 16),

                  Text(
                    'Your Race Kit Contains',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...kitItems.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.inventory_2_outlined,
                              size: 15,
                              color: AppTheme.crimsonPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.charcoalBody,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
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

  Widget _detailRow(
    String label,
    String value, {
    Color? valueColor,
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(bottom: BorderSide(color: AppTheme.borderLight)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppTheme.obsidianHeadings,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '•  ',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.charcoalBody,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.charcoalBody,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
