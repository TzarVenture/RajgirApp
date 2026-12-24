import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/utils/runner_documents.dart';
import '../../core/utils/tourism.dart' show formatInr;
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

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
    final hasQr = (r.qrCodeToken ?? '').isNotEmpty;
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
                fontSize: 22,
                fontWeight: FontWeight.w600,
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
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Official digital runner pass',
                    style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    r.registrationNumber,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                  const Divider(height: 24),
                  if (hasQr) ...[
                    Center(
                      child: QrImageView(
                        data: RunnerDocuments.qrPayload(r),
                        size: 160,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    Center(
                      child: Text(
                        'Scan at expo bib desk',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ),
                    const Divider(height: 24),
                  ],
                  _row('Runner name', r.fullName),
                  _row('Race category', '${r.distance} ${r.raceTitle}'),
                  _row('Name on bib', r.bibName.toUpperCase()),
                  _row(
                    'Blood group and jersey',
                    '${r.bloodGroup}, size ${r.tshirtSize}',
                  ),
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
