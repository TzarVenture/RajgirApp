import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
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
    final discount = registration.discountAmount ?? 0;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Invoice & Certificate')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isPaid) ...[
              StatusCard(
                backgroundColor: AppTheme.crimsonSoft,
                border: Border.all(color: AppTheme.crimsonBorder),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Payment Pending',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Complete your registration payment of ₹${registration.netAmount} to generate your official payment receipt and GST breakdown.',
                      style: const TextStyle(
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
                        const Expanded(
                          child: Text(
                            'Official Payment Receipt',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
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
                          child: const Text(
                            'Payment Confirmed',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.successGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      RunnerEventInfo.organizerLegalName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    Text(
                      'Receipt No: ${registration.registrationNumber}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Billed to: ${registration.fullName} (${registration.city}, ${registration.state} ${registration.pincode}) | Place of supply: ${registration.state.isEmpty ? 'Bihar' : registration.state}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.charcoalBody,
                      ),
                    ),
                    const Divider(height: 24),
                    _lineItem(
                      '${registration.distance} ${registration.raceTitle}',
                      '₹${registration.baseFee}',
                    ),
                    ...registration.selectedAddons.map(
                      (a) => _lineItem(a.title, '₹${a.price}'),
                    ),
                    if (discount > 0)
                      _lineItem(
                        'Coupon Discount${registration.couponCode != null ? " (${registration.couponCode})" : ""}',
                        '-₹$discount',
                        valueColor: AppTheme.successGreen,
                      ),
                    const Divider(height: 20),
                    _lineItem('Taxable Value', '₹${gst.taxableAmount}'),
                    if (gst.isIntraState) ...[
                      _lineItem('CGST (9%)', '₹${gst.cgst}'),
                      _lineItem('SGST (9%)', '₹${gst.sgst}'),
                    ] else ...[
                      _lineItem('IGST (18%)', '₹${gst.igst}'),
                    ],
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Paid (GST Inclusive)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                        Text(
                          '₹${registration.netAmount}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.crimsonPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Prices include GST at 18%. An official GST tax invoice will be issued once the organizer\'s GSTIN is updated on the portal.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.slateMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Finisher / Participation Certificate Card
              StatusCard(
                backgroundColor: cert.available
                    ? Colors.white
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
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (cert.available) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.warmHeritage,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.stupaGold,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'CERTIFICATE OF COMPLETION',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                                color: AppTheme.stupaGoldDark,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              registration.fullName,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.obsidianHeadings,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${registration.distance} ${registration.raceTitle} · ${cert.ageGroup ?? ""}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.charcoalBody,
                              ),
                            ),
                            if (cert.finishTimeFormatted != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Net Time: ${cert.finishTimeFormatted}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.crimsonPrimary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ] else ...[
                      Text(
                        cert.lockedReason,
                        style: const TextStyle(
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
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.charcoalBody,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: valueColor ?? AppTheme.obsidianHeadings,
            ),
          ),
        ],
      ),
    );
  }
}
