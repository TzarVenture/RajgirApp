import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/device_location.dart';
import '../../models/volunteer_duty.dart';
import '../../widgets/contact.dart';
import '../../widgets/ui.dart';

/// The quick SOS alert to race control. Returns when it was sent, or null when it was not.
Future<DateTime?> showSosSheet(BuildContext context, String? station) =>
    showAppSheet<DateTime>(
      context,
      title: 'Send SOS alert',
      builder: (_) => SosForm(station: station),
    );

class SosForm extends StatefulWidget {
  final String? station;
  const SosForm({super.key, this.station});

  @override
  State<SosForm> createState() => _SosFormState();
}

class _SosFormState extends State<SosForm> {
  /// Asked for as soon as the sheet opens, so sending does not have to wait for it.
  final _position = currentPosition(const Duration(seconds: 20));
  final _bib = TextEditingController();
  final _note = TextEditingController();
  String _type = sosTypeLabels.keys.first;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _bib.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final bib = _bib.text.trim().toUpperCase();
    if (bib.isNotEmpty && !bibPattern.hasMatch(bib)) {
      setState(() => _error = 'A bib has only letters, digits and dashes.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final at = await _position.timeout(
      const Duration(seconds: 2),
      onTimeout: () => null,
    );
    final note = _note.text.trim();
    try {
      await ApiClient().reportVolunteerIncident({
        'type': _type,
        'severity': 'CRITICAL',
        'isSos': true,
        if ((widget.station ?? '').isNotEmpty) 'location': widget.station,
        if (bib.isNotEmpty) 'runnerBib': bib,
        // The server wants at least three characters.
        'description': note.length >= 3
            ? note
            : 'SOS (${sosTypeLabels[_type]}) raised from the volunteer dashboard${note.isEmpty ? '' : ': $note'}',
        if (at != null) 'latitude': at.latitude,
        if (at != null) 'longitude': at.longitude,
      });
      if (mounted) Navigator.of(context).pop(DateTime.now());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error =
            'The alert did not go through. Call for help now.'
            '${e is ApiException ? ' (${e.message})' : ''}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final station = widget.station ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          Text(
            _error!,
            style: text.titleSmall?.copyWith(color: AppTheme.errorRed),
          ),
          const SizedBox(height: 8),
          const EmergencyNumbers(),
          const SizedBox(height: 12),
        ],
        Text('What is the emergency?', style: text.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final t in sosTypeLabels.entries)
              ChoiceChip(
                label: Text(t.value),
                selected: _type == t.key,
                onSelected: (_) => setState(() => _type = t.key),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _bib,
          maxLength: 16,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Runner bib (if known)',
            hintText: 'e.g. 21045',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          maxLength: 200,
          decoration: const InputDecoration(
            labelText: 'What is happening (optional)',
            hintText: 'Runner collapsed, breathing',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Sent with your station (${station.isEmpty ? 'not assigned' : station}), name, phone and device location if allowed.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _sending ? null : _send,
          icon: const Icon(Icons.sos_rounded),
          label: Text(_sending ? 'Sending...' : 'Send SOS'),
        ),
      ],
    );
  }
}

/// The red SOS card: one tap to alert race control, and the numbers to call.
class SosCard extends StatefulWidget {
  final String? station;
  final VoidCallback onSent;
  const SosCard({super.key, required this.station, required this.onSent});

  @override
  State<SosCard> createState() => _SosCardState();
}

class _SosCardState extends State<SosCard> {
  DateTime? _sentAt;

  Future<void> _open() async {
    final sent = await showSosSheet(context, widget.station);
    if (sent == null || !mounted) return;
    setState(() => _sentAt = sent);
    widget.onSent();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.crimsonSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.crimsonBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Emergency SOS', style: text.titleMedium),
          const SizedBox(height: 4),
          Text(
            "Alerts race control with your station. If anyone's life is at risk, call first.",
            style: text.bodyMedium,
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _open,
            icon: const Icon(Icons.sos_rounded),
            label: const Text('Alert race control now'),
          ),
          if (_sentAt != null) ...[
            const SizedBox(height: 12),
            Text(
              'SOS sent at ${TimeOfDay.fromDateTime(_sentAt!).format(context)}',
              style: text.titleSmall?.copyWith(color: AppTheme.successGreen),
            ),
            Text(
              "Race control has your alert. Stay with the person. If anyone's life is at risk, also call 108 now.",
              style: text.bodyMedium,
            ),
          ],
          const SizedBox(height: 8),
          const EmergencyNumbers(),
        ],
      ),
    );
  }
}
