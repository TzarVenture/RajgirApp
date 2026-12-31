import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import 'share_card.dart';
import '../../widgets/modern_kit.dart';
import '../../models/certificate_model.dart';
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

  /// Usual course character per distance (website raceCategory.ts); staff can set their own.
  String get _terrain {
    final own = reg.raceCategory?.terrain ?? '';
    if (own.isNotEmpty) return own;
    return switch (ops.distanceKm) {
      42.195 => 'Rolling hills & valley',
      21.0975 => 'Moderate scenic incline',
      10 => 'Forested heritage trail',
      5 => 'Flat valley route',
      3 => 'Flat scenic circuit',
      _ => 'Rajgir heritage route',
    };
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
      appBar: AppBar(
        title: const Text('Race & results'),
        actions: [
          IconButton(
            tooltip: 'Share your race',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => showShareCard(context, reg),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeroCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: StatusPill(
                          ops.isTimed ? 'RFID chip timed' : 'Open fun run',
                          color: Colors.white,
                          icon: ops.isTimed
                              ? Icons.sensors_rounded
                              : Icons.directions_walk_rounded,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          RunnerEventInfo.raceDateDisplay,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xB3FFFFFF),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    reg.raceTitle.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w600,
                      color: Color(0xB3FFFFFF),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      reg.distance,
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFamily,
                        fontSize: 44,
                        height: 1.05,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Gun time ${ops.formattedStartTime} IST · ${RunnerEventInfo.startFinishVenue}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: Color(0xB3FFFFFF),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildCountdownRow(),
                  if (_remaining > Duration.zero &&
                      _remaining < const Duration(days: 7)) ...[
                    const SizedBox(height: 12),
                    const StatusPill(
                      'Race week: collect your kit at the expo',
                      color: Color(0xFFF2C46A),
                      icon: Icons.inventory_2_outlined,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Course & Timing Specifications
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Course & Timing Specifications',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _specRow('Category', '${reg.distance} ${reg.raceTitle}'),
                  _specRow('Age Group', ageGroup),
                  _specRow('Elevation & Route', _terrain),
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
                child: Row(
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
                              fontWeight: FontWeight.w600,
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
      final over = ops.isRaceOver;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              over ? 'Race complete' : 'Your race is under way',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              over && reg.result != null
                  ? 'See your official result and splits below.'
                  : 'Results and splits appear here once the timing team publishes them.',
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xD9FFFFFF),
                height: 1.4,
              ),
            ),
          ],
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
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: AppTheme.displayFamily,
              fontSize: 22,
              fontWeight: FontWeight.w400,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white60,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPublishedResultCard(RaceResult result) {
    final finished = result.status == 'FINISHED';
    final net = result.netTimeSeconds;
    final splits = [...result.splits]
      ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    if (finished &&
        net != null &&
        !splits.any((s) => (s.distanceKm - ops.distanceKm).abs() < 0.01)) {
      splits.add(
        ApiSplit(
          label: 'Finish',
          distanceKm: ops.distanceKm,
          elapsedSeconds: net,
        ),
      );
    }
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Official race timing',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _pill(
                resultStatusLabel(result.status),
                finished
                    ? AppTheme.successGreen.withValues(alpha: 0.12)
                    : AppTheme.stupaGoldLight,
                finished ? AppTheme.successGreen : AppTheme.stupaGoldDark,
              ),
            ],
          ),
          if (finished) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _timeBox('Net (chip) time', ops.formatDuration(net)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _timeBox(
                    'Gun time',
                    ops.formatDuration(result.gunTimeSeconds),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _specRow(
              'Average pace',
              net == null ? '-' : RunnerCategoryOps.pace(net, ops.distanceKm),
            ),
            _specRow('Overall rank', rankLabel(result.overallRank)),
            _specRow('Gender rank', rankLabel(result.genderRank)),
            _specRow(
              'Age-group rank',
              rankLabel(result.categoryRank),
              isLast: true,
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'If you think this is wrong, contact the help desk.',
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
          ],
          if (splits.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              'Checkpoint splits',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            for (var i = 0; i < splits.length; i++)
              _splitRow(splits[i], i == 0 ? null : splits[i - 1]),
            const SizedBox(height: 8),
            Text(
              'Official chip times from the timing partner. Net time runs from when you crossed the start mat.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.slateMuted,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _km(double km) =>
      '${km.toStringAsFixed(km == km.roundToDouble() ? 0 : 2)} km';

  Widget _splitRow(ApiSplit s, ApiSplit? before) {
    final segment = s.elapsedSeconds - (before?.elapsedSeconds ?? 0);
    final km = s.distanceKm - (before?.distanceKm ?? 0);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${s.label} (${_km(s.distanceKm)})',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                ops.formatDuration(s.elapsedSeconds),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Split ${ops.formatDuration(segment)} at ${RunnerCategoryOps.pace(segment, km)}, average ${RunnerCategoryOps.pace(s.elapsedSeconds, s.distanceKm)}',
            style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildPlannedCheckpointsCard(int? targetSec) {
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'RFID Timing Checkpoints',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            targetSec != null
                ? 'Projected split times based on your target finish (${ops.formatDuration(targetSec)}).'
                : 'Live chip splits will populate here as you cross each timing mat on race day.',
            style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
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
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.flag_outlined,
                        size: 16,
                        color: AppTheme.crimsonPrimary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${cp.label} mat',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    estSec != null
                        ? '${cp.km.toStringAsFixed(1)} km · ~${ops.formatDuration(estSec)}'
                        : '${cp.km.toStringAsFixed(1)} km · Pending',
                    style: TextStyle(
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.crimsonBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.crimsonPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: AppTheme.crimsonPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _specRow(String label, String value, {bool isLast = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(bottom: BorderSide(color: AppTheme.borderLight)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(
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
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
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
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
