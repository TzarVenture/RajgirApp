import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/utils/runner_documents.dart';
import '../../models/certificate_model.dart';
import '../../widgets/ui.dart';

/// Shows a certificate with a button to print it or save it as a PDF.
Future<void> showCertificate(BuildContext context, CertificateData data) =>
    showAppSheet<void>(
      context,
      title: data.heading,
      builder: (_) => _CertificateView(data: data),
    );

class _CertificateView extends StatelessWidget {
  final CertificateData data;
  const _CertificateView({required this.data});

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(fontSize: 12, color: AppTheme.slateMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            border: Border.all(color: AppTheme.stupaGoldDark, width: 2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
            decoration: BoxDecoration(
              color: AppTheme.warmHeritage,
              border: Border.all(color: AppTheme.stupaGoldBorder),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Image.asset(
                  'assets/images/rajgir_new_logo.png',
                  height: 44,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 10),
                Text(
                  data.heading,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 12),
                Text('This is to certify that', style: small),
                const SizedBox(height: 4),
                Text(
                  data.recipient,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.crimsonPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${data.action} '),
                      TextSpan(
                        text: data.race,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: ' ${data.place}'),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppTheme.charcoalBody,
                  ),
                ),
                if (data.highlights.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final h in data.highlights)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(h.label, style: small)),
                          const SizedBox(width: 12),
                          Text(
                            h.value,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                const Divider(height: 24),
                Text(
                  'Certificate ID: ${data.id}',
                  textAlign: TextAlign.center,
                  style: small,
                ),
                Text('Issued: ${data.issuedOn}', style: small),
                const SizedBox(height: 6),
                const Text(
                  CertificateData.signatory,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: () => runWithSnack(
            context,
            () => RunnerDocuments.printPdf(
              '${data.heading} - ${data.recipient}',
              () => RunnerDocuments.certificate(data),
            ),
          ),
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('Print / save PDF'),
        ),
      ],
    );
  }
}
