import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/modern_kit.dart';
import '../auth/login_screen.dart';
import '../auth/role_chooser_screen.dart';
import '../auth/signup_screen.dart';
import '../chat/person_avatar.dart';
import '../feed/feed_screen.dart';
import '../group_partner/business_profile_screen.dart';
import '../home/how_it_works_screen.dart';
import '../influencer/influencer_dashboard_screen.dart';
import '../influencer/influencer_referrals_payouts_screen.dart';
import '../media/media_screen.dart';
import '../profile/notifications_screen.dart';
import '../profile/profile_hub_screen.dart';
import '../results/results_screen.dart';
import '../runner/runner_choose_race_screen.dart';
import '../runner/runner_connect_screen.dart';
import '../runner/runner_module_launcher.dart';
import '../support/support_tickets_screen.dart';
import '../tourism/tourism_marketplace_screen.dart';
import '../volunteer/volunteer_attendance_screen.dart';
import '../volunteer/volunteer_dashboard_screen.dart';
import '../volunteer/volunteer_desk_screen.dart';

/// "Me" tab: profile, the role's shortcuts, explore links, account and support.
/// Replaces the old side drawer so everything has one predictable home.
class MeScreen extends StatefulWidget {
  /// Opens one of the shell's tabs (legacy tab codes, see MainShellScreen).
  final ValueChanged<int>? onSelectTab;
  const MeScreen({super.key, this.onSelectTab});

  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  ApiUser? get _user => AuthProvider().currentUser;

