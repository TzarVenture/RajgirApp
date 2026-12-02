import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/rajgir_drawer.dart';
import '../../widgets/status_card.dart';
import '../auth/login_screen.dart';
import '../group_partner/group_partner_dashboard_screen.dart';
import '../group_partner/group_partner_registration_screen.dart';
import '../influencer/influencer_registration_screen.dart';
import '../runner/runner_dashboard_screen.dart';
import '../runner/runner_registration_wizard.dart';
import '../volunteer/volunteer_dashboard_screen.dart';
import '../volunteer/volunteer_registration_screen.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const HomeScreen({super.key, this.onSelectTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ApiUser? _currentUser;
  bool _backendOnline = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _checkBackend();
  }

  Future<void> _loadUser() async {
    final cached = await SessionStorage.getCachedUser();
    if (mounted) setState(() => _currentUser = cached);

    try {
      final token = await SessionStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final fresh = await ApiClient().getMe();
        if (mounted) setState(() => _currentUser = fresh);
      } else if (mounted) {
        setState(() => _currentUser = null);
      }
    } catch (_) {}
  }

  Future<void> _checkBackend() async {
    try {
      final online = await ApiClient().checkHealth();
      if (mounted) setState(() => _backendOnline = online);
    } catch (_) {
      if (mounted) setState(() => _backendOnline = false);
    }
  }

  Duration _getCountdown() {
    final raceDay = DateTime.parse('${AppConstants.raceDate}T05:00:00+05:30');
    final diff = raceDay.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  void _navigateRequiresAuth(VoidCallback onAuthorized) {
    if (_currentUser != null) {
      onAuthorized();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            onLoginSuccess: () {
              Navigator.of(context).pop();
              _loadUser();
              onAuthorized();
            },
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final countdown = _getCountdown();
    final days = countdown.inDays;
    final hours = countdown.inHours % 24;
    final mins = countdown.inMinutes % 60;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      drawer: RajgirDrawer(
        currentUser: _currentUser,
        onSelectTab: widget.onSelectTab,
        onUserChanged: _loadUser,
      ),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 12,
        title: Builder(
          builder: (ctx) => InkWell(
            onTap: () => Scaffold.of(ctx).openDrawer(),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.menu_rounded, color: AppTheme.obsidianHeadings, size: 22),
                  const SizedBox(width: 8),
                  Image.asset(
                    'assets/images/mainLogo.png',
                    height: 32,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.directions_run_rounded,
                      color: AppTheme.crimsonPrimary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'RAJGIR MARATHON',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      Text(
                        AppConstants.brandSlogan.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          color: AppTheme.stupaGoldDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _backendOnline ? const Color(0xFFF0FDF4) : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _backendOnline ? const Color(0xFFBBF7D0) : const Color(0xFFFEE2E2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _backendOnline ? AppTheme.successGreen : AppTheme.errorRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _backendOnline ? 'LIVE' : 'OFFLINE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: _backendOnline ? AppTheme.successGreen : AppTheme.errorRed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadUser();
          await _checkBackend();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // 1. Hero Bento Card with real sunrise photography & frosted action panel
            _buildHeroBento(days, hours, mins),
            const SizedBox(height: 16),

            // 2. Signed-in Quick Hub Banner
            if (_currentUser != null) ...[
              _buildUserRoleBanner(),
              const SizedBox(height: 18),
            ],

            // 3. Stats Strip (matching frontend StatsStrip)
            _buildStatsGrid(),
            const SizedBox(height: 22),

            // 4. Race Categories (Quick Select)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Race Categories',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                TextButton(
                  onPressed: () => widget.onSelectTab?.call(1),
                  child: const Text(
                    'Full Guide →',
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...kRaceCategories.map(_buildRaceCategoryCard),

            const SizedBox(height: 20),

            // 5. Gateway Tiles with Photography (matching frontend HeroBento TILES)
            const Text(
              'Get Involved',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 4),
            const Text(
              'Volunteer crews, sponsors, tourism partners, and expo vendors.',
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
            const SizedBox(height: 12),

            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: [
                _buildPhotoGatewayTile(
                  image: 'assets/images/card_volunteers_team.png',
                  tag: 'Community & Crew',
                  title: 'Volunteer',
                  action: 'Join the crew',
                  onTap: () {
                    _navigateRequiresAuth(() {
                      if (_currentUser?.role == ApiRole.VOLUNTEER) {
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VolunteerDashboardScreen()));
                      } else {
                        Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const VolunteerRegistrationScreen()));
                      }
                    });
                  },
                ),
                _buildPhotoGatewayTile(
                  image: 'assets/images/tile-runners.jpg',
                  tag: 'Group & Partners',
                  title: 'Teams & Corp',
                  action: 'Onboard group',
                  onTap: () {
                    _navigateRequiresAuth(() {
                      if (isGroupOrPartnerRole(_currentUser?.role)) {
                        Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const GroupPartnerDashboardScreen()));
                      } else {
                        Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const GroupPartnerRegistrationScreen()));
                      }
                    });
                  },
                ),
                _buildPhotoGatewayTile(
                  image: 'assets/images/tile-heritage.jpg',
                  tag: 'Hospitality & Stay',
                  title: 'Tourism',
                  action: 'Plan your trip',
                  onTap: () => widget.onSelectTab?.call(2),
                ),
                _buildPhotoGatewayTile(
                  image: 'assets/images/tile-valley.jpg',
                  tag: 'Creators & Media',
                  title: 'Influencer',
                  action: 'Apply for pass',
                  onTap: () {
                    _navigateRequiresAuth(() {
                      Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const InfluencerRegistrationScreen()));
                    });
                  },
                ),
              ],
            ),

            const SizedBox(height: 24),

            // 6. Runner Safety & World-Class Amenities (matching frontend Amenities)
            const Text(
              'Runner Safety & Amenities',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 152,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _buildAmenityCard(
                    Icons.medical_services_outlined,
                    AppTheme.crimsonPrimary,
                    'Medical Response',
                    'Ambulances, paramedic bikes & aid tents every 1.5 km.',
                  ),
                  _buildAmenityCard(
                    Icons.water_drop_outlined,
                    const Color(0xFF2563EB),
                    'Hydration Stations',
                    'Chilled water, isotonic drinks, bananas & energy gels.',
                  ),
                  _buildAmenityCard(
                    Icons.timer_outlined,
                    AppTheme.stupaGoldDark,
                    'RFID Bib Timing',
                    'Electronic checkpoint splits & verified e-certificates.',
                  ),
                  _buildAmenityCard(
                    Icons.workspace_premium_outlined,
                    AppTheme.successGreen,
                    'Finisher Medals',
                    'Bespoke cast alloy medals featuring Vishwa Shanti Stupa.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroBento(int days, int hours, int mins) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/hero-scene.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: const Color(0xFFF5E9D3)),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: 0.90),
                      Colors.white.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.25),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'REGISTRATIONS OPEN',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFC928),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '21 NOV 2027 • RAJGIR',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.6),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'WHERE EVERY\nSTEP TELLS A',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                      color: AppTheme.obsidianHeadings,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const Text(
                    'STORY.',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                      color: AppTheme.crimsonPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Run through the heritage, hills and history of Rajgir, Bihar.',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.charcoalBody),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Frosted Action Panel
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                _countdownPill('$days', 'DAYS'),
                                const SizedBox(width: 6),
                                _countdownPill('$hours', 'HRS'),
                                const SizedBox(width: 6),
                                _countdownPill('$mins', 'MIN'),
                              ],
                            ),
                            ElevatedButton(
                              onPressed: () {
                                _navigateRequiresAuth(() {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const RunnerRegistrationWizard(initialDistance: '21.1 KM'),
                                    ),
                                  );
                                });
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.crimsonPrimary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Register', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                                  SizedBox(width: 4),
                                  Icon(Icons.arrow_forward_rounded, size: 15),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: kRaceCategories.map((c) {
                            return GestureDetector(
                              onTap: () {
                                _navigateRequiresAuth(() {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => RunnerRegistrationWizard(initialDistance: c.distance),
                                    ),
                                  );
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppTheme.borderLight),
                                ),
                                child: Text(
                                  c.distance.replaceAll(' KM', 'K'),
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _countdownPill(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.warmHeritage,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.stupaGoldBorder),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppTheme.stupaGoldDark),
          ),
        ],
      ),
    );
  }

  Widget _buildUserRoleBanner() {
    final role = _currentUser?.role?.name ?? 'ATHLETE';
    return StatusCard(
      backgroundColor: AppTheme.warmHeritage,
      border: Border.all(color: AppTheme.stupaGoldBorder, width: 1.2),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.stupaGoldBorder),
            ),
            child: const Icon(Icons.person_pin_rounded, color: AppTheme.stupaGoldDark, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, ${_currentUser?.fullName ?? 'Athlete'}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
                Text(
                  'Role: $role',
                  style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              if (_currentUser?.role == ApiRole.RUNNER) {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()));
              } else if (_currentUser?.role == ApiRole.VOLUNTEER) {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VolunteerDashboardScreen()));
              } else if (isGroupOrPartnerRole(_currentUser?.role)) {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupPartnerDashboardScreen()));
              } else {
                widget.onSelectTab?.call(3);
              }
            },
            child: const Text('My Hub →', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    const stats = [
      ('42.2 KM', 'Full Marathon', AppTheme.crimsonPrimary),
      ('5,000+', 'Expected Runners', AppTheme.obsidianHeadings),
      ('₹15L+', 'Prize Purse', AppTheme.stupaGoldDark),
      ('2,500 Yrs', 'Living Heritage', AppTheme.successGreen),
    ];

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.85,
      children: stats.map((s) {
        return StatusCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                s.$1,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: s.$3),
              ),
              const SizedBox(height: 2),
              Text(
                s.$2,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.slateMuted),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildRaceCategoryCard(RaceCategory cat) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        padding: const EdgeInsets.all(14),
        onTap: () {
          _navigateRequiresAuth(() {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => RunnerRegistrationWizard(initialDistance: cat.distance)),
            );
          });
        },
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppTheme.crimsonSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.crimsonBorder),
              ),
              child: Center(
                child: Text(
                  cat.distance.replaceAll(' ', '\n'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.crimsonPrimary,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cat.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    cat.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text('₹${cat.fee}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                      const SizedBox(width: 8),
                      MetricBadge(label: 'Min Age ${cat.minAge}', variant: BadgeVariant.neutral),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 15, color: AppTheme.crimsonPrimary),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoGatewayTile({
    required String image,
    required String tag,
    required String title,
    required String action,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              image,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: AppTheme.warmHeritage),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tag.toUpperCase(),
                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.stupaGoldDark),
                    ),
                    Text(
                      title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$action →',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmenityCard(IconData icon, Color tone, String title, String desc) {
    return Container(
      width: 210,
      margin: const EdgeInsets.only(right: 12),
      child: StatusCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: tone.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: tone, size: 22),
            ),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 4),
            Text(
              desc,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}
