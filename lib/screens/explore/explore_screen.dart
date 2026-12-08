import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../widgets/animated_reveal.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  int _segment = 0; // 0 = Discover Rajgir, 1 = Pace & Fitness

  // Pace Calculator State
  double _paceDistanceKm = 21.0975;
  final _hoursCtrl = TextEditingController(text: '2');
  final _minsCtrl = TextEditingController(text: '0');

  // BMI Calculator State
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  @override
  void dispose() {
    _hoursCtrl.dispose();
    _minsCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Explore Rajgir'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                children: [
                  _segmentButton(0, Icons.explore_outlined, 'Discover Rajgir'),
                  _segmentButton(1, Icons.speed_rounded, 'Pace & Fitness'),
                ],
              ),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _segment == 0 ? _buildDiscoverTab() : _buildTrainingTab(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _segmentButton(int idx, IconData icon, String label) {
    final active = _segment == idx;
    return Expanded(
      child: AnimatedScaleTap(
        onTap: () => setState(() => _segment = idx),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppTheme.obsidianHeadings : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: active ? Colors.white : AppTheme.slateMuted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : AppTheme.slateMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDiscoverTab() {
    const sights = [
      (Icons.temple_buddhist_rounded, AppTheme.crimsonPrimary, 'Vishwa Shanti Stupa', 'Start & finish line atop Ratnagiri Hill.', 'Race Venue'),
      (Icons.landscape_rounded, AppTheme.stupaGoldDark, 'Griddhakuta Peak', 'Historic hilltop where the Lotus Sutra was taught.', 'Heritage'),
      (Icons.fort_rounded, Color(0xFF1D4ED8), 'Cyclopean Wall', '2,500-year-old ancient Magadha fortification.', 'Ancient'),
      (Icons.water_drop_rounded, Color(0xFF0F766E), 'Brahma Kund', 'Natural mineral hot springs visited for centuries.', 'Wellness'),
      (Icons.account_balance_rounded, Color(0xFF7C3AED), 'Nalanda Ruins', 'UNESCO World Heritage ancient university, 12 km away.', 'UNESCO'),
      (Icons.park_rounded, AppTheme.successGreen, 'Glass Bridge & Safari', 'Skywalk bridge and nature safari in Rajgir reserve.', 'Adventure'),
    ];

    const transport = [
      (Icons.flight_takeoff_rounded, 'By Air', 'Patna (PAT) / Gaya (GAY)', '2–2.5 hrs by road. Official AC race shuttles available.'),
      (Icons.train_rounded, 'By Train', 'Rajgir / Patna / Gaya Jn.', 'Direct station in Rajgir; main rail hubs nearby.'),
      (Icons.directions_car_rounded, 'By Road', 'NH-20 via Bakhtiyarpur', 'Approx. 100 km from Patna with regular taxis & buses.'),
    ];

    return ListView(
      key: const ValueKey('discover'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // 1. Compact Heritage Hero Card
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Image.asset(
                'assets/images/tile-heritage.jpg',
                height: 160,
                width: double.infinity,
                cacheWidth: 900,
                fit: BoxFit.cover,
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black.withValues(alpha: 0.15), Colors.black.withValues(alpha: 0.78)],
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MetricBadge(label: 'NALANDA, BIHAR', variant: BadgeVariant.gold),
                    SizedBox(height: 6),
                    Text(
                      '2,500 Years of Living Heritage',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 2. Horizontal Sightseeing Deck
        const Text(
          'Must-Visit Landmarks',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 148,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: sights.length,
            itemBuilder: (_, i) {
              final s = sights[i];
              return Container(
                width: 210,
                margin: const EdgeInsets.only(right: 10),
                child: StatusCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: s.$2.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(s.$1, color: s.$2, size: 18),
                          ),
                          MetricBadge(label: s.$5, variant: BadgeVariant.neutral),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.$3,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            s.$4,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted, height: 1.3),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),

        // 3. Getting to Rajgir
        const Text(
          'Getting to Rajgir',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 10),
        ...transport.map((t) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppTheme.crimsonSoft,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(t.$1, color: AppTheme.crimsonPrimary, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(t.$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  t.$3,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.crimsonPrimary),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(t.$4, style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )),
        const SizedBox(height: 10),

        // 4. Compact Emergency Bar
        StatusCard(
          backgroundColor: AppTheme.crimsonSoft,
          border: Border.all(color: AppTheme.crimsonBorder),
          padding: const EdgeInsets.all(14),
          child: const Row(
            children: [
              Icon(Icons.emergency_rounded, color: AppTheme.crimsonPrimary, size: 24),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Emergency Helplines',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'SOS: 112 • Ambulance: 108 • Police: 100 • Women: 1091',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.charcoalBody),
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

  Widget _buildTrainingTab() {
    final hours = int.tryParse(_hoursCtrl.text.trim()) ?? 0;
    final mins = int.tryParse(_minsCtrl.text.trim()) ?? 0;
    final totalMinutes = (hours * 60) + mins;
    final paceMinPerKm = totalMinutes > 0 && _paceDistanceKm > 0 ? totalMinutes / _paceDistanceKm : 0.0;
    final paceWholeMin = paceMinPerKm.floor();
    final paceSec = ((paceMinPerKm - paceWholeMin) * 60).round();
    final speedKmh = totalMinutes > 0 ? (_paceDistanceKm / (totalMinutes / 60.0)) : 0.0;

    final hMeters = (double.tryParse(_heightCtrl.text.trim()) ?? 0) / 100.0;
    final wKg = double.tryParse(_weightCtrl.text.trim()) ?? 0;
    final bmi = (hMeters > 0 && wKg > 0) ? wKg / (hMeters * hMeters) : null;

    String bmiLabel(double val) {
      if (val < 18.5) return 'Underweight';
      if (val < 25) return 'Healthy Range';
      if (val < 30) return 'Overweight';
      return 'Obese Range';
    }

    return ListView(
      key: const ValueKey('training'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.speed_rounded, color: AppTheme.crimsonPrimary),
                  SizedBox(width: 8),
                  Text('Race Pace Calculator', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          const opts = [
                            ('42.2K', 42.195),
                            ('21.1K', 21.0975),
                            ('10K', 10.0),
                            ('5K', 5.0),
                          ];
                          final opt = opts[i];
                          final selected = (_paceDistanceKm - opt.$2).abs() < 0.01;
                          return AnimatedScaleTap(
                            onTap: () => setState(() => _paceDistanceKm = opt.$2),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected ? AppTheme.crimsonPrimary : Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected ? AppTheme.crimsonPrimary : AppTheme.borderLight,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                opt.$1,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : AppTheme.obsidianHeadings,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _hoursCtrl,
                      label: 'Target Hours',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomTextField(
                      controller: _minsCtrl,
                      label: 'Target Minutes',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF141824),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text('Required Pace', style: TextStyle(fontSize: 11, color: Colors.white70)),
                        const SizedBox(height: 2),
                        Text(
                          totalMinutes > 0
                              ? '$paceWholeMin:${paceSec.toString().padLeft(2, '0')} /km'
                              : '--:--',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                      ],
                    ),
                    Container(width: 1, height: 34, color: Colors.white24),
                    Column(
                      children: [
                        const Text('Avg Speed', style: TextStyle(fontSize: 11, color: Colors.white70)),
                        const SizedBox(height: 2),
                        Text(
                          totalMinutes > 0 ? '${speedKmh.toStringAsFixed(1)} km/h' : '--',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFF5A5F)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.monitor_weight_outlined, color: AppTheme.stupaGoldDark),
                  SizedBox(width: 8),
                  Text('Runner Fitness & BMI Check', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _heightCtrl,
                      label: 'Height (cm)',
                      hint: 'e.g. 172',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomTextField(
                      controller: _weightCtrl,
                      label: 'Weight (kg)',
                      hint: 'e.g. 68',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              if (bmi != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.warmHeritage,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.stupaGoldBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Body Mass Index (BMI)', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        '${bmi.toStringAsFixed(1)} (${bmiLabel(bmi)})',
                        style: const TextStyle(fontWeight: FontWeight.w900, color: AppTheme.stupaGoldDark),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
