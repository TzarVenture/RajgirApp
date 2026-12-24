import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/utils/bib_pdf_generator.dart';
import '../../core/utils/tourism.dart' show formatInstant;
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import 'runner_payment_screen.dart';

class DigitalBibScreen extends StatefulWidget {
  final RunnerRegistration registration;
  const DigitalBibScreen({super.key, required this.registration});

  @override
  State<DigitalBibScreen> createState() => _DigitalBibScreenState();
}

class _DigitalBibScreenState extends State<DigitalBibScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipCtrl;
  bool _showBack = false;
  bool _isExportingPdf = false;

  RunnerRegistration get reg => widget.registration;
  late final RunnerCategoryOps ops = RunnerCategoryOps.fromRegistration(reg);

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    setState(() => _showBack = !_showBack);
    if (_showBack) {
      _flipCtrl.forward();
    } else {
      _flipCtrl.reverse();
    }
  }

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
    final qrPayload =
        'RAJGIR-MARATHON:${reg.registrationNumber}:${reg.qrCodeToken ?? ''}';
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

            // Section 1: Digital Interactive BIB Pass
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Your digital bib',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      _pill(
                        '${reg.distance} ${reg.raceTitle}',
                        AppTheme.crimsonSoft,
                        AppTheme.crimsonPrimary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap the card to flip it and show the QR code at the expo.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.slateMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 3D Flip Card
                  GestureDetector(
                    onTap: _toggleFlip,
                    child: AnimatedBuilder(
                      animation: _flipCtrl,
                      builder: (context, _) {
                        final angle = _flipCtrl.value * math.pi;
                        final isShowingFront = angle <= math.pi / 2;
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, 0.0012)
                            ..rotateY(angle),
                          child: isShowingFront
                              ? _buildBibFront()
                              : Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.rotationY(math.pi),
                                  child: _buildBibBack(isPaid, qrPayload),
                                ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _toggleFlip,
                          icon: const Icon(
                            Icons.flip_camera_android_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _showBack ? 'Show front' : 'Show back (QR)',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.obsidianHeadings,
                            side: BorderSide(color: AppTheme.borderLight),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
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
                          label: Text(
                            _isExportingPdf ? 'Generating...' : 'Download PDF',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.crimsonPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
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

  Widget _buildBibFront() {
    final bibLabel = (reg.bibNumber != null && reg.bibNumber!.isNotEmpty)
        ? reg.bibNumber!
        : 'TBA';

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 225),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: ops.bibColor,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    RunnerEventInfo.eventName.toUpperCase(),
                    style: TextStyle(
                      color: ops.bibInk,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  reg.distance,
                  style: TextStyle(
                    color: ops.bibInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
            child: Column(
              children: [
                Text(
                  bibLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w600,
                    height: 1.0,
                    letterSpacing: -0.5,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  reg.bibName.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: AppTheme.charcoalBody,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppTheme.borderLight)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    reg.raceTitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ),
                Text(
                  ops.formattedStartTime,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.slateMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 6, width: double.infinity, color: ops.bibColor),
        ],
      ),
    );
  }

  Widget _buildBibBack(bool isPaid, String qrPayload) {
    final hasNotes =
        reg.medicalNotes != null && reg.medicalNotes!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 225),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppTheme.inkSurface,
            child: const Text(
              'EXPO PASS AND EMERGENCY INFO',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (isPaid)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.borderLight),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: QrImageView(
                      data: qrPayload,
                      version: QrVersions.auto,
                      size: 104,
                      backgroundColor: Colors.white,
                    ),
                  )
                else
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: AppTheme.warmHeritage,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.stupaGoldBorder),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          color: AppTheme.stupaGoldDark,
                          size: 28,
                        ),
                        SizedBox(height: 4),
                        Text(
                          'QR LOCKED',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.stupaGoldDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Runner',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      Text(
                        reg.fullName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Blood group',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      Text(
                        reg.bloodGroup,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.crimsonPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Emergency contact',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      Text(
                        '${reg.emergencyName} (${reg.emergencyRelation})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      Text(
                        '+91 ${reg.emergencyPhone}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          color: AppTheme.charcoalBody,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppTheme.borderLight)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  reg.registrationNumber,
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: AppTheme.slateMuted,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hasNotes) ...[
                      Icon(
                        Icons.favorite_border_rounded,
                        size: 13,
                        color: AppTheme.crimsonPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Medical note on file',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.crimsonPrimary,
                        ),
                      ),
                    ] else
                      Text(
                        'Scan at the bib desk',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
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
