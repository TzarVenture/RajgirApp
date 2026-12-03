import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/storage/session_storage.dart';
import '../core/utils/registration_guard.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../widgets/custom_button.dart';
import '../widgets/metric_badge.dart';
import '../widgets/status_card.dart';
import 'admin/admin_dashboard_screen.dart';
import 'auth/login_screen.dart';
import 'auth/signup_screen.dart';
import 'explore/explore_screen.dart';
import 'group_partner/group_partner_dashboard_screen.dart';
import 'home/home_screen.dart';
import 'influencer/influencer_dashboard_screen.dart';
import 'profile/profile_hub_screen.dart';
import 'races/races_screen.dart';
import 'runner/runner_dashboard_screen.dart';
import 'support/support_tickets_screen.dart';
import 'volunteer/volunteer_dashboard_screen.dart';

class MainShellScreen extends StatefulWidget {
  final int initialIndex;
  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _switchTab(int index) {
    if (index == _currentIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onSelectTab: _switchTab),
      const RacesScreen(),
      const ExploreScreen(),
      _MyHubTab(onSwitchTab: _switchTab),
      const ProfileHubScreen(),
    ];

    return Scaffold(
      body: Stack(
        children: List.generate(pages.length, (i) {
          final active = i == _currentIndex;
          return IgnorePointer(
            ignoring: !active,
            child: AnimatedOpacity(
              opacity: active ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: AnimatedScale(
                scale: active ? 1.0 : 0.985,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: pages[i],
              ),
            ),
          );
        }),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppTheme.borderLight, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _switchTab,
          backgroundColor: Colors.white,
          indicatorColor: AppTheme.crimsonSoft,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          height: 68,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: AppTheme.crimsonPrimary),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.flag_outlined),
              selectedIcon: Icon(Icons.flag_rounded, color: AppTheme.crimsonPrimary),
              label: 'Races',
            ),
            NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded, color: AppTheme.crimsonPrimary),
              label: 'Explore',
            ),
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard_rounded, color: AppTheme.crimsonPrimary),
              label: 'My Hub',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded, color: AppTheme.crimsonPrimary),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _MyHubTab extends StatefulWidget {
  final ValueChanged<int> onSwitchTab;
  const _MyHubTab({required this.onSwitchTab});

  @override
  State<_MyHubTab> createState() => _MyHubTabState();
}

