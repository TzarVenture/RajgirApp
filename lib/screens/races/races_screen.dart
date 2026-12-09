import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/runner_model.dart';
import '../../widgets/animated_reveal.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

class _CategoryOpsInfo {
  final String distance;
  final List<String> checkpoints;
  final Color bibColor;

  const _CategoryOpsInfo({
    required this.distance,
    required this.checkpoints,
    required this.bibColor,
  });
}

const List<_CategoryOpsInfo> _kCategoryOps = [
  _CategoryOpsInfo(
    distance: '42.2 KM',
    checkpoints: ['5K', '10K', '15K', 'Half', '25K', '30K', '35K', '40K', 'Finish'],
    bibColor: Color(0xFFE31B23),
  ),
  _CategoryOpsInfo(
    distance: '21.1 KM',
    checkpoints: ['5K', '10K', '15K', 'Finish'],
    bibColor: Color(0xFF1D4ED8),
  ),
  _CategoryOpsInfo(
    distance: '10 KM',
    checkpoints: ['5K', 'Finish'],
    bibColor: Color(0xFF15803D),
  ),
  _CategoryOpsInfo(
    distance: '5 KM',
    checkpoints: ['Finish Line'],
    bibColor: Color(0xFFF5A623),
  ),
  _CategoryOpsInfo(
    distance: '3 KM',
    checkpoints: ['Family Finish'],
    bibColor: Color(0xFF7C3AED),
  ),
];

class RacesScreen extends StatefulWidget {
  const RacesScreen({super.key});

  @override
  State<RacesScreen> createState() => _RacesScreenState();
}

