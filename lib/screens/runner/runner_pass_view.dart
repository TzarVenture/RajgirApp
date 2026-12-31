import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/utils/runner_documents.dart';
import '../../core/utils/tourism.dart' show formatInr;
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/motion.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../../widgets/wallet_pass.dart';

/// Shown once a payment is confirmed: the runner pass to print, save or show at the expo
/// (website /register/runner/success).
class RunnerPassView extends StatelessWidget {
  final RunnerRegistration registration;
  final VoidCallback onDone;
  const RunnerPassView({
    super.key,
    required this.registration,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final r = registration;
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 8),
            Icon(
              Icons.check_circle_outline_rounded,
              color: AppTheme.successGreen,
              size: 48,
            ),
            const SizedBox(height: 8),
            Text(
              'Registration confirmed',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.displayFamily,
                fontSize: 22,
                fontWeight: FontWeight.w400,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Congratulations, ${r.firstName}! Your registration for the ${r.distance} ${r.raceTitle} is secured.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.charcoalBody,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            Reveal(order: 1, child: WalletPass(registration: r)),
            const SizedBox(height: 14),
            StatusCard(
              child: Column(
                children: [
                  _row('Name on bib', r.bibName.toUpperCase()),
                  _row(
                    'Venue and date',
                    'Rajgir, Bihar, ${RunnerEventInfo.raceDateDisplay}',
                  ),
                  _row('Fee paid', formatInr(r.netAmount)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            CustomButton(
              text: 'Go to my race dashboard',
              width: double.infinity,
              onPressed: onDone,
            ),
            const SizedBox(height: 10),
            CustomButton(
              text: 'Print / save digital pass',
              icon: Icons.print_outlined,
              variant: ButtonVariant.outline,
              width: double.infinity,
              onPressed: () => runWithSnack(
                context,
                () => RunnerDocuments.printPdf(
                  'Runner pass ${r.registrationNumber}',
                  () => RunnerDocuments.pass(r),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
