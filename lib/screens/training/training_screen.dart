import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/status_card.dart';

class TrainingScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const TrainingScreen({super.key, this.onSelectTab});

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  String _selectedDistance = '21.1 KM';
  // Pace calculator
  bool _paceByTargetTime = true;
  final _hoursCtrl = TextEditingController(text: '2');
  final _minsCtrl = TextEditingController(text: '0');
  final _secsCtrl = TextEditingController(text: '0');
  final _paceMinCtrl = TextEditingController(text: '5');
  final _paceSecCtrl = TextEditingController(text: '30');

  // BMI calculator
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _hoursCtrl.dispose();
    _minsCtrl.dispose();
    _secsCtrl.dispose();
    _paceMinCtrl.dispose();
    _paceSecCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final live = await ApiClient().getPublicEvents();
      if (mounted && live.isNotEmpty) {
        setState(() {
          _categories = live;
          if (!_categories.any((c) => c.distance == _selectedDistance)) {
            _selectedDistance = _categories.first.distance;
          }
        });
      }
    } catch (_) {}
  }

  RaceCategory get _activeCategory => _categories.firstWhere(
    (c) => c.distance == _selectedDistance,
    orElse: () => _categories.first,
  );

  Color _phaseColor(String phase) {
    final p = phase.toLowerCase();
    if (p.contains('base')) return const Color(0xFF0F766E);
    if (p.contains('build')) return const Color(0xFF1D4ED8);
    if (p.contains('peak')) return AppTheme.crimsonPrimary;
    if (p.contains('taper')) return AppTheme.stupaGoldDark;
    return AppTheme.slateMuted;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Training'),
        actions: [
          NotificationsBellButton(
            onOpenChatTab: () => widget.onSelectTab?.call(2),
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(text: 'Plan'),
            Tab(text: 'Pace'),
            Tab(text: 'BMI & Tips'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildTrainingPlanTab(),
          _buildPaceCalculatorTab(),
          _buildBmiAndGuidesTab(),
        ],
      ),
    );
  }

  Widget _buildDistanceSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _categories.map((c) {
        final active = c.distance == _selectedDistance;
        return Material(
          color: active ? AppTheme.crimsonPrimary : AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => setState(() => _selectedDistance = c.distance),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: active
                      ? AppTheme.crimsonPrimary
                      : AppTheme.borderLight,
                  width: 1.2,
                ),
              ),
              child: Text(
                c.distance,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : AppTheme.obsidianHeadings,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTrainingPlanTab() {
    final cat = _activeCategory;
    final ops = RunnerCategoryOps(
      distance: cat.distance,
      startTime: cat.startTime,
      cutoffMinutes: cat.cutoffMinutes,
      isTimed: cat.isTimed,
      distanceKm: RunnerCategoryOps.parseDistanceKm(cat.distance),
      bibColor: AppTheme.crimsonPrimary,
      bibInk: Colors.white,
      checkpoints: const [],
      planWeeks: _planWeeksFor(cat.distance),
      peakWeeklyKm: _peakWeeklyFor(cat.distance),
      peakLongRunKm: _peakLongFor(cat.distance),
    );
    final plan = TrainingPlanSummary.build(ops);
    final maxWeekly = plan.weeks.fold<int>(
      1,
      (m, w) => w.weeklyKm > m ? w.weeklyKm : m,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDistanceSelector(),
              const SizedBox(height: 12),
              Text(
                plan.daysToRace > 0
                    ? '${plan.daysToRace} days to race day${plan.weeksUntilStart > 0 ? ', plan starts in ${plan.weeksUntilStart} weeks' : ''}'
                    : 'Race day has passed',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.charcoalBody,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _metricTile(
                      Icons.calendar_month_rounded,
                      '${plan.totalWeeks} Wks',
                      'Duration',
                      const Color(0xFF1D4ED8),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricTile(
                      Icons.trending_up_rounded,
                      '${ops.peakWeeklyKm} km',
                      'Peak/Wk',
                      AppTheme.crimsonPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _metricTile(
                      Icons.directions_run_rounded,
                      '${ops.peakLongRunKm} km',
                      'Long Run',
                      const Color(0xFF0F766E),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Visual Weekly Volume Bar Chart
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.equalizer_rounded,
                          size: 18,
                          color: AppTheme.crimsonPrimary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Weekly Volume Curve',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                      ],
                    ),
                    _phaseLegend(),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 112,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: plan.weeks.map((w) {
                    final ratio = (w.weeklyKm / maxWeekly).clamp(0.12, 1.0);
                    final color = _phaseColor(w.phase);
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '${w.weeklyKm}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Flexible(
                              child: FractionallySizedBox(
                                heightFactor: ratio,
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'W${w.week}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.charcoalBody,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Visual Week-by-Week Cards
        ...plan.weeks.map((w) {
          final color = _phaseColor(w.phase);
          final weekRatio = (w.weeklyKm / maxWeekly).clamp(0.05, 1.0);
          final longRatio =
              (w.longRunKm / (ops.peakLongRunKm > 0 ? ops.peakLongRunKm : 1))
                  .clamp(0.05, 1.0);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: StatusCard(
              border: w.week == plan.currentWeek
                  ? Border.all(color: AppTheme.crimsonPrimary, width: 1.5)
                  : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (w.week == plan.currentWeek) ...[
                    Text(
                      'This week',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            'W${w.week}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: color,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Starts ${DateFormat('d MMM yyyy').format(w.weekStart)}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.obsidianHeadings,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${w.weeklyKm} km total · ${w.longRunKm} km long',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          w.phase,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    w.focus,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.charcoalBody,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _miniBar(
                          'Weekly',
                          '${w.weeklyKm} km',
                          weekRatio,
                          color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _miniBar(
                          'Long Run',
                          '${w.longRunKm} km',
                          longRatio,
                          AppTheme.stupaGoldDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        _smallPrint(_generalAdvice),
      ],
    );
  }

  static const _generalAdvice =
      'General guidance only, not medical advice. Check with a doctor before starting a training programme.';

  Widget _smallPrint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, color: AppTheme.slateMuted, height: 1.4),
    ),
  );

  Widget _phaseLegend() {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        _dot('Base', const Color(0xFF0F766E)),
        _dot('Build', const Color(0xFF1D4ED8)),
        _dot('Peak', AppTheme.crimsonPrimary),
        _dot('Taper', AppTheme.stupaGoldDark),
      ],
    );
  }

  Widget _dot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.slateMuted,
          ),
        ),
      ],
    );
  }

  Widget _miniBar(String label, String val, double ratio, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.coolGrey,
              ),
            ),
            Text(
              val,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: AppTheme.inputFill,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _metricTile(IconData icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.slateMuted,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDurationMin(double totalMinutes) {
    final totalSec = (totalMinutes * 60).round();
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Widget _buildPaceCalculatorTab() {
    final km = RunnerCategoryOps.parseDistanceKm(_selectedDistance);
    final double paceMinPerKm;
    final double finishMin;
    if (_paceByTargetTime) {
      final h = int.tryParse(_hoursCtrl.text.trim()) ?? 0;
      final m = int.tryParse(_minsCtrl.text.trim()) ?? 0;
      final s = int.tryParse(_secsCtrl.text.trim()) ?? 0;
      finishMin = h * 60 + m + s / 60;
      paceMinPerKm = (km > 0 && finishMin > 0) ? finishMin / km : 0.0;
    } else {
      final pm = int.tryParse(_paceMinCtrl.text.trim()) ?? 0;
      final ps = int.tryParse(_paceSecCtrl.text.trim()) ?? 0;
      paceMinPerKm = pm + (ps / 60.0);
      finishMin = paceMinPerKm > 0 ? paceMinPerKm * km : 0.0;
    }
    // Rounded to whole seconds once, so it never reads "5:60".
    final paceText = _formatDurationMin(paceMinPerKm);
    final splits = [
      if (paceMinPerKm > 0) ...[
        for (var k = 5; k < km; k += 5) ('$k km', paceMinPerKm * k),
        ('Finish', finishMin),
      ],
    ];

    final speedKmh = paceMinPerKm > 0 ? (60 / paceMinPerKm) : 0.0;
    final zoneLabel = paceMinPerKm <= 0
        ? '--'
        : paceMinPerKm < 4.5
        ? 'Fast Race'
        : paceMinPerKm < 5.8
        ? 'Tempo'
        : paceMinPerKm < 7.0
        ? 'Steady'
        : 'Easy';
    final zoneColor = paceMinPerKm <= 0
        ? AppTheme.slateMuted
        : paceMinPerKm < 4.5
        ? AppTheme.crimsonPrimary
        : paceMinPerKm < 5.8
        ? AppTheme.stupaGoldDark
        : const Color(0xFF0F766E);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDistanceSelector(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('By target time')),
                      selected: _paceByTargetTime,
                      selectedColor: AppTheme.crimsonSoft,
                      onSelected: (_) =>
                          setState(() => _paceByTargetTime = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('By pace')),
                      selected: !_paceByTargetTime,
                      selectedColor: AppTheme.crimsonSoft,
                      onSelected: (_) =>
                          setState(() => _paceByTargetTime = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_paceByTargetTime)
                Row(
                  children: [
                    Expanded(
                      child: CustomTextField(
                        controller: _hoursCtrl,
                        label: 'Hours',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomTextField(
                        controller: _minsCtrl,
                        label: 'Min',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomTextField(
                        controller: _secsCtrl,
                        label: 'Sec',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: CustomTextField(
                        controller: _paceMinCtrl,
                        label: 'Pace Min (/km)',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomTextField(
                        controller: _paceSecCtrl,
                        label: 'Pace Sec (/km)',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Visual Pace Hero Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.darkPanel,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.speed_rounded,
                        color: Color(0xFFFDE68A),
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _paceByTargetTime ? 'TARGET PACE' : 'FINISH TIME',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFFDE68A),
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: zoneColor.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      zoneLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _paceByTargetTime
                    ? (paceMinPerKm > 0 ? '$paceText /km' : '--:-- /km')
                    : (finishMin > 0 ? _formatDurationMin(finishMin) : '--:--'),
                style: const TextStyle(
                  fontFamily: AppTheme.displayFamily,
                  fontSize: 38,
                  fontWeight: FontWeight.w400,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                speedKmh > 0
                    ? '${speedKmh.toStringAsFixed(1)} km/h · ${km.toStringAsFixed(1)} km'
                    : '${km.toStringAsFixed(1)} km',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 14),
              if (splits.isEmpty)
                const Text(
                  'Enter a valid time or pace.',
                  style: TextStyle(fontSize: 13, color: Colors.white70),
                ),
              for (final (label, minutes) in splits)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Colors.white12)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                      Text(
                        _formatDurationMin(minutes),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBmiAndGuidesTab() {
    final hCm = double.tryParse(_heightCtrl.text.trim()) ?? 0;
    final wKg = double.tryParse(_weightCtrl.text.trim()) ?? 0;
    final bmi = (hCm > 0 && wKg > 0) ? wKg / ((hCm / 100) * (hCm / 100)) : null;

    final bmiStatus = bmi == null
        ? 'Enter height & weight'
        : bmi < 18.5
        ? 'Underweight'
        : bmi < 25
        ? 'Healthy'
        : bmi < 30
        ? 'Overweight'
        : 'Obese';
    final bmiColor = bmi == null
        ? AppTheme.slateMuted
        : bmi < 18.5
        ? const Color(0xFF1D4ED8)
        : bmi < 25
        ? AppTheme.successGreen
        : bmi < 30
        ? AppTheme.stupaGoldDark
        : AppTheme.crimsonPrimary;
    final bmiFraction = bmi == null ? 0.5 : ((bmi - 14) / 22).clamp(0.03, 0.97);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.monitor_weight_outlined,
                    color: AppTheme.crimsonPrimary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'BMI Meter',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  if (bmi != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: bmiColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${bmi.toStringAsFixed(1)} · $bmiStatus',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: bmiColor,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _heightCtrl,
                      label: 'Height (cm)',
                      hint: '175',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomTextField(
                      controller: _weightCtrl,
                      label: 'Weight (kg)',
                      hint: '70',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Visual BMI Spectrum Bar
              LayoutBuilder(
                builder: (context, constraints) {
                  final markerX = (constraints.maxWidth - 14) * bmiFraction;
                  return Column(
                    children: [
                      SizedBox(
                        height: 20,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 20,
                                    child: Container(
                                      height: 10,
                                      color: const Color(0xFF3B82F6),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 30,
                                    child: Container(
                                      height: 10,
                                      color: AppTheme.successGreen,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 25,
                                    child: Container(
                                      height: 10,
                                      color: AppTheme.stupaGoldDark,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 25,
                                    child: Container(
                                      height: 10,
                                      color: AppTheme.crimsonPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (bmi != null)
                              Positioned(
                                left: markerX,
                                child: Container(
                                  width: 14,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceElevated,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: bmiColor,
                                      width: 2.5,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '14',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          Text(
                            '18.5',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          Text(
                            '25',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          Text(
                            '30',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          Text(
                            '36+',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        _smallPrint(
          'BMI is a rough guide only. Consult a doctor before starting a new training programme.',
        ),
        const SizedBox(height: 10),

        _visualGuideCard(
          icon: Icons.water_drop_rounded,
          color: const Color(0xFF1D4ED8),
          title: 'Hydration',
          tiles: const [
            _GuideMetric('400–600 ml', '2h Pre-Run'),
            _GuideMetric('150–250 ml', 'Every 20m'),
            _GuideMetric('Electrolytes', '60m+ Runs'),
          ],
          tips: const [
            'Rajgir mornings are humid: take water at every hydration point.',
            'Pale-yellow urine is a good sign you are hydrated.',
          ],
        ),
        _visualGuideCard(
          icon: Icons.restaurant_rounded,
          color: AppTheme.stupaGoldDark,
          title: 'Nutrition',
          tiles: const [
            _GuideMetric('2 Days', 'Light Carbs'),
            _GuideMetric('2–3 hrs', 'Pre-Race Meal'),
            _GuideMetric('< 45 min', 'Recovery'),
          ],
          tips: const [
            'Carb-load lightly: rice, pasta, roti, banana. Keep breakfast familiar.',
            'For half and full marathons, take 30-60 g of carbs per hour (gels, dates, banana).',
            'Recover with carbs plus protein.',
          ],
        ),
        _visualGuideCard(
          icon: Icons.accessibility_new_rounded,
          color: AppTheme.crimsonPrimary,
          title: 'Warm-up & Stretch',
          tiles: const [
            _GuideMetric('5–10 min', 'Easy Jog'),
            _GuideMetric('30 sec', 'Post Stretch'),
            _GuideMetric('Rest', 'If Sharp Pain'),
          ],
          tips: const [
            'Add leg swings to the warm-up jog.',
            'After runs stretch calves, quads, hamstrings and hip flexors, 30 seconds each side.',
            'Foam-roll the calves and IT band on rest days.',
          ],
        ),
        _smallPrint(_generalAdvice),
      ],
    );
  }

  Widget _visualGuideCard({
    required IconData icon,
    required Color color,
    required String title,
    required List<_GuideMetric> tiles,
    required List<String> tips,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: tiles
                  .map(
                    (t) => Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.baseCanvas,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Column(
                          children: [
                            Text(
                              t.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            for (final tip in tips)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  tip,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.charcoalBody,
                    height: 1.4,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  int _planWeeksFor(String d) {
    final km = RunnerCategoryOps.parseDistanceKm(d);
    return km >= 30
        ? 16
        : km >= 15
        ? 12
        : km >= 8
        ? 8
        : km >= 4
        ? 6
        : 4;
  }

  int _peakWeeklyFor(String d) {
    final km = RunnerCategoryOps.parseDistanceKm(d);
    if ((km - 42.2).abs() < 0.5) return 60;
    if ((km - 21.1).abs() < 0.5) return 40;
    if ((km - 10).abs() < 0.5) return 30;
    if ((km - 5).abs() < 0.5) return 20;
    return (km * 1.45 + 2).round().clamp(12, 70);
  }

  int _peakLongFor(String d) {
    final km = RunnerCategoryOps.parseDistanceKm(d);
    if ((km - 42.2).abs() < 0.5) return 32;
    if ((km - 21.1).abs() < 0.5) return 18;
    if ((km - 10).abs() < 0.5) return 12;
    if ((km - 5).abs() < 0.5) return 7;
    return (km * 0.78).round().clamp(4, 32);
  }
}

class _GuideMetric {
  final String value;
  final String label;
  const _GuideMetric(this.value, this.label);
}
