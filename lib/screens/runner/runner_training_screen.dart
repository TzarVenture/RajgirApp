import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';

/// Website /dashboard/runner/training: periodized plan, stats, mileage chart, week table, disclaimer.
class RunnerTrainingScreen extends StatelessWidget {
  final RunnerRegistration registration;
  const RunnerTrainingScreen({super.key, required this.registration});

  static final _phaseColor = {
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
    final notStarted = plan.currentWeek == 0;
    final finished = plan.currentWeek > plan.totalWeeks;
    // The week to work on now; week 1 until the plan starts.
    final focus = weeks.isEmpty
        ? null
        : weeks[(plan.currentWeek.clamp(1, weeks.length)) - 1];
    final race = '${registration.distance} ${registration.raceTitle}';

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Training plan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroCard(
            gradient: AppTheme.nightGradient,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusPill(
                  race,
                  color: const Color(0xFFF2C46A),
                  icon: Icons.flag_rounded,
                ),
                const SizedBox(height: 16),
                Text(
                  finished
                      ? 'Plan complete'
                      : notStarted
                      ? 'Starts soon'
                      : 'Week ${plan.currentWeek}',
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    fontSize: 34,
                    height: 1.1,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'of a ${plan.totalWeeks}-week plan for the ${registration.distance}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xB3FFFFFF),
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: plan.totalWeeks == 0
                        ? 0
                        : ((plan.currentWeek - 1).clamp(0, plan.totalWeeks) /
                                  plan.totalWeeks)
                              .toDouble(),
                    minHeight: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFFF4047)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GridView(
            // The cards grow with the text size, so large text is never cut off.
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 4 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 40 + MediaQuery.textScalerOf(context).scale(68),
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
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
          if (focus != null)
            _card(
              color: AppTheme.warmHeritage,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.flag_outlined,
                        size: 18,
                        color: AppTheme.stupaGoldDark,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          finished
                              ? 'Plan complete'
                              : notStarted
                              ? 'Plan starts ${fmt.format(focus.weekStart)}'
                              : 'Week ${plan.currentWeek} of ${plan.totalWeeks}: ${focus.phase}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    finished
                        ? 'Your build-up is done. Rest and recover well.'
                        : notStarted
                        ? '${plan.totalWeeks}-week build-up for the ${registration.distance}. ${plan.weeksUntilStart} weeks to go: keep a steady base of easy runs until then.'
                        : '${plan.daysToRace} days to race day.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.charcoalBody,
                      height: 1.45,
                    ),
                  ),
                  if (!finished) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        _kv(
                          notStarted ? 'Week 1 volume' : "This week's volume",
                          '${focus.weeklyKm} km',
                        ),
                        _kv('Long run', '${focus.longRunKm} km'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Focus: ${focus.focus}',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.charcoalBody,
                        height: 1.4,
                      ),
                    ),
                  ],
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
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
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
                                  style: TextStyle(
                                    fontSize: 11,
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
                            style: TextStyle(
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
                        fontWeight: FontWeight.w600,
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
          Text(
            'General guidance for healthy adults, not a personal coaching plan. Consult a doctor before starting if you have a medical condition.',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.slateMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _card({
    required Widget child,
    Color? color,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? AppTheme.surfaceElevated,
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
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
            ),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: AppTheme.coolGrey),
            ),
          ],
        ),
      );

  Widget _kv(String k, String v) => Text.rich(
    TextSpan(
      style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
      children: [
        TextSpan(text: '$k '),
        TextSpan(
          text: v,
          style: TextStyle(
            fontWeight: FontWeight.w600,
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
                      ? FontWeight.w600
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