class _RacesScreenState extends State<RacesScreen> {
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  String _filter = 'ALL'; // 'ALL' | 'TIMED' | 'FUN'

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    try {
      final live = await ApiClient().getPublicEvents();
      if (mounted && live.isNotEmpty) {
        setState(() => _categories = live);
      }
    } catch (_) {}
  }

  Future<void> _openRegistration(BuildContext context, String distance) async {
    await RegistrationGuard.openRunnerRegistration(context, initialDistance: distance);
  }

  List<RaceCategory> get _filteredCategories {
    if (_filter == 'TIMED') return _categories.where((c) => c.isTimed).toList();
    if (_filter == 'FUN') return _categories.where((c) => !c.isTimed).toList();
    return _categories;
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filteredCategories;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Races & Course'),
        actions: [
          IconButton(
            tooltip: 'Refresh Categories',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadEvents,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.crimsonPrimary,
        onRefresh: _loadEvents,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // 1. Compact Native Schedule & Expo Card
            FadeSlideIn(
              index: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF141824), Color(0xFF23293D)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.crimsonPrimary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'RACE DAY • 21 NOV 2027',
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          '18% GST Incl.',
                          style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Vishwa Shanti Stupa, Rajgir',
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _expoChip('Expo Day 1', '19 Nov • 10AM–7PM'),
                        const SizedBox(width: 8),
                        _expoChip('Expo Day 2', '20 Nov • 9AM–6PM'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Interactive Segmented Filter Bar
            Row(
              children: [
                _filterChip('ALL', 'All (${_categories.length})'),
                const SizedBox(width: 8),
                _filterChip('TIMED', 'Chip Timed'),
                const SizedBox(width: 8),
                _filterChip('FUN', 'Fun Runs'),
              ],
            ),
            const SizedBox(height: 14),

            // 3. Race Category Cards
            ...visible.asMap().entries.map((entry) {
              final idx = entry.key;
              final cat = entry.value;
              final ops = _kCategoryOps.firstWhere(
                (o) => o.distance == cat.distance,
                orElse: () => _CategoryOpsInfo(
                  distance: cat.distance,
                  checkpoints: cat.isTimed ? ['5K', '10K', 'Finish'] : ['Finish'],
                  bibColor: cat.isTimed ? AppTheme.crimsonPrimary : const Color(0xFF7C3AED),
                ),
              );

              String? windowLabel;
              BadgeVariant windowVariant = BadgeVariant.success;
              if (cat.registrationState == 'NOT_YET_OPEN') {
                windowLabel = cat.registrationOpensAt != null
                    ? 'Opens ${DateFormat('d MMM, h:mm a').format(cat.registrationOpensAt!.toLocal())}'
                    : 'Opens Soon';
                windowVariant = BadgeVariant.warning;
              } else if (cat.registrationState == 'CLOSED') {
                windowLabel = 'Closed';
                windowVariant = BadgeVariant.neutral;
              } else if (cat.isSoldOut) {
                windowLabel = 'Sold Out';
                windowVariant = BadgeVariant.warning;
              } else if (cat.spotsLeft != null) {
                windowLabel = '${cat.spotsLeft} spots left';
              }

              return FadeSlideIn(
                index: idx + 1,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: StatusCard(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                              decoration: BoxDecoration(
                                color: ops.bibColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                cat.distance,
                                style: TextStyle(
                                  color: ops.distance == '5 KM' ? AppTheme.obsidianHeadings : Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cat.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                                  ),
                                  if (windowLabel != null) ...[
                                    const SizedBox(height: 3),
                                    MetricBadge(label: windowLabel, variant: windowVariant),
                                  ],
                                ],
                              ),
                            ),
                            Text(
                              '₹${cat.fee}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.crimsonPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          cat.description,
                          style: const TextStyle(fontSize: 12.5, color: AppTheme.slateMuted, height: 1.35),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _specPill(Icons.schedule_rounded, cat.formattedStartTime),
                            _specPill(Icons.timer_outlined, 'Cut-off ${cat.formattedCutoff}'),
                            _specPill(Icons.cake_outlined, 'Age ${cat.minAge}+'),
                            _specPill(
                              cat.isTimed ? Icons.sensors_rounded : Icons.celebration_rounded,
                              cat.isTimed ? 'RFID Timed' : 'Fun Run',
                            ),
                            if (cat.terrain != null && cat.terrain!.isNotEmpty)
                              _specPill(Icons.terrain_rounded, cat.terrain!),
                          ],
                        ),
                        if (cat.perks.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: cat.perks
                                .map((perk) => Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0FDF4),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFFBBF7D0)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.check_circle_rounded, size: 12, color: AppTheme.successGreen),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              perk,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.charcoalBody,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ))
                                .toList(),
                          ),
                        ],
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              const Text(
                                'Route: ',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.slateMuted),
                              ),
                              ...ops.checkpoints.asMap().entries.map((cp) {
                                final isLast = cp.key == ops.checkpoints.length - 1;
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isLast ? AppTheme.crimsonSoft : AppTheme.inputFill,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        cp.value,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: isLast ? AppTheme.crimsonPrimary : AppTheme.charcoalBody,
                                        ),
                                      ),
                                    ),
                                    if (!isLast)
                                      const Padding(
                                        padding: EdgeInsets.symmetric(horizontal: 3),
                                        child: Icon(Icons.chevron_right_rounded, size: 13, color: AppTheme.coolGrey),
                                      ),
                                  ],
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        CustomButton(
                          text: cat.registrationState == 'NOT_YET_OPEN'
                              ? 'Opens Soon'
                              : cat.registrationState == 'CLOSED'
                                  ? 'Registration Closed'
                                  : cat.isSoldOut
                                      ? 'Sold Out'
                                      : 'Register for ${cat.distance}',
                          width: double.infinity,
                          height: 44,
                          onPressed: cat.isOpenForRegistration
                              ? () => _openRegistration(context, cat.distance)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(height: 8),

            // 4. Compact Course Landmarks
            StatusCard(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Course Landmarks',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  const SizedBox(height: 10),
                  _landmarkRow('Vishwa Shanti Stupa', 'Start & finish atop Ratnagiri Hill', '0.0 KM'),
                  const Divider(height: 16),
                  _landmarkRow('Cyclopean Wall', '2,500-year-old Magadha fortification', 'Mid Loop'),
                  const Divider(height: 16),
                  _landmarkRow('Ratnagiri Hills', 'Sunrise climb across the five hills', 'Summit'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String id, String label) {
    final active = _filter == id;
    return Expanded(
      child: AnimatedScaleTap(
        onTap: () => setState(() => _filter = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? AppTheme.obsidianHeadings : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? AppTheme.obsidianHeadings : AppTheme.borderLight),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : AppTheme.charcoalBody,
            ),
          ),
        ),
      ),
    );
  }

  Widget _expoChip(String title, String hours) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white70)),
            Text(hours, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _specPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: AppTheme.obsidianHeadings),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.charcoalBody)),
        ],
      ),
    );
  }

  Widget _landmarkRow(String title, String sub, String tag) {
    return Row(
      children: [
        const Icon(Icons.place_rounded, color: AppTheme.crimsonPrimary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              Text(sub, style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted)),
            ],
          ),
        ),
        MetricBadge(label: tag, variant: BadgeVariant.neutral),
      ],
    );
  }
}
