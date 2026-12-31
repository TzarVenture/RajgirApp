import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/utils/tourism.dart' show formatDay, formatInr;
import '../../models/race_entry_rules.dart';
import '../../models/runner_model.dart';
import '../../widgets/status_card.dart';

/// Overview for a runner who chose "pick my race later" (website RaceNotChosen.tsx): the next step,
/// the races and their saved details.
class AwaitingRaceView extends StatelessWidget {
  /// The saved details; null when they could not be loaded.
  final RunnerRegistration? draft;
  final List<RaceCategory> races;
  final bool racesLoaded;
  final List<Appeal> appeals;
  final VoidCallback onChoose, onProfile, onMedical;

  /// Shown first: a race chosen but not paid yet (pay-first flow).
  final Widget? header;

  const AwaitingRaceView({
    this.header,
    super.key,
    required this.draft,
    required this.races,
    required this.racesLoaded,
    required this.appeals,
    required this.onChoose,
    required this.onProfile,
    required this.onMedical,
  });

  static const _howItWorks = [
    'Choose your race here whenever registration is open; add-ons and coupons are applied then.',
    'Pay securely to confirm your place; your registration number is issued straight away.',
    'Your bib, race-day details and results then appear in this portal.',
  ];

  bool _approved(RaceCategory r) =>
      !r.isBookable && !r.isSoldOut && appealApproved(appealFor(appeals, r));

  String get _nextStep {
    if (!racesLoaded) {
      return 'We could not load the races just now. Please refresh in a moment.';
    }
    final open = races.where((r) => r.isBookable).length;
    if (open > 0) {
      return '$open race${open == 1 ? ' is' : 's are'} open for registration. Places are given out when you choose, so popular races can fill up.';
    }
    if (races.any(_approved)) {
      return 'Your late entry is approved. Choose your race before the approval runs out.';
    }
    final upcoming = races.where((r) => r.isNotYetOpen);
    if (upcoming.isNotEmpty) {
      final day = istDay(upcoming.first.registrationOpensAt);
      return 'Registration opens soon${day == null ? '' : ' (first race opens $day)'}. We will remind you.';
    }
    return 'No race is open for registration right now. We will remind you as soon as one opens.';
  }

  static final _title = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppTheme.obsidianHeadings,
  );
  static final _body = TextStyle(
    fontSize: 13,
    color: AppTheme.charcoalBody,
    height: 1.45,
  );

  @override
  Widget build(BuildContext context) {
    final d = draft;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (header != null) ...[header!, const SizedBox(height: 16)],
        Text(
          'Welcome, ${(d?.firstName ?? '').isEmpty ? 'runner' : d!.firstName}',
          style: TextStyle(
            fontFamily: AppTheme.displayFamily,
            fontSize: 22,
            fontWeight: FontWeight.w400,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'You are registered as a runner. Choose your race to get your registration number, bib and race-day details.',
          style: _body,
        ),
        const SizedBox(height: 16),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Next step: choose your race', style: _title),
              const SizedBox(height: 6),
              Text(_nextStep, style: _body),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: onChoose,
                  child: Text(
                    races.any((r) => r.isBookable || _approved(r))
                        ? 'Choose my race'
                        : 'See the races',
                  ),
                ),
              ),
              if (racesLoaded)
                for (final r in races) ...[
                  const Divider(height: 24),
                  _raceLine(r),
                ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (d != null) ...[
          _details(
            'Your saved runner details',
            [
              ('Name', d.fullName),
              ('Date of birth', formatDay(d.dateOfBirth)),
              ('Name on bib', d.bibName),
              ('T-shirt size', d.tshirtSize),
              ('City', [d.city, d.state].where((s) => s.isNotEmpty).join(', ')),
            ],
            'Update my details',
            onProfile,
          ),
          const SizedBox(height: 12),
          _details(
            'Emergency and medical',
            [
              (
                'Emergency contact',
                d.emergencyName.isEmpty
                    ? ''
                    : '${d.emergencyName} (${d.emergencyRelation})',
              ),
              (
                'Emergency mobile',
                d.emergencyPhone.isEmpty ? '' : '+91 ${d.emergencyPhone}',
              ),
              ('Blood group', d.bloodGroup),
            ],
            'Update medical details',
            onMedical,
          ),
          const SizedBox(height: 12),
        ],
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How it works', style: _title),
              for (var i = 0; i < _howItWorks.length; i++) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i + 1}. ', style: _body),
                    Expanded(child: Text(_howItWorks[i], style: _body)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _raceLine(RaceCategory r) {
    final approved = _approved(r);
    final pending = appealFor(appeals, r)?['status'] == 'PENDING';
    final state = approved
        ? 'Late entry approved'
        : pending && !r.isBookable
        ? 'Late-entry request sent'
        : r.unavailableLabel ??
              r.fewPlacesLabel?.replaceFirst('Only', 'Open, only') ??
              'Open for registration';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.distance, style: _title),
              Text(r.title, style: _body),
              const SizedBox(height: 2),
              Text(
                state,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: r.isBookable || approved
                      ? AppTheme.successGreen
                      : AppTheme.slateMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(formatInr(r.fee), style: _title),
      ],
    );
  }

  Widget _details(
    String title,
    List<(String, String)> rows,
    String action,
    VoidCallback onAction,
  ) => StatusCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _title),
        const SizedBox(height: 6),
        for (final (label, value) in rows)
          Padding(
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
                    value.isEmpty ? '-' : value,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: onAction, child: Text(action)),
      ],
    ),
  );
}
