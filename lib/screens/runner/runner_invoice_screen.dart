import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/utils/runner_documents.dart';
import '../../models/certificate_model.dart';
import '../../models/race_entry_rules.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'certificate_sheet.dart';
import 'runner_payment_screen.dart';

class RunnerInvoiceScreen extends StatelessWidget {
  final RunnerRegistration registration;
  const RunnerInvoiceScreen({super.key, required this.registration});

  @override
  Widget build(BuildContext context) {
    final ops = RunnerCategoryOps.fromRegistration(registration);
    final isPaid = registration.paymentStatus == 'CONFIRMED';
    final gst = GstBreakdown.compute(
      registration.netAmount,
      registration.state,
    );
    final cert = CertificateInfo.evaluate(registration, ops);
    final certificate = CertificateData.forRunner(registration, ops);
    final discount = registration.discountAmount ?? 0;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Receipt & certificate')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeroCard(
              gradient: isPaid ? AppTheme.nightGradient : AppTheme.heroGradient,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusPill(
                    isPaid ? 'Paid' : 'Payment pending',
                    color: isPaid
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFFFBBF24),
                    icon: isPaid
                        ? Icons.verified_rounded
                        : Icons.schedule_rounded,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '₹${registration.netAmount}',
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 38,
                      height: 1.05,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${registration.distance} ${registration.raceTitle} · Reg #${registration.registrationNumber}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xB3FFFFFF),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!isPaid) ...[
              StatusCard(
                backgroundColor: AppTheme.crimsonSoft,
                border: Border.all(color: AppTheme.crimsonBorder),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payment Pending',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Complete your registration payment of ₹${registration.netAmount} to generate your official payment receipt and GST breakdown.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.charcoalBody,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    CustomButton(
                      text: 'Pay ₹${registration.netAmount} Now',
                      icon: Icons.payment_rounded,
                      width: double.infinity,
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) =>
                                RunnerPaymentScreen(registration: registration),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ] else ...[
              // Official Payment Receipt / GST Breakdown
              StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Official Payment Receipt',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.successGreen.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            'Payment Confirmed',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.successGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      RunnerEventInfo.organizerLegalName,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    Text(
                      RunnerEventInfo.organizerAddress,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Receipt no. ${registration.registrationNumber}'
                      '${istDay(registration.createdAt) == null ? '' : ', ${istDay(registration.createdAt)}'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Billed to: ${registration.fullName} (${registration.city}, ${registration.state} ${registration.pincode}) | Place of supply: ${registration.state.isEmpty ? 'Bihar' : registration.state}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.charcoalBody,
                      ),
                    ),
                    const Divider(height: 24),
                    _lineItem(
                      'Race entry: ${registration.distance} ${registration.raceTitle}',
                      RunnerDocuments.money(registration.baseFee),
                    ),
                    ...registration.selectedAddons.map(
                      (a) => _lineItem(a.title, RunnerDocuments.money(a.price)),
                    ),
                    if (discount > 0)
                      _lineItem(
                        'Coupon Discount${registration.couponCode != null ? " (${registration.couponCode})" : ""}',
                        '-${RunnerDocuments.money(discount)}',
                        valueColor: AppTheme.successGreen,
                      ),
                    const Divider(height: 20),
                    _lineItem(
                      'Taxable value',
                      RunnerDocuments.money(gst.taxable),
                    ),
                    for (final l in gst.lines)
                      _lineItem(l.label, RunnerDocuments.money(l.amount)),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Total paid (including GST)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          RunnerDocuments.money(registration.netAmount),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.crimsonPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      GstBreakdown.note,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    CustomButton(
                      text: 'Print / save receipt',
                      icon: Icons.print_outlined,
                      variant: ButtonVariant.outline,
                      width: double.infinity,
                      onPressed: () => runWithSnack(
                        context,
                        () => RunnerDocuments.printPdf(
                          'Receipt ${registration.registrationNumber}',
                          () => RunnerDocuments.receipt(registration),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Finisher / Participation Certificate Card
              StatusCard(
                backgroundColor: cert.available
                    ? AppTheme.surfaceElevated
                    : AppTheme.warmHeritage,
                border: Border.all(
                  color: cert.available
                      ? AppTheme.successGreen
                      : AppTheme.stupaGoldBorder,
                  width: cert.available ? 1.5 : 1,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          cert.available
                              ? Icons.workspace_premium_rounded
                              : Icons.lock_clock_rounded,
                          color: cert.available
                              ? AppTheme.successGreen
                              : AppTheme.stupaGoldDark,
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            cert.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (certificate != null) ...[
                      Text(
                        'Your certificate is ready to view, print or save.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.charcoalBody,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CustomButton(
                        text: 'View certificate',
                        icon: Icons.workspace_premium_outlined,
                        width: double.infinity,
                        onPressed: () => showCertificate(context, certificate),
                      ),
                    ] else ...[
                      Text(
                        cert.lockedReason,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.charcoalBody,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _lineItem(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: AppTheme.charcoalBody),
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
}