  @override
  void initState() {
    super.initState();
    AuthProvider().addListener(_changed);
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You can sign back in any time with your email and password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    await ApiClient().logout();
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const LargeTitle('You', subtitle: 'Rajgir Marathon 2027'),
            const SizedBox(height: 8),
            if (user == null) _guestCard() else _profileCard(user),
            if (user != null && user.role == null) ...[
              const SizedBox(height: 14),
              _joinCard(),
            ],
            if (user?.role != null) ..._roleSection(user!.role!),
            const GroupLabel('Explore'),
            GroupCard(
              children: [
                if (user != null)
                  NavRow(
                    icon: Icons.newspaper_outlined,
                    color: AppTheme.crimsonPrimary,
                    assetPath: 'assets/images/icon_3d_feed.jpg',
                    title: 'Feed',
                    subtitle: 'All posts and saved updates',
                    onTap: () => _push(const FeedScreen()),
                  ),
                NavRow(
                  icon: Icons.emoji_events_outlined,
                  color: AppTheme.stupaGold,
                  assetPath: 'assets/images/icon_3d_results.jpg',
                  title: 'Results & leaderboard',
                  subtitle: 'Search finishers, splits and rankings',
                  onTap: () => _push(const ResultsScreen()),
                ),
                NavRow(
                  icon: Icons.photo_library_outlined,
                  color: const Color(0xFF7C3AED),
                  assetPath: 'assets/images/icon_3d_media.jpg',
                  title: 'Photos, videos & press',
                  onTap: () => _push(const MediaScreen()),
                ),
                NavRow(
                  icon: Icons.hotel_outlined,
                  color: const Color(0xFF0F766E),
                  assetPath: 'assets/images/icon_3d_stays.jpg',
                  title: 'Stays & tourism',
                  subtitle: 'Hotels, tours and transfers in Rajgir',
                  onTap: () => _push(const TourismMarketplaceScreen()),
                ),
                NavRow(
                  icon: Icons.lightbulb_outline_rounded,
                  color: const Color(0xFF1D4ED8),
                  title: 'How it works',
                  onTap: () => _push(const HowItWorksScreen()),
                ),
              ],
            ),
            if (user != null) ...[
              const GroupLabel('Account'),
              GroupCard(
                children: [
                  NavRow(
                    icon: Icons.notifications_none_rounded,
                    color: AppTheme.crimsonPrimary,
                    title: 'Notifications',
                    onTap: () => _push(
                      NotificationsScreen(
                        onOpenChatTab: () => widget.onSelectTab?.call(2),
                      ),
                    ),
                  ),
                  NavRow(
                    icon: Icons.manage_accounts_outlined,
                    color: const Color(0xFF1D4ED8),
                    title: switch (user.role) {
                      ApiRole.TEAM_CAPTAIN => 'Club profile',
                      ApiRole.CORPORATE_MANAGER => 'Company profile',
                      ApiRole.SCHOOL_COORDINATOR => 'School profile',
                      ApiRole.SPONSOR => 'Brand profile',
                      ApiRole.VENDOR => 'Business profile',
                      ApiRole.TOURISM_PARTNER => 'Partner profile',
                      _ => 'Profile & security',
                    },
                    subtitle: switch (user.role) {
                      ApiRole.VENDOR =>
                        'Business name, FSSAI, power, photo and password',
                      ApiRole.TOURISM_PARTNER =>
                        'Verification, map pin, amenities, photo and password',
                      _ => 'Photo, password and account',
                    },
                    onTap: () => _push(
                      BusinessProfileScreen.supports(user.role)
                          ? BusinessProfileScreen(role: user.role!)
                          : const ProfileHubScreen(),
                    ),
                  ),
                  NavRow(
                    icon: Icons.support_agent_rounded,
                    color: AppTheme.successGreen,
                    title: 'Help & support',
                    subtitle: 'FAQs and support tickets',
                    onTap: () =>
                        _push(SupportTicketsScreen(userRole: user.role)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GroupCard(
                children: [
                  NavRow(
                    icon: Icons.logout_rounded,
                    title: 'Sign out',
                    destructive: true,
                    onTap: _signOut,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            Center(
              child: Text(
                '${AppConstants.appTitle} · ${AppConstants.brandSlogan}\nAppearance follows your phone’s light or dark mode',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: AppTheme.coolGrey,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(ApiUser user) {
    final role = user.role == null
        ? 'No role yet'
        : RegistrationGuard.roleLabel(user.role!);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTheme.rLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.rLg),
          onTap: () => _push(const ProfileHubScreen()),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.rLg),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppTheme.heroGradient,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.surfaceElevated,
                    ),
                    child: PersonAvatar(
                      name: user.fullName,
                      url: user.avatarUrl,
                      radius: 28,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName.isEmpty ? user.email : user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      StatusPill(
                        role,
                        color: AppTheme.crimsonPrimary,
                        icon: Icons.verified_rounded,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppTheme.coolGrey),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _guestCard() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Run through history',
            style: TextStyle(
              fontFamily: AppTheme.displayFamily,
              fontSize: 22,
              fontWeight: FontWeight.w400,
              color: Colors.white,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Sign in to register, get your bib, follow training and join the community.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFFB3141B),
                  ),
                  onPressed: () => _push(const LoginScreen()),
                  child: const Text('Sign in'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                  ),
                  onPressed: () => _push(const SignupScreen()),
                  child: const Text('Create account'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _joinCard() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: HeroCard(
      onTap: () => _push(const RoleChooserScreen()),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Join the race',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Register as a runner, volunteer, creator, team or partner.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward_rounded,
              color: Color(0xFFB3141B),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _roleSection(ApiRole role) {
    ShortcutTile t(
      IconData i,
      String l,
      Color c,
      VoidCallback f, {
      String? asset,
    }) => ShortcutTile(
      icon: i,
      label: l,
      color: c,
      onTap: f,
      assetPath: asset,
    );
    final red = AppTheme.crimsonPrimary, gold = AppTheme.stupaGold;
    const blue = Color(0xFF1D4ED8),
        green = Color(0xFF15803D),
        violet = Color(0xFF7C3AED);
    final tiles = switch (role) {
      ApiRole.RUNNER => [
        t(
          Icons.qr_code_2_rounded,
          'Bib pass',
          red,
          () => _push(const RunnerModuleLauncher(module: RunnerModule.bib)),
        ),
        t(
          Icons.timer_outlined,
          'Results & splits',
          gold,
          () => _push(const RunnerModuleLauncher(module: RunnerModule.splits)),
          asset: 'assets/images/icon_3d_results.jpg',
        ),
        t(
          Icons.flag_outlined,
          'My races',
          blue,
          () => _push(const RunnerChooseRaceScreen()),
        ),
        t(
          Icons.people_outline_rounded,
          'Connect',
          violet,
          () => _push(const RunnerConnectScreen()),
          asset: 'assets/images/icon_3d_connect.jpg',
        ),
        t(
          Icons.directions_run_rounded,
          'Training plan',
          green,
          () =>
              _push(const RunnerModuleLauncher(module: RunnerModule.training)),
          asset: 'assets/images/icon_3d_training.jpg',
        ),
        t(
          Icons.medical_information_outlined,
          'Medical',
          red,
          () => _push(const RunnerModuleLauncher(module: RunnerModule.medical)),
        ),
        t(
          Icons.receipt_long_outlined,
          'Invoice & certificate',
          violet,
          () => _push(const RunnerModuleLauncher(module: RunnerModule.invoice)),
        ),
      ],
      ApiRole.VOLUNTEER => [
        t(
          Icons.dashboard_outlined,
          'Overview',
          red,
          () => _push(const VolunteerDashboardScreen()),
        ),
        t(
          Icons.schedule_rounded,
          'Shifts & check-in',
          red,
          () => _push(const VolunteerDashboardScreen(initialSection: 'duty')),
        ),
        t(
          Icons.calendar_month_outlined,
          'My attendance',
          blue,
          () => _push(const VolunteerAttendanceScreen()),
        ),
        t(
          Icons.forum_outlined,
          'Messages',
          green,
          () => _push(const VolunteerDeskScreen()),
        ),
        t(
          Icons.qr_code_2_rounded,
          'Crew badge',
          gold,
          () => _push(const VolunteerDashboardScreen(initialSection: 'badge')),
        ),
        t(
          Icons.checklist_rounded,
          'Checklist',
          green,
          () => _push(
            const VolunteerDashboardScreen(initialSection: 'checklist'),
          ),
        ),
        t(
          Icons.report_gmailerrorred_rounded,
          'Incident desk',
          red,
          () => _push(
            const VolunteerDashboardScreen(initialSection: 'incidents'),
          ),
        ),
        t(
          Icons.menu_book_outlined,
          'Field manual',
          blue,
          () => _push(const VolunteerDashboardScreen(initialSection: 'sops')),
        ),
        t(
          Icons.event_available_outlined,
          'My bookings',
          const Color(0xFF0F766E),
          () => _push(const TourismMarketplaceScreen(initialTab: 1)),
        ),
        t(
          Icons.payments_outlined,
          'Booking payments',
          gold,
          () => _push(const TourismMarketplaceScreen(initialTab: 1)),
        ),
        t(
          Icons.assignment_outlined,
          'My application',
          violet,
          () => _push(
            const VolunteerDashboardScreen(initialSection: 'application'),
          ),
        ),
      ],
      ApiRole.INFLUENCER => [
        t(
          Icons.badge_outlined,
          'Media pass',
          red,
          () => _push(const InfluencerDashboardScreen(initialTab: 1)),
        ),
        t(
          Icons.inventory_2_outlined,
          'Deliverables',
          gold,
          () => _push(const InfluencerDashboardScreen(initialTab: 2)),
        ),
        t(
          Icons.auto_awesome_outlined,
          'Brand kit',
          violet,
          () => _push(const InfluencerDashboardScreen(initialTab: 3)),
        ),
        t(
          Icons.link_rounded,
          'Referrals',
          blue,
          () => _push(const InfluencerReferralsPayoutsScreen(initialTab: 0)),
        ),
        t(
          Icons.account_balance_wallet_outlined,
          'Payouts',
          green,
          () => _push(const InfluencerReferralsPayoutsScreen(initialTab: 1)),
        ),
      ],
      _ => [
        t(
          Icons.dashboard_outlined,
          'Portal',
          red,
          () => widget.onSelectTab?.call(9),
        ),
        t(
          Icons.forum_outlined,
          'Communities',
          blue,
          () => widget.onSelectTab?.call(3),
        ),
        t(
          Icons.support_agent_rounded,
          'Support',
          green,
          () => _push(SupportTicketsScreen(userRole: role)),
        ),
      ],
    };
    return [
      GroupLabel('My ${RegistrationGuard.roleLabel(role).toLowerCase()} tools'),
      ShortcutGrid(tiles: tiles),
    ];
  }
}
