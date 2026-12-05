import 'dart:async';
import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/animated_reveal.dart';
import '../../widgets/home_sections.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/rajgir_drawer.dart';
import '../../widgets/status_card.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const HomeScreen({super.key, this.onSelectTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ApiUser? _currentUser;
  bool _backendOnline = true;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;

  @override
  void initState() {
    super.initState();
    _currentUser = AuthProvider().currentUser;
    AuthProvider().addListener(_onAuthChanged);
    _loadUser();
    _checkBackend();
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

  void _onAuthChanged() {
    if (mounted) {
      setState(() => _currentUser = AuthProvider().currentUser);
    }
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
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
                    cacheWidth: 200,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.directions_run_rounded,
                      color: AppTheme.crimsonPrimary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'RAJGIR MARATHON',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                        Text(
                          AppConstants.brandSlogan.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: AppTheme.stupaGoldDark,
                          ),
                        ),
                      ],
                    ),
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
                    if (_backendOnline)
                      const PulsingDot(color: AppTheme.successGreen, size: 7)
                    else
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppTheme.errorRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                    const SizedBox(width: 6),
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
          await _loadEvents();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // 1. Hero Bento Card with real sunrise photography & frosted action panel
            FadeSlideIn(index: 0, child: _buildHeroBento()),
            const SizedBox(height: 12),

            // 2. Dark Highlights Ticker (matching frontend FactsMarquee)
            const FadeSlideIn(index: 1, child: FactsMarqueeBar()),
            const SizedBox(height: 16),

            // 3. Signed-in Quick Hub Banner
            if (_currentUser != null) ...[
              FadeSlideIn(index: 1, child: _buildUserRoleBanner()),
              const SizedBox(height: 18),
            ],

            // 4. Dark Stats Showcase (matching frontend QuickBand)
            const FadeSlideIn(index: 2, child: DarkStatsShowcase()),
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
            ..._categories.map(_buildRaceCategoryCard),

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
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.18,
              children: [
                _buildPhotoGatewayTile(
                  color: const Color(0xFFE31B23),
                  image: 'assets/images/volunteerCard.jpg',
                  tag: 'Community & Crew',
                  title: "I'm a volunteer",
                  action: 'Join the crew',
                  onTap: () {
                    RegistrationGuard.openVolunteerRegistration(context, knownUser: _currentUser)
                        .then((_) => _loadUser());
                  },
                ),
                _buildPhotoGatewayTile(
                  color: const Color(0xFF1D4ED8),
                  image: 'assets/images/tile-runners.jpg',
                  tag: 'Group & Partners',
                  title: 'Teams & Corp',
                  action: 'Onboard group',
                  onTap: () {
                    RegistrationGuard.openGroupPartnerRegistration(context, knownUser: _currentUser)
                        .then((_) => _loadUser());
                  },
                ),
                _buildPhotoGatewayTile(
                  color: const Color(0xFF0F766E),
                  image: 'assets/images/tile-heritage.jpg',
                  tag: 'Hospitality & Stay',
                  title: "I'm in tourism",
                  action: 'Plan your trip',
                  onTap: () => widget.onSelectTab?.call(2),
                ),
                _buildPhotoGatewayTile(
                  color: const Color(0xFFB45309),
                  image: 'assets/images/tile-valley.jpg',
                  tag: 'Creators & Media',
                  title: "I'm a creator",
                  action: 'Apply for pass',
                  onTap: () {
                    RegistrationGuard.openInfluencerRegistration(context, knownUser: _currentUser)
                        .then((_) => _loadUser());
                  },
                ),
              ],
            ),

            const SizedBox(height: 22),

            // 6. How It Works (matching frontend HowItWorks)
            const HowItWorksSection(),

            const SizedBox(height: 22),

            // 7. Why Rajgir Heritage Card (matching frontend WhyRajgir)
            WhyRajgirCard(onExplore: () => widget.onSelectTab?.call(2)),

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

            const SizedBox(height: 24),

            // 9. Quick Answers FAQ (matching frontend Faq)
            const FaqSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroBento() {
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
                cacheWidth: 1080,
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
                      Colors.black.withValues(alpha: 0.72),
                      Colors.black.withValues(alpha: 0.56),
                      Colors.black.withValues(alpha: 0.36),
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
                          color: AppTheme.crimsonPrimary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'REGISTRATIONS OPEN',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                        ),
                        child: const Text(
                          '21 NOV 2027 • RAJGIR',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        height: 1.08,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                      children: [
                        TextSpan(text: 'Where every step\ntells a '),
                        TextSpan(
                          text: 'story.',
                          style: TextStyle(color: Color(0xFFFF5A5F)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Run through the heritage, hills and history of Rajgir, Bihar.',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.90),
                      height: 1.4,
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
                        const _LiveCountdownRow(),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              RegistrationGuard.openRunnerRegistration(
                                context,
                                initialDistance: _categories.isNotEmpty ? _categories.first.distance : null,
                                knownUser: _currentUser,
                              ).then((_) => _loadUser());
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.crimsonPrimary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('Register Now', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                SizedBox(width: 6),
                                Icon(Icons.arrow_forward_rounded, size: 16),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            children: _categories.map((c) {
                            return GestureDetector(
                              onTap: () {
                                RegistrationGuard.openRunnerRegistration(
                                  context,
                                  initialDistance: c.distance,
                                  knownUser: _currentUser,
                                ).then((_) => _loadUser());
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
              final dash = RegistrationGuard.dashboardForRole(_currentUser?.role);
              if (dash != null) {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => dash));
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

  Widget _buildRaceCategoryCard(RaceCategory cat) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        padding: const EdgeInsets.all(14),
        onTap: () {
          RegistrationGuard.openRunnerRegistration(
            context,
            initialDistance: cat.distance,
            knownUser: _currentUser,
          ).then((_) => _loadUser());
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
    required Color color,
    required String image,
    required String tag,
    required String title,
    required String action,
    required VoidCallback onTap,
  }) {
    return AnimatedScaleTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.75), width: 2),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      image,
                      fit: BoxFit.cover,
                      cacheWidth: 200,
                      errorBuilder: (_, __, ___) => Container(
                        color: Colors.white.withValues(alpha: 0.2),
                        child: const Icon(Icons.directions_run_rounded, color: Colors.white, size: 22),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tag.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  action,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ],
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

class _LiveCountdownRow extends StatefulWidget {
  const _LiveCountdownRow();

  @override
  State<_LiveCountdownRow> createState() => _LiveCountdownRowState();
}

class _LiveCountdownRowState extends State<_LiveCountdownRow> {
  static final DateTime _raceStart = DateTime.parse('${AppConstants.raceDate}T05:00:00+05:30');
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _computeRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = _computeRemaining();
      setState(() => _remaining = next);
      if (next == Duration.zero) {
        _timer.cancel();
      }
    });
  }

  Duration _computeRemaining() {
    final diff = _raceStart.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _pad2(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    if (_remaining == Duration.zero) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: AppTheme.warmHeritage,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.stupaGoldBorder),
        ),
        child: const Text(
          'RACE DAY IS HERE!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
            color: AppTheme.crimsonPrimary,
          ),
        ),
      );
    }

    final days = _remaining.inDays;
    final hours = _remaining.inHours % 24;
    final mins = _remaining.inMinutes % 60;
    final secs = _remaining.inSeconds % 60;

    final cells = [
      ('$days', 'DAYS'),
      (_pad2(hours), 'HRS'),
      (_pad2(mins), 'MIN'),
      (_pad2(secs), 'SECS'),
    ];

    return Row(
      children: [
        for (int i = 0; i < cells.length; i++) ...[
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: AppTheme.warmHeritage,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.stupaGoldBorder),
              ),
              child: Column(
                children: [
                  Text(
                    cells[i].$1,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.obsidianHeadings,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    cells[i].$2,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: AppTheme.stupaGoldDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i < cells.length - 1) const SizedBox(width: 8),
        ],
      ],
    );
  }
}
