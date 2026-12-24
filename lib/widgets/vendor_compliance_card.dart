import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/utils/tourism.dart' show formatDay;
import '../core/utils/vendors.dart';
import 'status_card.dart';
import 'ui.dart';

/// Website /dashboard/vendor/compliance: FSSAI number, certificate (PDF/JPEG/PNG, up to 5 MB) and
/// the rules at the stall. Vendors who sell no food can still add a certificate.
class VendorComplianceCard extends StatefulWidget {
  final Map<String, dynamic> profile;
  final VoidCallback onChanged;
  final VoidCallback onEdit;
  const VendorComplianceCard({
    super.key,
    required this.profile,
    required this.onChanged,
    required this.onEdit,
  });

  @override
  State<VendorComplianceCard> createState() => _VendorComplianceCardState();
}

class _VendorComplianceCardState extends State<VendorComplianceCard> {
  bool _busy = false;

  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null || !mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      showSnack(
        context,
        'The certificate must be 5 MB or smaller.',
        error: true,
      );
      return;
    }
    await _run(
      () => ApiClient().uploadVendorFssaiDocument(bytes, file.name),
      'Certificate uploaded for review.',
    );
  }

  Future<void> _remove() async {
    if (await confirmDialog(
      context,
      title: 'Remove the certificate?',
      message: 'The expo team cannot verify you without it.',
      confirm: 'Remove',
    )) {
      await _run(
        () => ApiClient().deleteVendorFssaiDocument(),
        'Certificate removed.',
      );
    }
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    final ok = await runWithSnack(context, action, success: success);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final text = Theme.of(context).textTheme;
    final food = isFoodVendor(p['stallCategory'], p['stallSize']);
    final uploaded = p['fssaiDocUploadedAt'];
    final hasDoc = p['hasFssaiDocument'] == true || uploaded != null;
    final verifiedAt = p['complianceVerifiedAt'];
    final number = '${p['fssaiNumber'] ?? ''}';
    final note = '${p['complianceNote'] ?? ''}';
    final (label, color) = verifiedAt != null
        ? ('Verified', AppTheme.successGreen)
        : !food
        ? ('Not required', AppTheme.slateMuted)
        : hasDoc && number.isNotEmpty
        ? ('Waiting for the expo team', AppTheme.warningOrange)
        : ('Action needed', AppTheme.errorRed);

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall),
          Text(value, style: text.titleSmall),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              Text('Food safety (FSSAI)', style: text.titleMedium),
              const SizedBox(height: 4),
              Text(
                food
                    ? 'Food, drink and supplement sellers must hold a valid FSSAI registration or licence (FSS Act, 2006).'
                    : 'Not required for your category. You can still upload a certificate if you plan to sample or sell any food or drink at your stall.',
              ),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Note from the expo team: $note'),
              ],
              fact(
                'FSSAI number',
                number.isNotEmpty
                    ? number
                    : food
                    ? 'Missing'
                    : 'Not provided',
              ),
              fact(
                'Certificate',
                !hasDoc
                    ? 'Not uploaded'
                    : uploaded == null
                    ? 'Uploaded'
                    : 'Uploaded ${formatDay(uploaded)}',
              ),
              if (verifiedAt != null)
                fact('Verified on', formatDay(verifiedAt)),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _busy ? null : _upload,
                child: Text(
                  _busy
                      ? 'Please wait...'
                      : hasDoc
                      ? 'Replace certificate'
                      : 'Upload certificate',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'PDF, JPEG or PNG, up to 5 MB. Uploading a new file asks the expo team to verify again.',
                style: text.bodySmall,
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: _busy ? null : widget.onEdit,
                    child: Text(
                      number.isEmpty ? 'Add FSSAI number' : 'Edit FSSAI number',
                    ),
                  ),
                  if (hasDoc)
                    TextButton(
                      onPressed: _busy ? null : _remove,
                      child: const Text('Remove certificate'),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('At the stall', style: text.titleMedium),
              for (final rule in const [
                'Display your FSSAI number and the Food Safety Display Board where customers can see it.',
                'Buy ingredients only from FSSAI-licensed suppliers and keep the bills at the stall.',
                'Keep cooked food covered, use clean water, and wear gloves and head covers while serving.',
                'Trade only inside your stall and during expo hours.',
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  '),
                      Expanded(child: Text(rule)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
