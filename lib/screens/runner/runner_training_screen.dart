import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/status_card.dart';

class RunnerTrainingScreen extends StatelessWidget {
  final RunnerRegistration registration;
  const RunnerTrainingScreen({super.key, required this.registration});

  @override
  Widget build(BuildContext context) {
    final ops = RunnerCategoryOps.fromRegistration(registration);
    final plan = TrainingPlanSummary.build(ops);
    final taperWeeks = plan.weeks.where((w) => w.phase == 'Taper' || w.phase == 'Race week').length;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Weekly Training Plan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${registration.distance} ${registration.raceTitle}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 4),
            Text(
              'Periodized ${plan.totalWeeks}-week build-up with cut-back recovery weeks and race-week taper.',
              style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted, height: 1.4),
            ),
            const SizedBox(height: 16),

            // 2x2 Responsive Telemetry Grid
            Row(
              children: [
                Expanded(child: _statTile('Total Duration', '${plan.totalWeeks} Weeks', Icons.calendar_today_rounded)),
                const SizedBox(width: 10),
                Expanded(child: _statTile('Peak Volume', '${ops.peakWeeklyKm} km/wk', Icons.trending_up_rounded)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _statTile('Peak Long Run', '${ops.peakLongRunKm} km', Icons.directions_run_rounded)),
                const SizedBox(width: 10),
                Expanded(child: _statTile('Taper & Race', '$taperWeeks Weeks', Icons.bolt_rounded)),
              ],
            ),
            const SizedBox(height: 20),

            const Text(
              'Week-by-Week Schedule',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 10),

            ...plan.weeks.map((w) {
              final isCurrent = w.week == plan.currentWeek;
              final phaseColor = _phaseColor(w.phase);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: StatusCard(
                  backgroundColor: isCurrent ? AppTheme.crimsonSoft : Colors.white,
                  border: Border.all(
                    color: isCurrent ? AppTheme.crimsonPrimary : AppTheme.borderLight,
                    width: isCurrent ? 1.5 : 1,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Week ${w.week}${isCurrent ? " (Current)" : ""}',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: phaseColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              w.phase,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: phaseColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text('Weekly Target: ${w.weeklyKm} km',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.charcoalBody)),
                          Text('Weekend Long Run: ${w.longRunKm} km',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        w.focus,
                        style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted, height: 1.35),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _statTile(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.slateMuted)),
              ),
              Icon(icon, size: 16, color: AppTheme.crimsonPrimary),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings)),
        ],
      ),
    );
  }

  Color _phaseColor(String phase) {
    switch (phase) {
      case 'Peak':
        return AppTheme.crimsonPrimary;
      case 'Build':
        return const Color(0xFF1D4ED8);
      case 'Taper':
        return AppTheme.stupaGoldDark;
      case 'Race week':
        return AppTheme.successGreen;
      default:
        return AppTheme.slateMuted;
    }
  }
}
