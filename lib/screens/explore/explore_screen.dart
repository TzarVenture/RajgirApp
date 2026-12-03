import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Pace Calculator State
  double _paceDistanceKm = 21.0975;
  final _hoursCtrl = TextEditingController(text: '2');
  final _minsCtrl = TextEditingController(text: '0');

  // BMI Calculator State
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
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
        title: const Text('Explore Rajgir & Training'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.crimsonPrimary,
          unselectedLabelColor: AppTheme.slateMuted,
          indicatorColor: AppTheme.crimsonPrimary,
          tabs: const [
            Tab(text: 'Tourism & Travel'),
            Tab(text: 'Training Tools'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTourismTab(),
          _buildTrainingTab(),
        ],
      ),
    );
  }

  Widget _buildTourismTab() {
    const sights = [
      ('Vishwa Shanti Stupa', 'Gleaming white peace pagoda on Ratnagiri Hill; the marathon start and finish line.', 'Race Venue'),
      ('Griddhakuta (Vulture Peak)', 'Where the Buddha is said to have taught the Lotus Sutra. A short, scenic climb.', 'Buddhist Heritage'),
      ('Cyclopean Wall', 'Remains of a roughly 2,500-year-old fortification of ancient Magadha.', 'Ancient History'),
      ('Brahma Kund Hot Springs', 'Natural mineral hot springs and temples visited by pilgrims for centuries.', 'Pilgrimage'),
      ('Nalanda Ruins', 'UNESCO World Heritage site of the ancient university, about 12 km away.', 'UNESCO Site'),
      ('Glass Bridge & Nature Safari', 'Zoo safari and the glass skywalk bridge in the Rajgir forest reserve.', 'Adventure'),
    ];

    const transport = [
      ('Air', 'Patna (PAT) or Gaya (GAY) Airport', 'About 2–2.5 hours by road. Official AC shuttles available as race add-ons.'),
      ('Train', 'Rajgir Station / Patna & Gaya Jn.', 'Rajgir has a direct railway station; Patna Jn. and Gaya Jn. are main hubs.'),
      ('Road', 'Patna – Bakhtiyarpur – Rajgir', 'Approx. 100 km by road via NH-20 with regular buses and taxis.'),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              Image.asset(
                'assets/images/tile-heritage.jpg',
                height: 170,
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
                      colors: [Colors.transparent, Colors.black.withValues(alpha: 0.72)],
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
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        const Text(
          'Must-Visit Landmarks',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 10),
        ...sights.map((s) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(s.$1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        ),
                        MetricBadge(label: s.$3, variant: BadgeVariant.neutral),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(s.$2, style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted, height: 1.4)),
                  ],
                ),
              ),
            )),

        const SizedBox(height: 16),
        const Text(
          'Getting to Rajgir',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 10),
        ...transport.map((t) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MetricBadge(label: t.$1, variant: BadgeVariant.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text(t.$3, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )),

        const SizedBox(height: 16),
        StatusCard(
          backgroundColor: AppTheme.crimsonSoft,
          border: Border.all(color: AppTheme.crimsonBorder),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Emergency Helplines',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary),
              ),
              SizedBox(height: 8),
              Text(
                'National Emergency: 112  •  Ambulance: 108\nPolice: 100  •  Women Helpline: 1091',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.charcoalBody, height: 1.6),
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
      padding: const EdgeInsets.all(16),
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
                          return GestureDetector(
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
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.warmHeritage,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.stupaGoldBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text('REQUIRED PACE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.stupaGoldDark)),
                        const SizedBox(height: 2),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: Text(
                            paceMinPerKm > 0 ? '$paceWholeMin:${paceSec.toString().padLeft(2, '0')} /km' : '--:--',
                            key: ValueKey('pace_${paceWholeMin}_$paceSec'),
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      children: [
                        const Text('AVG SPEED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.stupaGoldDark)),
                        const SizedBox(height: 2),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: Text(
                            speedKmh > 0 ? '${speedKmh.toStringAsFixed(1)} km/h' : '--',
                            key: ValueKey('speed_${speedKmh.toStringAsFixed(1)}'),
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
                          ),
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
                  Icon(Icons.monitor_heart_outlined, color: AppTheme.stupaGoldDark),
                  SizedBox(width: 8),
                  Text('BMI Check', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _heightCtrl,
                      label: 'Height (cm)',
                      hint: 'e.g. 175',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomTextField(
                      controller: _weightCtrl,
                      label: 'Weight (kg)',
                      hint: 'e.g. 70',
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (bmi != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('BMI: ${bmi.toStringAsFixed(1)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    MetricBadge(label: bmiLabel(bmi), variant: BadgeVariant.gold),
                  ],
                )
              else
                const Text('Enter height and weight to calculate BMI.', style: TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
            ],
          ),
        ),
      ],
    );
  }
}
