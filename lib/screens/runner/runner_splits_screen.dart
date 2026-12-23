import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/status_card.dart';

class RunnerSplitsScreen extends StatefulWidget {
  final RunnerRegistration registration;
  const RunnerSplitsScreen({super.key, required this.registration});

  @override
  State<RunnerSplitsScreen> createState() => _RunnerSplitsScreenState();
}

class _RunnerSplitsScreenState extends State<RunnerSplitsScreen> {
  late Timer _timer;
  late Duration _remaining;

  RunnerRegistration get reg => widget.registration;
  late final RunnerCategoryOps ops = RunnerCategoryOps.fromRegistration(reg);

  @override
  void initState() {
    super.initState();
    _remaining = _computeRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _remaining = _computeRemaining());
      }
    });
  }

  Duration _computeRemaining() {
    final diff = ops.gunStartDateTimeIst.difference(DateTime.now().toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetSec = ops.targetFinishSeconds(reg.estimatedFinishTime);
    final ageGroup = ops.ageGroupFor(reg);

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Race & Splits')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Badges
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _pill(
                  '${reg.distance} ${reg.raceTitle}',
                  AppTheme.crimsonSoft,
                  AppTheme.crimsonPrimary,
                ),
                _pill(
                  ops.isTimed ? 'RFID Chip Timed' : 'Open Fun Run',
                  ops.isTimed ? const Color(0xFFEFF6FF) : AppTheme.inputFill,
                  ops.isTimed ? const Color(0xFF1D4ED8) : AppTheme.slateMuted,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Live Countdown Card
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Live Race Countdown',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                      ),
                      _pill(
                        RunnerEventInfo.raceDateDisplay,
                        AppTheme.crimsonSoft,
                        AppTheme.crimsonPrimary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gun time ${ops.formattedStartTime} IST · ${RunnerEventInfo.startFinishVenue}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildCountdownRow(),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Course & Timing Specifications
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Course & Timing Specifications',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _specRow('Category', '${reg.distance} ${reg.raceTitle}'),
                  _specRow('Age Group', ageGroup),
                  _specRow('Gun Start', '${ops.formattedStartTime} IST'),
                  if (ops.isTimed && ops.checkpoints.isNotEmpty)
                    _specRow(
                      'Timing Tech',
                      'RFID timing mat at ${ops.checkpoints.map((c) => c.label).join(', ')}',
                    ),
                  _specRow(
                    'Cut-off',
                    '${ops.formattedCutoff} (closes ${ops.courseClosesClock})',
                  ),
                  _specRow(
                    'Expected Finish',
                    targetSec != null
                        ? '${ops.formatDuration(targetSec)} (${ops.targetPaceLabel(targetSec)})'
                        : (ops.isTimed
                              ? 'Not on file. Contact the runner help desk to add one; it sets your target pace band.'
                              : 'Non-timed run'),
                  ),
                  _specRow(
                    'Start / Finish',
                    RunnerEventInfo.startFinishVenue,
                    isLast: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Official Results or Planned Checkpoints
            if (reg.result != null) ...[
              _buildPublishedResultCard(reg.result!),
            ] else if (ops.isTimed) ...[
              _buildPlannedCheckpointsCard(targetSec),
            ] else ...[
              StatusCard(
                backgroundColor: AppTheme.warmHeritage,
                border: Border.all(color: AppTheme.stupaGoldBorder),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.directions_run_rounded,
                      color: AppTheme.stupaGoldDark,
                      size: 26,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Non-Timed Community Fun Run',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'This category is a non-timed heritage run without RFID split mats. Collect your race kit at the expo and enjoy the scenic Vishwa Shanti Stupa route!',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.charcoalBody,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCountdownRow() {
    if (_remaining == Duration.zero) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.successGreen.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'Race Day Has Arrived!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppTheme.successGreen,
          ),
        ),
      );
    }
    final days = _remaining.inDays;
    final hours = _remaining.inHours % 24;
    final mins = _remaining.inMinutes % 60;
    final secs = _remaining.inSeconds % 60;

    return Row(
      children: [
        Expanded(child: _countdownBox(days.toString(), 'DAYS')),
        const SizedBox(width: 8),
        Expanded(child: _countdownBox(hours.toString().padLeft(2, '0'), 'HRS')),
        const SizedBox(width: 8),
        Expanded(child: _countdownBox(mins.toString().padLeft(2, '0'), 'MIN')),
        const SizedBox(width: 8),
        Expanded(child: _countdownBox(secs.toString().padLeft(2, '0'), 'SEC')),
      ],
    );
  }

  Widget _countdownBox(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.obsidianHeadings,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Colors.white60,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPublishedResultCard(RaceResult result) {
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Official Race Timing',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
              _pill(
                result.status,
                AppTheme.successGreen.withValues(alpha: 0.12),
                AppTheme.successGreen,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _timeBox(
                  'Net Chip Time',
                  result.formatSeconds(result.netTimeSeconds),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _timeBox(
                  'Gun Time',
                  result.formatSeconds(result.gunTimeSeconds),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _rankCol('Overall', '#${result.overallRank ?? '--'}'),
              _rankCol('Gender', '#${result.genderRank ?? '--'}'),
              _rankCol('Category', '#${result.categoryRank ?? '--'}'),
            ],
          ),
          if (result.splits.isNotEmpty) ...[
            const Divider(height: 24),
            const Text(
              'RFID Checkpoint Splits',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 8),
            ...result.splits.map(
              (s) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${s.label} (${s.distanceKm.toStringAsFixed(1)} km)',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      s.formattedTime,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlannedCheckpointsCard(int? targetSec) {
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RFID Timing Checkpoints',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            targetSec != null
                ? 'Projected split times based on your target finish (${ops.formatDuration(targetSec)}).'
                : 'Live chip splits will populate here as you cross each timing mat on race day.',
            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 12),
          ...ops.checkpoints.map((cp) {
            final estSec = (targetSec != null && ops.distanceKm > 0)
                ? (targetSec * (cp.km / ops.distanceKm)).round()
                : null;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.inputFill,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.flag_outlined,
                        size: 16,
                        color: AppTheme.crimsonPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${cp.label} Mat',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    estSec != null
                        ? '${cp.km.toStringAsFixed(1)} km · ~${ops.formatDuration(estSec)}'
                        : '${cp.km.toStringAsFixed(1)} km · Pending',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _timeBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.crimsonSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.crimsonBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.crimsonPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: AppTheme.crimsonPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rankCol(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
        ),
      ],
    );
  }

  Widget _specRow(String label, String value, {bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(bottom: BorderSide(color: AppTheme.borderLight)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.slateMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
