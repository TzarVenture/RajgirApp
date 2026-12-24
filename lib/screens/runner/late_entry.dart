import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../models/race_entry_rules.dart';
import '../../models/runner_model.dart';
import '../../widgets/ui.dart';

/// The line under a closed race: ask for late entry, wait for the answer, or appeal again.
class LateEntryLine extends StatelessWidget {
  final RaceCategory race;
  final Appeal? appeal;
  final ValueChanged<Appeal> onSent;

  const LateEntryLine({
    super.key,
    required this.race,
    required this.appeal,
    required this.onSent,
  });

  Future<void> _ask(BuildContext context) async {
    final reason = await askText(
      context,
      title: 'Request late entry: ${race.distance}',
      message:
          'Registration for ${race.distance} (${race.title}) is closed. Explain why you need a late entry. If an organizer approves, you get a personal 48-hour window to register.',
      label: 'Reason for late registration',
      hint: 'e.g. Missed the deadline due to travel',
      submit: 'Submit appeal',
      min: 5,
      max: 500,
    );
    if (reason == null || !context.mounted) return;
    Appeal? sent;
    final ok = await runWithSnack(context, () async {
      sent = await ApiClient().submitMyAppeal(
        categoryId: race.id!,
        reason: reason,
      );
    }, success: 'Late-entry request sent. An organizer will review it.');
    if (ok && sent != null) onSent({'categoryId': race.id, ...sent!});
  }

  @override
  Widget build(BuildContext context) {
    if (appeal?['status'] == 'PENDING') {
      return Text(
        'Late-entry request sent. An organizer will review it.',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.stupaGoldDark,
        ),
      );
    }
    final note = previousAppealNote(appeal);
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          note ?? 'Missed the deadline?',
          style: TextStyle(
            fontSize: 12,
            color: appeal?['status'] == 'REJECTED'
                ? AppTheme.errorRed
                : AppTheme.slateMuted,
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: () => _ask(context),
          child: Text(note == null ? 'Request late entry' : 'Re-appeal'),
        ),
      ],
    );
  }
}
