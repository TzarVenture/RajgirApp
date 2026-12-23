import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/errors/api_exception.dart';

/// Website /dashboard/vendor/compliance: FSSAI number + certificate upload (PDF/JPEG/PNG, up to 5 MB).
class VendorComplianceCard extends StatefulWidget {
  final Map<String, dynamic> profile;
  final VoidCallback onChanged;
  const VendorComplianceCard({
    super.key,
    required this.profile,
    required this.onChanged,
  });

  @override
  State<VendorComplianceCard> createState() => _VendorComplianceCardState();
}

class _VendorComplianceCardState extends State<VendorComplianceCard> {
  static const _food = {
    'Sports Nutrition & Energy',
    'Healthy Food & Refreshments',
    'Street Food & Snacks',
    'Beverages, Tea & Coffee',
  };
  bool _busy = false;

  Future<void> _upload() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    final f = res?.files.single;
    if (f == null || f.bytes == null) return;
    if (f.bytes!.length > 5 * 1024 * 1024) {
      return _toast('The certificate must be 5 MB or smaller.');
    }
    await _run(
      () => ApiClient().uploadVendorFssaiDocument(f.bytes!, f.name),
      'FSSAI certificate uploaded for review.',
    );
  }

  Future<void> _run(Future<dynamic> Function() a, String ok) async {
    setState(() => _busy = true);
    try {
      await a();
      _toast(ok);
      widget.onChanged();
    } on ApiException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Upload failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final needed =
        _food.contains(p['stallCategory']) ||
        p['stallSize'] == 'Outdoor Food Kiosk Space';
    final hasDoc = p['fssaiDocUploadedAt'] != null || p['fssaiDocKey'] != null;
    final verified = p['complianceVerifiedAt'] != null;
    final note = (p['complianceNote'] ?? '').toString();
    final (label, color) = !needed
        ? ('Not required', AppTheme.successGreen)
        : verified
        ? ('Verified', AppTheme.successGreen)
        : hasDoc
        ? ('Under review', AppTheme.stupaGoldDark)
        : ('Action needed', AppTheme.crimsonPrimary);
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_outlined,
                color: AppTheme.crimsonPrimary,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Food Safety Compliance (FSSAI)',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            needed
                ? 'Food and drink stalls need a valid 14-digit FSSAI number and a copy of the certificate (FSS Act 2006).'
                : 'Your category does not sell food or drink, so an FSSAI certificate is not required.',
            style: const TextStyle(
              fontSize: 12.5,
              color: AppTheme.slateMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'FSSAI number: ${(p['fssaiNumber'] ?? '').toString().isEmpty ? 'Not added' : p['fssaiNumber']}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Organiser note: $note',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.crimsonPrimary,
              ),
            ),
          ],
          if (needed) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _busy ? null : _upload,
                  icon: _busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.upload_file_rounded, size: 18),
                  label: Text(
                    hasDoc ? 'Replace certificate' : 'Upload certificate',
                  ),
                ),
                if (hasDoc)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => ApiClient().deleteVendorFssaiDocument(),
                            'Certificate removed.',
                          ),
                    child: const Text('Remove'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'PDF, JPEG or PNG, up to 5 MB.',
              style: TextStyle(fontSize: 11.5, color: AppTheme.coolGrey),
            ),
          ],
        ],
      ),
    );
  }
}
