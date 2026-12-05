import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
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
  final String startTime;
  final String cutoff;
  final bool timed;
  final List<String> checkpoints;
  final Color bibColor;

  const _CategoryOpsInfo({
    required this.distance,
    required this.startTime,
    required this.cutoff,
    required this.timed,
    required this.checkpoints,
    required this.bibColor,
  });
}

const List<_CategoryOpsInfo> _kCategoryOps = [
  _CategoryOpsInfo(
    distance: '42.2 KM',
    startTime: '05:00 AM',
    cutoff: '6h 00m',
    timed: true,
    checkpoints: ['5K', '10K', '15K', 'Half', '25K', '30K', '35K', '40K', 'Finish'],
    bibColor: Color(0xFFE31B23),
  ),
  _CategoryOpsInfo(
    distance: '21.1 KM',
    startTime: '06:00 AM',
    cutoff: '3h 30m',
    timed: true,
    checkpoints: ['5K', '10K', '15K', 'Finish'],
    bibColor: Color(0xFF1D4ED8),
  ),
  _CategoryOpsInfo(
    distance: '10 KM',
    startTime: '06:45 AM',
    cutoff: '1h 40m',
    timed: true,
    checkpoints: ['5K', 'Finish'],
    bibColor: Color(0xFF15803D),
  ),
  _CategoryOpsInfo(
    distance: '5 KM',
    startTime: '07:30 AM',
    cutoff: '1h 00m',
    timed: false,
    checkpoints: ['Finish Line Celebration'],
    bibColor: Color(0xFFF5A623),
  ),
  _CategoryOpsInfo(
    distance: '3 KM',
    startTime: '08:00 AM',
    cutoff: '45m',
    timed: false,
    checkpoints: ['Family Fun Finish'],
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Races & Course Guide'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadEvents,
        child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Venue & Expo Schedule Card
          FadeSlideIn(
            index: 0,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFF9EF), Color(0xFFFBF3E0)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.stupaGoldBorder, width: 1.2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const MetricBadge(label: 'RACE WEEKEND • NOV 19–21, 2027', variant: BadgeVariant.gold),
                  const SizedBox(height: 10),
                  const Text(
                    'Vishwa Shanti Stupa, Ratnagiri Hills',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Start & Finish Line in Rajgir, Nalanda, Bihar. Expo & Bib Collection runs Nov 19–20 at Kund Ground, Rajgir.',
                    style: TextStyle(fontSize: 13, color: AppTheme.charcoalBody, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _expoChip('Nov 19 Expo', '10 AM – 8 PM'),
                      const SizedBox(width: 10),
                      _expoChip('Nov 20 Expo', '10 AM – 6 PM'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'Official Race Categories',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
          ),
          const SizedBox(height: 4),
          const Text(
            'All fees are 18% GST-inclusive and include official race T-shirt, hydration, medical support, and finisher medal.',
            style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 14),

          ..._categories.asMap().entries.map((entry) {
            final idx = entry.key;
            final cat = entry.value;
            final ops = _kCategoryOps.firstWhere(
              (o) => o.distance == cat.distance,
              orElse: () => _CategoryOpsInfo(
                distance: cat.distance,
                startTime: cat.formattedStartTime,
                cutoff: cat.formattedCutoff,
                timed: cat.isTimed,
                checkpoints: cat.isTimed ? ['5K', '10K', 'Finish'] : ['Finish Line Celebration'],
                bibColor: cat.isTimed ? AppTheme.crimsonPrimary : const Color(0xFF7C3AED),
              ),
            );
            return FadeSlideIn(
              index: idx + 1,
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
              child: StatusCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: ops.bibColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            cat.distance,
                            style: TextStyle(
                              color: ops.distance == '5 KM' ? AppTheme.obsidianHeadings : Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            cat.title,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
                      style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _specPill(Icons.schedule_rounded, 'Start ${cat.formattedStartTime}'),
                        _specPill(Icons.timer_outlined, 'Cut-off ${cat.formattedCutoff}'),
                        _specPill(Icons.cake_outlined, 'Min Age ${cat.minAge}'),
                        _specPill(
                          cat.isTimed ? Icons.sensors_rounded : Icons.celebration_rounded,
                          cat.isTimed ? 'RFID Chip Timed' : 'Non-Timed Fun Run',
                        ),
                        if (cat.spotsLeft != null)
                          _specPill(Icons.people_outline_rounded, '${cat.spotsLeft} spots left'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Checkpoints: ${ops.checkpoints.join(' → ')}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.slateMuted),
                    ),
                    const SizedBox(height: 14),
                    CustomButton(
                      text: 'Register for ${cat.distance}',
                      width: double.infinity,
                      height: 46,
                      onPressed: () => _openRegistration(context, cat.distance),
                    ),
                  ],
                ),
              ),
            ),
            );
          }),

          const SizedBox(height: 10),
          // Course Landmarks Card
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Historic Course Highlights',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 12),
                _landmarkRow('Vishwa Shanti Stupa', 'Start & finish line atop Ratnagiri Hill', '0.0 KM'),
                const Divider(height: 18),
                _landmarkRow('Cyclopean Wall', '2,500-year-old ancient Magadha fortification', 'Mid Circuit'),
                const Divider(height: 18),
                _landmarkRow('Ratnagiri Hills Climb', 'Scenic sunrise elevation through the five hills', 'Summit Loop'),
                const SizedBox(height: 10),
                Text(
                  'Race Day: ${AppConstants.raceDate} • Schedules provisional until final Race Handbook.',
                  style: const TextStyle(fontSize: 11, color: AppTheme.coolGrey),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _expoChip(String title, String hours) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.stupaGoldBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.stupaGoldDark)),
            Text(hours, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings)),
          ],
        ),
      ),
    );
  }

  Widget _specPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.obsidianHeadings),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.charcoalBody)),
        ],
      ),
    );
  }

  Widget _landmarkRow(String title, String sub, String tag) {
    return Row(
      children: [
        const Icon(Icons.place_rounded, color: AppTheme.crimsonPrimary, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              Text(sub, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
            ],
          ),
        ),
        MetricBadge(label: tag, variant: BadgeVariant.neutral),
      ],
    );
  }
}
