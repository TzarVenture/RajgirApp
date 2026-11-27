import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../auth/login_screen.dart';
import '../profile/profile_hub_screen.dart';
import '../runner/runner_registration_wizard.dart';
import '../runner/runner_dashboard_screen.dart';
import '../volunteer/volunteer_dashboard_screen.dart';
import '../volunteer/volunteer_registration_screen.dart';
import '../influencer/influencer_registration_screen.dart';
import '../group_partner/group_partner_registration_screen.dart';
import '../group_partner/group_partner_dashboard_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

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
    if (mounted) {
      setState(() {
        _currentUser = cached;
      });
    }

    try {
      final token = await SessionStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final fresh = await ApiClient().getMe();
        if (mounted) {
          setState(() {
            _currentUser = fresh;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _checkBackend() async {
    try {
      final online = await ApiClient().checkHealth();
      if (mounted) {
        setState(() {
          _backendOnline = online;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _backendOnline = false;
        });
      }
    }
  }

  // Calculate Countdown
  Duration _getCountdown() {
    final raceDay = DateTime.parse('${AppConstants.raceDate}T06:00:00+05:30');
    final diff = raceDay.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  Widget build(BuildContext context) {
    final countdown = _getCountdown();
    final days = countdown.inDays;
    final hours = countdown.inHours % 24;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset(
              'assets/images/mainLogo.png',
              height: 34,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.directions_run_rounded,
                color: AppTheme.crimsonPrimary,
                size: 28,
              ),
            ),
            const SizedBox(width: 10),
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
        actions: [
          // Live API status indicator
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                      _backendOnline ? 'LIVE API' : 'OFFLINE',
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
          IconButton(
            icon: const Icon(Icons.account_circle_outlined, color: AppTheme.obsidianHeadings, size: 26),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProfileHubScreen()),
              ).then((_) => _loadUser());
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadUser();
          await _checkBackend();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Banner with Countdown
              _buildHeroCountdownCard(days, hours),
              const SizedBox(height: 20),

              // Dynamic Hub / Active Role Banner if signed in
              if (_currentUser != null) _buildUserRoleHubCard(),

              const SizedBox(height: 16),

              // Section Header: Race Categories
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Race Categories',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  Text(
                    'Nov 21, 2027 • Rajgir, Bihar',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Category Cards List
              ...kRaceCategories.map((cat) => _buildRaceCategoryCard(cat)),

              const SizedBox(height: 24),

              // Section Header: Choose Your Track
              const Text(
                'Explore Participation Tracks',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Join thousands of athletes, volunteers, campus ambassadors, and corporate sponsors.',
                style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
              ),
              const SizedBox(height: 14),

              // Grid of Participation Tracks
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.15,
                children: [
                  _buildTrackCard(
                    title: 'Runner Hub',
                    subtitle: 'Bib, Timing & Splits',
                    icon: Icons.directions_run_rounded,
                    color: AppTheme.crimsonPrimary,
                    onTap: () {
                      _navigateRequiresAuth(() {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()),
                        );
                      });
                    },
                  ),
                  _buildTrackCard(
                    title: 'Volunteer Hub',
                    subtitle: 'Shifts, Duty & SOS',
                    icon: Icons.volunteer_activism_rounded,
                    color: AppTheme.stupaGold,
                    onTap: () {
                      _navigateRequiresAuth(() {
                        if (_currentUser?.role == ApiRole.VOLUNTEER) {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const VolunteerDashboardScreen()),
                          );
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const VolunteerRegistrationScreen()),
                          );
                        }
                      });
                    },
                  ),
                  _buildTrackCard(
                    title: 'Influencer Track',
                    subtitle: 'Press & Media Passes',
                    icon: Icons.campaign_rounded,
                    color: const Color(0xFF7C3AED),
                    onTap: () {
                      _navigateRequiresAuth(() {
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const InfluencerRegistrationScreen()),
                        );
                      });
                    },
                  ),
                  _buildTrackCard(
                    title: 'Group & Partners',
                    subtitle: 'Corporate & School',
                    icon: Icons.groups_rounded,
                    color: const Color(0xFF0284C7),
                    onTap: () {
                      _navigateRequiresAuth(() {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => isGroupOrPartnerRole(_currentUser?.role)
                                ? const GroupPartnerDashboardScreen()
                                : const GroupPartnerRegistrationScreen(),
                          ),
                        );
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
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

  Widget _buildHeroCountdownCard(int days, int hours) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF111827),
            Color(0xFF1F2937),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.crimsonPrimary.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.crimsonPrimary.withOpacity(0.4)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.flag_rounded, color: AppTheme.crimsonPrimary, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'OFFICIAL RACE DAY',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Text(
                'Sunday, Nov 21',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Run Through History.\nConquer Ratnagiri Hills.',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 18),

          // Countdown Blocks
          Row(
            children: [
              _buildCountdownBlock('$days', 'DAYS'),
              const SizedBox(width: 10),
              _buildCountdownBlock('$hours', 'HOURS'),
              const SizedBox(width: 10),
              _buildCountdownBlock('42.2K', 'MAX DIST'),
              const Spacer(),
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Register', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded, size: 14),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownBlock(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.stupaGold,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: Colors.white60,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserRoleHubCard() {
    final role = _currentUser?.role?.name ?? 'USER';
    return StatusCard(
      backgroundColor: AppTheme.warmHeritage,
      border: Border.all(color: AppTheme.stupaGoldBorder, width: 1.2),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.stupaGoldLight,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.stupaGoldBorder),
            ),
            child: const Icon(Icons.person_pin_rounded, color: AppTheme.stupaGoldDark, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, ${_currentUser?.fullName ?? 'Athlete'}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Active Role: $role',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.slateMuted,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () {
              if (_currentUser?.role == ApiRole.RUNNER) {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()),
                );
              } else if (_currentUser?.role == ApiRole.VOLUNTEER) {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const VolunteerDashboardScreen()),
                );
              } else if (isGroupOrPartnerRole(_currentUser?.role)) {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const GroupPartnerDashboardScreen()),
                );
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileHubScreen()),
                );
              }
            },
            child: const Text(
              'Open Hub',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.crimsonPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRaceCategoryCard(RaceCategory cat) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 58,
              height: 58,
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
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.crimsonPrimary,
                    height: 1.1,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cat.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    cat.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        '₹${cat.fee}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      const SizedBox(width: 8),
                      MetricBadge(
                        label: 'Min Age ${cat.minAge}',
                        variant: BadgeVariant.neutral,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () {
                _navigateRequiresAuth(() {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RunnerRegistrationWizard(initialDistance: cat.distance),
                    ),
                  );
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.surfaceElevated,
                foregroundColor: AppTheme.crimsonPrimary,
                elevation: 0,
                side: const BorderSide(color: AppTheme.crimsonPrimary, width: 1.2),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Select',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return StatusCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.slateMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
