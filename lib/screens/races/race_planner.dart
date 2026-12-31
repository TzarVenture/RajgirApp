import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/race_entry_rules.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

/// 'h:mm:ss'.
String planTime(num seconds) {
  final s = seconds.round();
  String two(int n) => '$n'.padLeft(2, '0');
  return '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}';
}

/// Clock time reached [seconds] after a start such as '05:30'.
String arrivalClock(String startTime, num seconds) {
  final parts = startTime.split(':');
  final h = int.tryParse(parts.first) ?? 6;
  final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  final total = (h * 3600 + m * 60 + seconds.round()) % 86400;
  return RunnerCategoryOps.formatClock(
    '${total ~/ 3600}:${total % 3600 ~/ 60}',
  );
}

/// Pick a distance and a pace, see the finish time, the checkpoint times and whether that beats
/// the cut-off (website "The heritage course").
class RacePlanner extends StatefulWidget {
  final List<RaceCategory> races;

  /// Null when the person cannot register as a runner (they already have a role).
  final ValueChanged<RaceCategory>? onRegister;
  const RacePlanner({super.key, required this.races, this.onRegister});

  @override
  State<RacePlanner> createState() => _RacePlannerState();
}

class _RacePlannerState extends State<RacePlanner> {
  static const _presets = [('Easy', 450), ('Steady', 360), ('Fast', 300)];
  int _selected = 0;

  /// Seconds per kilometre.
  int _pace = 360;

  static String _paceText(num secondsPerKm) {
    final s = secondsPerKm.round();
    return '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')} /km';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.races.isEmpty) return const SizedBox.shrink();
    final race = widget.races[_selected.clamp(0, widget.races.length - 1)];
    final km = RunnerCategoryOps.parseDistanceKm(race.distance);
    final total = km * _pace;
    final cutoff = race.cutoffMinutes * 60;
    final spare = cutoff - total;
    final stops = RunnerCategoryOps.checkpointsFor(race)
        .where((c) => c.km < km - 0.3)
        .toList();
    final label = TextStyle(fontSize: 13, color: AppTheme.slateMuted);
    final strong = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppTheme.obsidianHeadings,
    );

    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (i, r) in widget.races.indexed)
                ChoiceChip(
                  label: Text(r.distance),
                  selected: r == race,
                  onSelected: (_) => setState(() => _selected = i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            planTime(total),
            style: TextStyle(
              fontFamily: AppTheme.displayFamily,
              fontSize: 34,
              fontWeight: FontWeight.w400,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          Text(
            'Finish around ${arrivalClock(race.startTime, total)} (start ${race.formattedStartTime})',
            style: label,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text('Your pace', style: label)),
              Text(_paceText(_pace), style: strong),
            ],
          ),
          Slider(
            value: _pace.toDouble(),
            min: 210,
            max: 600,
            divisions: 78,
            activeColor: AppTheme.crimsonPrimary,
            semanticFormatterCallback: _paceText,
            onChanged: (v) => setState(() => _pace = v.round()),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final (name, pace) in _presets)
                ChoiceChip(
                  label: Text(name),
                  selected: _pace == pace,
                  onSelected: (_) => setState(() => _pace = pace),
                ),
            ],
          ),
          if (cutoff > 0) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  spare >= 0
                      ? Icons.check_circle_outline_rounded
                      : Icons.warning_amber_rounded,
                  size: 20,
                  color: spare >= 0
                      ? AppTheme.successGreen
                      : AppTheme.warningOrange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${planTime(spare.abs())} ${spare >= 0 ? 'inside' : 'over'} the ${race.cutoffLabel} cut-off. Keep ${_paceText((cutoff / km).floor())} or faster to finish in time.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.charcoalBody,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const Divider(height: 28),
          if (stops.isEmpty)
            Text(
              race.isTimed ? 'Timed at the start and finish.' : 'This run is untimed. Finish at your own pace and enjoy it.',
              style: label,
            )
          else ...[
            Text('Timing checkpoints', style: strong),
            for (final c in stops)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(c.label, style: label)),
                    Text(planTime(c.km * _pace), style: strong),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          Text(
            'Every distance starts and finishes at the Vishwa Shanti Stupa. The certified course map will be published before race day.',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.slateMuted,
              height: 1.4,
            ),
          ),
          if (widget.onRegister != null) ...[
            const SizedBox(height: 14),
            CustomButton(
              text: race.isBookable
                  ? 'Register for ${race.distance}'
                  : 'Sign up and choose later',
              width: double.infinity,
              onPressed: () => widget.onRegister!(race),
            ),
          ],
        ],
      ),
    );
  }
}

/// The remaining parts of the website's home page: runner care, running clubs and partners.
class RaceExtras extends StatelessWidget {
  /// A person who already has a role is not asked to register a club.
  final bool canRegister;
  const RaceExtras({super.key, required this.canRegister});

  static const _care = [
    (Icons.medical_services_outlined, 'Medical aid every 1.5 km'),
    (Icons.water_drop_outlined, 'Hydration and electrolytes'),
    (Icons.timer_outlined, 'RFID chip timing, SMS splits'),
    (Icons.military_tech_outlined, 'Finisher medal'),
    (Icons.lock_outline_rounded, 'Secure baggage and changing'),
    (Icons.restaurant_rounded, 'Recovery breakfast'),
  ];
  static const _partners = [
    'Bihar Tourism',
    'Athletics Fed. Stds',
    'Nalanda Admin',
    'Magadha Heritage',
    'Apollo Health Partner',
    'Enerzal Hydration',
  ];

  @override
  Widget build(BuildContext context) {
    final body = TextStyle(
      fontSize: 14,
      color: AppTheme.charcoalBody,
      height: 1.45,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Runner care on race day'),
        StatusCard(
          child: Column(
            spacing: 12,
            children: [
              for (final (icon, text) in _care)
                Row(
                  children: [
                    Icon(icon, size: 20, color: AppTheme.crimsonPrimary),
                    const SizedBox(width: 12),
                    Expanded(child: Text(text, style: body)),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeader(title: 'Bring your running club or crew to Rajgir'),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Reserved team canopies, custom club bibs, bulk registration discounts and team leaderboard trophies.',
                style: body,
              ),
              if (canRegister) ...[
                const SizedBox(height: 12),
                CustomButton(
                  text: 'Register your club',
                  variant: ButtonVariant.outline,
                  width: double.infinity,
                  onPressed: () =>
                      RegistrationGuard.openGroupPartnerRegistration(
                        context,
                        initialTrack: 'team',
                      ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        const SectionHeader(title: 'Partners and supporters'),
        StatusCard(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in _partners)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Text(name, style: const TextStyle(fontSize: 13)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
