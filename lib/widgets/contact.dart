import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_theme.dart';
import 'ui.dart';

/// Help lines, as set on the website (frontend/src/lib/event.ts).
abstract final class EventContacts {
  static const helpEmail = 'rajgirmarathon@gmail.com';
  static const helplines = '+91 94310 12345 / +91 94310 67890';
  static const medicalSos = '+91 94310 99999';
  static const ambulance = '108';
  static const emergency = '112';

  /// Empty until the organisers issue the number: build with --dart-define=RACE_CONTROL_PHONE=...
  static const raceControl = String.fromEnvironment('RACE_CONTROL_PHONE');
}

/// Opens a web page, or a `tel:` or `mailto:` link, in the app made for it.
Future<void> openLink(BuildContext context, String link) async {
  final uri = Uri.tryParse(
    RegExp(r'^(https?|tel|mailto):').hasMatch(link) ? link : 'https://$link',
  );
  var opened = false;
  try {
    opened =
        uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Reported below.
  }
  if (!opened && context.mounted) {
    showSnack(context, 'Could not open $link on this phone.', error: true);
  }
}

Future<void> callNumber(BuildContext context, String number) =>
    openLink(context, 'tel:${number.replaceAll(RegExp(r'[^0-9+]'), '')}');

Future<void> sendMail(
  BuildContext context,
  String address, [
  String? subject,
]) => openLink(
  context,
  'mailto:$address${subject == null ? '' : '?subject=${Uri.encodeComponent(subject)}'}',
);

/// A button that calls [number].
class CallButton extends StatelessWidget {
  final String label;
  final String number;
  const CallButton({super.key, required this.label, required this.number});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () => callNumber(context, number),
    icon: const Icon(Icons.call_outlined, size: 16),
    label: Text('$label $number'.trim()),
  );
}

/// Race control (once it has a number), ambulance and the national emergency line.
class EmergencyNumbers extends StatelessWidget {
  const EmergencyNumbers({super.key});

  @override
  Widget build(BuildContext context) => const Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      if (EventContacts.raceControl != '')
        CallButton(label: 'Race control', number: EventContacts.raceControl),
      CallButton(label: 'Ambulance', number: EventContacts.ambulance),
      CallButton(label: 'Emergency', number: EventContacts.emergency),
    ],
  );
}

/// One way to reach the organisers. Phone numbers and email addresses in [value] can be tapped.
class ContactRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String? note;
  const ContactRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppTheme.crimsonPrimary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.bodySmall),
                for (final v in value.split(' / ')) _value(context, v),
                if (note != null) Text(note!, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _value(BuildContext context, String v) {
    final mail = v.contains('@');
    final phone = RegExp(r'^\+?[\d\s-]{3,}$').hasMatch(v);
    const style = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
    if (!mail && !phone) return Text(v, style: style);
    return Semantics(
      link: true,
      child: InkWell(
        onTap: () => mail ? sendMail(context, v) : callNumber(context, v),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(v, style: style.copyWith(color: AppTheme.crimsonPrimary)),
        ),
      ),
    );
  }
}