class _MyHubTabState extends State<_MyHubTab> {
  ApiUser? _user;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _user = AuthProvider().currentUser;
    AuthProvider().addListener(_onAuthChanged);
    _load();
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() => _user = AuthProvider().currentUser);
    }
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final cached = await SessionStorage.getCachedUser();
    if (mounted) setState(() => _user = cached);

    try {
      final token = await SessionStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final fresh = await ApiClient().getMe();
        if (mounted) setState(() => _user = fresh);
      } else if (mounted) {
        setState(() => _user = null);
      }
    } catch (_) {}

    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('My Hub'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : _user == null
              ? _buildGuestView()
              : _buildSignedInHub(),
    );
  }

  Widget _buildGuestView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: AppTheme.crimsonSoft, shape: BoxShape.circle),
              child: const Icon(Icons.directions_run_rounded, size: 54, color: AppTheme.crimsonPrimary),
            ),
            const SizedBox(height: 20),
            const Text(
              'Your Personal Race Hub',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sign in or create an account to manage your race bib, Razorpay payment, volunteer shifts, group roster, or support tickets.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppTheme.slateMuted, height: 1.5),
            ),
            const SizedBox(height: 28),
            CustomButton(
              text: 'Sign In',
              width: double.infinity,
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())).then((_) => _load());
              },
            ),
            const SizedBox(height: 12),
            CustomButton(
              text: 'Create Account',
              variant: ButtonVariant.outline,
              width: double.infinity,
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignupScreen())).then((_) => _load());
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignedInHub() {
    final user = _user!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StatusCard(
            backgroundColor: AppTheme.warmHeritage,
            border: Border.all(color: AppTheme.stupaGoldBorder),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.person_rounded, color: AppTheme.stupaGoldDark, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.fullName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(user.email, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                      const SizedBox(height: 6),
                      MetricBadge(label: user.role?.name ?? 'PENDING ONBOARDING', variant: BadgeVariant.gold),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const Text(
            'Active Portal',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
          ),
          const SizedBox(height: 10),

          if (user.role == ApiRole.RUNNER)
            _hubActionTile(
              icon: Icons.directions_run_rounded,
              color: AppTheme.crimsonPrimary,
              title: 'Runner Dashboard & Digital Bib',
              subtitle: 'View bib, payment status, Expo QR pass, and race splits',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RunnerDashboardScreen())),
            )
          else if (user.role == ApiRole.VOLUNTEER)
            _hubActionTile(
              icon: Icons.volunteer_activism_rounded,
              color: AppTheme.stupaGoldDark,
              title: 'Volunteer Command Hub',
              subtitle: 'Check-in, duty status, station checklist, and SOS alerts',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VolunteerDashboardScreen())),
            )
          else if (user.role == ApiRole.INFLUENCER)
            _hubActionTile(
              icon: Icons.campaign_rounded,
              color: const Color(0xFFB45309),
              title: 'Creator & Media Hub',
              subtitle: 'Check media accreditation status, profile, and support',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InfluencerDashboardScreen())),
            )
          else if (RegistrationGuard.isStaffRole(user.role))
            _hubActionTile(
              icon: Icons.admin_panel_settings_rounded,
              color: const Color(0xFF111827),
              title: user.role == ApiRole.SUPER_ADMIN ? 'Super Admin Console' : 'Organizer Console',
              subtitle: 'Review pending applications, platform KPIs, and incidents',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminDashboardScreen())),
            )
          else if (isGroupOrPartnerRole(user.role))
            _hubActionTile(
              icon: Icons.groups_rounded,
              color: const Color(0xFF0284C7),
              title: 'Group & Partner Portal',
              subtitle: 'Manage runner roster, 50+ quota appeals, and profile',
              onTap: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GroupPartnerDashboardScreen())),
            )
          else ...[
            _hubActionTile(
              icon: Icons.directions_run_rounded,
              color: AppTheme.crimsonPrimary,
              title: 'Register as a Runner',
              subtitle: 'Pick 42.2K, 21.1K, 10K, 5K, or 3K & get your bib',
              onTap: () => RegistrationGuard.openRunnerRegistration(context, knownUser: user),
            ),
            _hubActionTile(
              icon: Icons.volunteer_activism_rounded,
              color: AppTheme.stupaGoldDark,
              title: 'Apply as a Volunteer',
              subtitle: 'Join the official Rajgir Marathon race crew',
              onTap: () => RegistrationGuard.openVolunteerRegistration(context, knownUser: user),
            ),
            _hubActionTile(
              icon: Icons.campaign_rounded,
              color: const Color(0xFF7C3AED),
              title: 'Creator & Media Accreditation',
              subtitle: 'Apply for influencer and media zone passes',
              onTap: () => RegistrationGuard.openInfluencerRegistration(context, knownUser: user),
            ),
            _hubActionTile(
              icon: Icons.business_center_rounded,
              color: const Color(0xFF0284C7),
              title: 'Group, Corporate, School & Partners',
              subtitle: 'Onboard teams, companies, schools, sponsors, or stalls',
              onTap: () => RegistrationGuard.openGroupPartnerRegistration(context, knownUser: user),
            ),
          ],

          const SizedBox(height: 12),
          _hubActionTile(
            icon: Icons.support_agent_rounded,
            color: AppTheme.successGreen,
            title: 'Help & Support Desk',
            subtitle: 'Raise a support ticket or check resolution updates',
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => SupportTicketsScreen(userRole: user.role))),
          ),
        ],
      ),
    );
  }

  Widget _hubActionTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTheme.coolGrey),
          ],
        ),
      ),
    );
  }
}
