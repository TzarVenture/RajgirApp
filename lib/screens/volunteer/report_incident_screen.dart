import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/device_location.dart';
import '../../models/volunteer_duty.dart';
import '../../widgets/contact.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/ui.dart';

/// Logs an incident with race control. Emergencies go through the SOS sheet instead.
class ReportIncidentScreen extends StatefulWidget {
  /// The volunteer's own station, filled in as the location.
  final String? station;
  const ReportIncidentScreen({super.key, this.station});

  @override
  State<ReportIncidentScreen> createState() => _ReportIncidentScreenState();
}

class _ReportIncidentScreenState extends State<ReportIncidentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _position = currentPosition();
  late final _location = TextEditingController(text: widget.station);
  final _bib = TextEditingController();
  final _description = TextEditingController();
  String _type = 'MEDICAL';
  String _severity = 'MEDIUM';
  bool _sending = false;

  @override
  void dispose() {
    _location.dispose();
    _bib.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    final at = await _position;
    if (!mounted) return;
    final location = _location.text.trim();
    final bib = _bib.text.trim().toUpperCase();
    final ok = await runWithSnack(
      context,
      () => ApiClient().reportVolunteerIncident({
        'type': _type,
        'severity': _severity,
        if (location.isNotEmpty) 'location': location,
        if (bib.isNotEmpty) 'runnerBib': bib,
        'description': _description.text.trim(),
        if (at != null) 'latitude': at.latitude,
        if (at != null) 'longitude': at.longitude,
      }),
      success: 'Incident logged with race control.',
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() => _sending = false);
    }
  }

  Widget _choice(
    String label,
    Map<String, String> options,
    String value,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final o in options.entries)
        DropdownMenuItem(
          value: o.key,
          child: Text(o.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => onChanged(v!),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Report an incident')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.crimsonSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.crimsonBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Life-threatening? Close this and press SOS, then call 108.',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                const EmergencyNumbers(),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _choice(
            'Type',
            incidentTypeLabels,
            _type,
            (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 16),
          _choice(
            'Severity',
            incidentSeverityLabels,
            _severity,
            (v) => setState(() => _severity = v),
          ),
          const SizedBox(height: 16),
          CustomTextField(
            controller: _location,
            label: 'Location (optional)',
            hint: 'Your station is used when this is empty',
            validator: (v) => (v ?? '').trim().length > 128
                ? 'Use at most 128 characters'
                : null,
          ),
          const SizedBox(height: 16),
          CustomTextField(
            controller: _bib,
            label: 'Runner bib (if any)',
            hint: 'e.g. 21045',
            validator: (v) {
              final bib = (v ?? '').trim();
              return bib.isEmpty || bibPattern.hasMatch(bib)
                  ? null
                  : 'Use up to 16 letters, digits and dashes';
            },
          ),
          const SizedBox(height: 16),
          CustomTextField(
            controller: _description,
            label: 'What happened?',
            maxLines: 4,
            validator: (v) {
              final n = (v ?? '').trim().length;
              return n < 3 || n > 1000 ? 'Write 3 to 1000 characters' : null;
            },
          ),
          const SizedBox(height: 24),
          CustomButton(
            text: 'Log incident',
            isLoading: _sending,
            width: double.infinity,
            onPressed: _submit,
          ),
        ],
      ),
    ),
  );
}
