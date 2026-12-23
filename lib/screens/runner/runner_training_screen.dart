import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';

/// Website /dashboard/runner/training: periodized plan, stats, mileage chart, week table, disclaimer.
class RunnerTrainingScreen extends StatelessWidget {
  final RunnerRegistration registration;
  const RunnerTrainingScreen({super.key, required this.registration});

  static const _phaseColor = {
    'Base': Color(0xFF15803D),
    'Build': Color(0xFF1D4ED8),
    'Peak': AppTheme.crimsonPrimary,
    'Taper': Color(0xFFB45309),
    'Race week': Color(0xFF7C3AED),
  };

  @override
  Widget build(BuildContext context) {
    final ops = RunnerCategoryOps.fromRegistration(registration);
    final plan = TrainingPlanSummary.build(ops);
    final weeks = plan.weeks;
    final taper = weeks
        .where((w) => w.phase == 'Taper' || w.phase == 'Race week')
        .length;
    final peakWeekly = weeks.fold<int>(
      0,
      (m, w) => w.weeklyKm > m ? w.weeklyKm : m,
    );
    final longest = weeks.fold<int>(
      0,
      (m, w) => w.longRunKm > m ? w.longRunKm : m,
    );
    final fmt = DateFormat('d MMM yyyy');
    final short = DateFormat('d MMM');
    final first = weeks.isEmpty ? null : weeks.first;
    final race = '${registration.distance} ${registration.raceTitle}';

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Training Plan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Weekly Training Progression',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Periodized endurance build-up, weekend long run milestones, and safe taper schedule designed for the ${registration.distance}.',
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.slateMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(race, AppTheme.crimsonPrimary),
              _chip(
                '${plan.totalWeeks} Weeks Periodization',
                AppTheme.slateMuted,
              ),
            ],
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: [
              _stat(
                Icons.calendar_month_outlined,
                'Total Duration',
                '${plan.totalWeeks} Weeks',
                'Leading up to race weekend',
              ),
              _stat(
                Icons.trending_up_rounded,
                'Peak Weekly Volume',
                '$peakWeekly km',
                'Peak endurance loading',
              ),
              _stat(
                Icons.route_outlined,
                'Longest Long Run',
                '$longest km',
                'Key physiological test',
              ),
              _stat(
                Icons.battery_charging_full_rounded,
                'Taper Period',
                '$taper Weeks',
                'Glycogen & muscle restoration',
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (first != null)
            _card(
              color: AppTheme.warmHeritage,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.flag_outlined,
                        size: 18,
                        color: AppTheme.stupaGoldDark,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Plan starts ${fmt.format(first.weekStart)}',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    plan.weeksUntilStart > 0
                        ? '${plan.totalWeeks}-week build-up for the ${registration.distance}. ${plan.weeksUntilStart} weeks to go: keep a steady base of easy runs until then.'
                        : plan.currentWeek > plan.totalWeeks
                        ? 'Race week is here. Rest, hydrate and collect your kit at the expo.'
                        : 'You are in week ${plan.currentWeek} of ${plan.totalWeeks}. Stay consistent and listen to your body.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.charcoalBody,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      _kv('Week 1 volume', '${first.weeklyKm} km'),
                      _kv('Long run', '${first.longRunKm} km'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Focus: ${first.focus}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Interactive Mileage Progression',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Suggested weekly mileage ramp calculated backwards from race morning in Rajgir.',
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 150,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final w in weeks)
                        Expanded(
                          child: Tooltip(
                            message:
                                'W${w.week} ${w.phase}: ${w.weeklyKm} km (long ${w.longRunKm} km)',
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  height: peakWeekly == 0
                                      ? 0
                                      : 120 * w.weeklyKm / peakWeekly,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (_phaseColor[w.phase] ??
                                                AppTheme.slateMuted)
                                            .withValues(
                                              alpha: w.week == plan.currentWeek
                                                  ? 1
                                                  : 0.75,
                                            ),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  w.week.isOdd || w.week == weeks.length
                                      ? '${w.week}'
                                      : '',
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: AppTheme.slateMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    for (final e in _phaseColor.entries)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: e.value,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            e.key,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _card(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Week-by-week table',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                _row([
                  'Week',
                  'Starts',
                  'Phase',
                  'Weekly',
                  'Long run',
                ], header: true),
                for (final w in weeks)
                  _row(
                    [
                      '${w.week}',
                      short.format(w.weekStart),
                      w.phase,
                      '${w.weeklyKm} km',
                      '${w.longRunKm} km',
                    ],
                    highlight: w.week == plan.currentWeek,
                    phaseColor: _phaseColor[w.phase],
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'General guidance for healthy adults, not a personal coaching plan. Consult a doctor before starting if you have a medical condition.',
            style: TextStyle(
              fontSize: 11.5,
              color: AppTheme.slateMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _chip(String t, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: c.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      t,
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c),
    ),
  );

  Widget _card({
    required Widget child,
    Color? color,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.borderLight),
    ),
    child: child,
  );

  Widget _stat(IconData icon, String label, String value, String caption) =>
      _card(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: AppTheme.crimsonPrimary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: AppTheme.coolGrey),
            ),
          ],
        ),
      );

  Widget _kv(String k, String v) => RichText(
    text: TextSpan(
      style: const TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
      children: [
        TextSpan(text: '$k '),
        TextSpan(
          text: v,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: AppTheme.obsidianHeadings,
          ),
        ),
      ],
    ),
  );

  Widget _row(
    List<String> cells, {
    bool header = false,
    bool highlight = false,
    Color? phaseColor,
  }) {
    const flex = [1, 2, 2, 2, 2];
    return Container(
      color: header
          ? AppTheme.inputFill
          : (highlight ? AppTheme.crimsonSoft : null),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              flex: flex[i],
              child: Text(
                cells[i],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: header || i == 0
                      ? FontWeight.w800
                      : FontWeight.w500,
                  color: header
                      ? AppTheme.slateMuted
                      : (i == 2 && phaseColor != null
                            ? phaseColor
                            : AppTheme.charcoalBody),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
