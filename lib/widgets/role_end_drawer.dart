import 'package:flutter/material.dart';

import '../config/app_constants.dart';
import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/utils/registration_guard.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/chat/person_avatar.dart';
import '../screens/communities/communities_screen.dart';
import '../screens/feed/feed_screen.dart';
import '../screens/group_partner/business_profile_screen.dart';
import '../screens/group_partner/group_partner_dashboard_screen.dart';
import '../screens/group_partner/portal_parts.dart' show rowsOf;
import '../screens/influencer/influencer_dashboard_screen.dart';
import '../screens/influencer/influencer_referrals_payouts_screen.dart';
import '../screens/main_shell.dart';
import '../screens/profile/notifications_screen.dart';
import '../screens/profile/profile_hub_screen.dart';
import '../screens/runner/race_day_check_in_screen.dart';
import '../screens/runner/runner_choose_race_screen.dart';
import '../screens/runner/runner_connect_screen.dart';
import '../screens/runner/runner_module_launcher.dart';
import '../screens/support/support_tickets_screen.dart';
import '../screens/tourism/tourism_marketplace_screen.dart';
import '../screens/volunteer/volunteer_attendance_screen.dart';
import '../screens/volunteer/volunteer_dashboard_screen.dart';
import '../screens/volunteer/volunteer_desk_screen.dart';
import 'modern_kit.dart';

/// Top-right button that opens the enclosing [Scaffold]'s `endDrawer`.
class RoleDrawerButton extends StatelessWidget {
  const RoleDrawerButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (ctx) => IconButton(
        tooltip: 'Menu',
        icon: const Icon(Icons.menu_rounded),
        onPressed: () => Scaffold.of(ctx).openEndDrawer(),
      ),
    );
  }
}

class _DrawerEntry {
  final String key;
  final IconData icon;
  final String label;
  final int badge;
  final VoidCallback onTap;

  const _DrawerEntry({
    required this.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });
}

/// Website-style dark navigation drawer rendered on the right edge for all 9 app roles.
/// Pass [onSelectSection] when hosted inside a tabbed dashboard to switch tabs in place.
class RoleEndDrawer extends StatelessWidget {
  final ApiRole? role;
  final String? activeSection;
  final int unreadMessages;
  final ValueChanged<String>? onSelectSection;

  const RoleEndDrawer({
    super.key,
    this.role,
    this.activeSection,
    this.unreadMessages = 0,
    this.onSelectSection,
  });

  static const _bg = Color(0xFF111318);
  static const _surface = Color(0xFF1C2029);
  static const _border = Color(0xFF282D38);
  static const _muted = Color(0xFF94A3B8);

  void _closeThen(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  void _push(BuildContext context, Widget page) {
    _closeThen(
      context,
      () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
    );
  }

  void _switchOrPush(BuildContext context, String section, Widget fallback) {
    if (onSelectSection != null) {
      _closeThen(context, () => onSelectSection!(section));
    } else {
      _push(context, fallback);
    }
  }

  void _goHome(BuildContext context) {
    _closeThen(
      context,
      () => Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainShellScreen()),
        (_) => false,
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final nav = Navigator.of(context);
    nav.pop();
    final ok = await showDialog<bool>(
      context: nav.context,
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
    if (ok != true) return;
    await ApiClient().logout();
    if (!nav.mounted) return;
    nav.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  (String, List<_DrawerEntry>) _roleItems(
    BuildContext context,
    ApiRole? effectiveRole,
  ) {
    switch (effectiveRole) {
      case ApiRole.RUNNER:
        return (
          'RACE',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _closeThen(context, () {}),
            ),
            _DrawerEntry(
              key: 'race',
              icon: Icons.flag_outlined,
              label: 'Choose race',
              onTap: () => _push(context, const RunnerChooseRaceScreen()),
            ),
            _DrawerEntry(
              key: 'connect',
              icon: Icons.people_outline_rounded,
              label: 'Connect & status',
              onTap: () => _push(context, const RunnerConnectScreen()),
            ),
            _DrawerEntry(
              key: 'bib',
              icon: Icons.qr_code_2_rounded,
              label: 'Bib pass',
              onTap: () => _push(
                context,
                const RunnerModuleLauncher(module: RunnerModule.bib),
              ),
            ),
            _DrawerEntry(
              key: 'splits',
              icon: Icons.timer_outlined,
              label: 'Results & splits',
              onTap: () => _push(
                context,
                const RunnerModuleLauncher(module: RunnerModule.splits),
              ),
            ),
            _DrawerEntry(
              key: 'medical',
              icon: Icons.medical_information_outlined,
              label: 'Medical info',
              onTap: () => _push(
                context,
                const RunnerModuleLauncher(module: RunnerModule.medical),
              ),
            ),
            _DrawerEntry(
              key: 'training',
              icon: Icons.directions_run_rounded,
              label: 'Training plan',
              onTap: () => _push(
                context,
                const RunnerModuleLauncher(module: RunnerModule.training),
              ),
            ),
            _DrawerEntry(
              key: 'invoice',
              icon: Icons.receipt_long_outlined,
              label: 'Invoice & certificate',
              onTap: () => _push(
                context,
                const RunnerModuleLauncher(module: RunnerModule.invoice),
              ),
            ),
            _DrawerEntry(
              key: 'check_in',
              icon: Icons.how_to_reg_outlined,
              label: 'Race-day check-in',
              onTap: () => _push(context, const RaceDayCheckInScreen()),
            ),
            _DrawerEntry(
              key: 'communities',
              icon: Icons.forum_outlined,
              label: 'Communities',
              onTap: () => _push(context, const CommunitiesScreen()),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'payments',
              icon: Icons.credit_card_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.VOLUNTEER:
        return (
          'DUTY',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const VolunteerDashboardScreen(),
              ),
            ),
            _DrawerEntry(
              key: 'duty',
              icon: Icons.timer_outlined,
              label: 'Shifts and check-in',
              onTap: () => _switchOrPush(
                context,
                'duty',
                const VolunteerDashboardScreen(initialSection: 'duty'),
              ),
            ),
            _DrawerEntry(
              key: 'attendance',
              icon: Icons.calendar_month_outlined,
              label: 'My attendance',
              onTap: () => _push(context, const VolunteerAttendanceScreen()),
            ),
            _DrawerEntry(
              key: 'messages',
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Messages',
              badge: unreadMessages,
              onTap: () => _push(context, const VolunteerDeskScreen()),
            ),
            _DrawerEntry(
              key: 'badge',
              icon: Icons.badge_outlined,
              label: 'Accreditation badge',
              onTap: () => _switchOrPush(
                context,
                'badge',
                const VolunteerDashboardScreen(initialSection: 'badge'),
              ),
            ),
            _DrawerEntry(
              key: 'checklist',
              icon: Icons.checklist_rounded,
              label: 'Station checklist',
              onTap: () => _switchOrPush(
                context,
                'checklist',
                const VolunteerDashboardScreen(initialSection: 'checklist'),
              ),
            ),
            _DrawerEntry(
              key: 'incidents',
              icon: Icons.warning_amber_rounded,
              label: 'Incident desk',
              onTap: () => _switchOrPush(
                context,
                'incidents',
                const VolunteerDashboardScreen(initialSection: 'incidents'),
              ),
            ),
            _DrawerEntry(
              key: 'sops',
              icon: Icons.description_outlined,
              label: 'Field manual',
              onTap: () => _switchOrPush(
                context,
                'sops',
                const VolunteerDashboardScreen(initialSection: 'sops'),
              ),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'payments',
              icon: Icons.credit_card_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.INFLUENCER:
        return (
          'CREATOR',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const InfluencerDashboardScreen(initialTab: 0),
              ),
            ),
            _DrawerEntry(
              key: 'pass',
              icon: Icons.badge_outlined,
              label: 'Media pass',
              onTap: () => _switchOrPush(
                context,
                'pass',
                const InfluencerDashboardScreen(initialTab: 1),
              ),
            ),
            _DrawerEntry(
              key: 'deliverables',
              icon: Icons.inventory_2_outlined,
              label: 'Deliverables',
              onTap: () => _switchOrPush(
                context,
                'deliverables',
                const InfluencerDashboardScreen(initialTab: 2),
              ),
            ),
            _DrawerEntry(
              key: 'brand',
              icon: Icons.auto_awesome_outlined,
              label: 'Brand kit',
              onTap: () => _switchOrPush(
                context,
                'brand',
                const InfluencerDashboardScreen(initialTab: 3),
              ),
            ),
            _DrawerEntry(
              key: 'pr',
              icon: Icons.support_agent_rounded,
              label: 'PR & Media desk',
              onTap: () => _push(context, const InfluencerPrDeskScreen()),
            ),
            _DrawerEntry(
              key: 'referrals',
              icon: Icons.link_rounded,
              label: 'Referral links',
              onTap: () => _push(
                context,
                const InfluencerReferralsPayoutsScreen(initialTab: 0),
              ),
            ),
            _DrawerEntry(
              key: 'payouts',
              icon: Icons.account_balance_wallet_outlined,
              label: 'Payouts',
              onTap: () => _push(
                context,
                const InfluencerReferralsPayoutsScreen(initialTab: 1),
              ),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'booking_payments',
              icon: Icons.receipt_long_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.TEAM_CAPTAIN:
        return (
          'CLUB',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const GroupPartnerDashboardScreen(initialSection: 'overview'),
              ),
            ),
            _DrawerEntry(
              key: 'roster',
              icon: Icons.groups_outlined,
              label: 'Roster',
              onTap: () => _switchOrPush(
                context,
                'roster',
                const GroupPartnerDashboardScreen(initialSection: 'roster'),
              ),
            ),
            _DrawerEntry(
              key: 'communities',
              icon: Icons.forum_outlined,
              label: 'Communities',
              onTap: () => _push(context, const CommunitiesScreen()),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'booking_payments',
              icon: Icons.receipt_long_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.CORPORATE_MANAGER:
        return (
          'COMPANY',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const GroupPartnerDashboardScreen(initialSection: 'overview'),
              ),
            ),
            _DrawerEntry(
              key: 'roster',
              icon: Icons.groups_outlined,
              label: 'Roster',
              onTap: () => _switchOrPush(
                context,
                'roster',
                const GroupPartnerDashboardScreen(initialSection: 'roster'),
              ),
            ),
            _DrawerEntry(
              key: 'billing',
              icon: Icons.receipt_long_outlined,
              label: 'GST & billing',
              onTap: () => _switchOrPush(
                context,
                'billing',
                const GroupPartnerDashboardScreen(initialSection: 'billing'),
              ),
            ),
            _DrawerEntry(
              key: 'communities',
              icon: Icons.forum_outlined,
              label: 'Communities',
              onTap: () => _push(context, const CommunitiesScreen()),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'booking_payments',
              icon: Icons.receipt_long_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.SCHOOL_COORDINATOR:
        return (
          'SCHOOL',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const GroupPartnerDashboardScreen(initialSection: 'overview'),
              ),
            ),
            _DrawerEntry(
              key: 'roster',
              icon: Icons.groups_outlined,
              label: 'Roster',
              onTap: () => _switchOrPush(
                context,
                'roster',
                const GroupPartnerDashboardScreen(initialSection: 'roster'),
              ),
            ),
            _DrawerEntry(
              key: 'compliance',
              icon: Icons.verified_user_outlined,
              label: 'Consent',
              onTap: () => _switchOrPush(
                context,
                'compliance',
                const GroupPartnerDashboardScreen(initialSection: 'compliance'),
              ),
            ),
            _DrawerEntry(
              key: 'communities',
              icon: Icons.forum_outlined,
              label: 'Communities',
              onTap: () => _push(context, const CommunitiesScreen()),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'booking_payments',
              icon: Icons.receipt_long_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.SPONSOR:
        return (
          'SPONSOR',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const GroupPartnerDashboardScreen(initialSection: 'overview'),
              ),
            ),
            _DrawerEntry(
              key: 'deal',
              icon: Icons.handshake_outlined,
              label: 'Deal',
              onTap: () => _switchOrPush(
                context,
                'deal',
                const GroupPartnerDashboardScreen(initialSection: 'deal'),
              ),
            ),
            _DrawerEntry(
              key: 'payments',
              icon: Icons.credit_card_outlined,
              label: 'Payments',
              onTap: () => _switchOrPush(
                context,
                'payments',
                const GroupPartnerDashboardScreen(initialSection: 'payments'),
              ),
            ),
            _DrawerEntry(
              key: 'deliverables',
              icon: Icons.card_giftcard_outlined,
              label: 'Offers & giveaways',
              onTap: () => _switchOrPush(
                context,
                'deliverables',
                const GroupPartnerDashboardScreen(
                  initialSection: 'deliverables',
                ),
              ),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'booking_payments',
              icon: Icons.receipt_long_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.VENDOR:
        return (
          'VENDOR',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const GroupPartnerDashboardScreen(initialSection: 'overview'),
              ),
            ),
            _DrawerEntry(
              key: 'products',
              icon: Icons.inventory_2_outlined,
              label: 'Products',
              onTap: () => _switchOrPush(
                context,
                'products',
                const GroupPartnerDashboardScreen(initialSection: 'products'),
              ),
            ),
            _DrawerEntry(
              key: 'stall',
              icon: Icons.storefront_outlined,
              label: 'Stall',
              onTap: () => _switchOrPush(
                context,
                'stall',
                const GroupPartnerDashboardScreen(initialSection: 'stall'),
              ),
            ),
            _DrawerEntry(
              key: 'payments',
              icon: Icons.credit_card_outlined,
              label: 'Payments',
              onTap: () => _switchOrPush(
                context,
                'payments',
                const GroupPartnerDashboardScreen(initialSection: 'payments'),
              ),
            ),
            _DrawerEntry(
              key: 'compliance',
              icon: Icons.verified_outlined,
              label: 'Food safety',
              onTap: () => _switchOrPush(
                context,
                'compliance',
                const GroupPartnerDashboardScreen(initialSection: 'compliance'),
              ),
            ),
            _DrawerEntry(
              key: 'messages',
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Expo desk',
              onTap: () => _push(
                context,
                VolunteerDeskScreen(
                  title: 'Expo desk',
                  mineRole: 'VENDOR',
                  emptyMessage:
                      'Write to the expo desk about your products, stall, payment or move-in.',
                  load: () async =>
                      rowsOf((await ApiClient().getVendorMessages())['messages']),
                  send: ApiClient().sendVendorMessage,
                ),
              ),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'My bookings',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
            _DrawerEntry(
              key: 'booking_payments',
              icon: Icons.receipt_long_outlined,
              label: 'Booking payments',
              onTap: () =>
                  _push(context, const TourismMarketplaceScreen(initialTab: 1)),
            ),
          ],
        );

      case ApiRole.TOURISM_PARTNER:
        return (
          'PARTNER',
          [
            _DrawerEntry(
              key: 'overview',
              icon: Icons.grid_view_rounded,
              label: 'Overview',
              onTap: () => _switchOrPush(
                context,
                'overview',
                const GroupPartnerDashboardScreen(initialSection: 'overview'),
              ),
            ),
            _DrawerEntry(
              key: 'packages',
              icon: Icons.hotel_outlined,
              label: 'Packages',
              onTap: () => _switchOrPush(
                context,
                'packages',
                const GroupPartnerDashboardScreen(initialSection: 'packages'),
              ),
            ),
            _DrawerEntry(
              key: 'bookings',
              icon: Icons.event_available_outlined,
              label: 'Bookings',
              onTap: () => _switchOrPush(
                context,
                'bookings',
                const GroupPartnerDashboardScreen(initialSection: 'bookings'),
              ),
            ),
            _DrawerEntry(
              key: 'payments',
              icon: Icons.credit_card_outlined,
              label: 'Payments',
              onTap: () => _switchOrPush(
                context,
                'payments',
                const GroupPartnerDashboardScreen(initialSection: 'payments'),
              ),
            ),
            _DrawerEntry(
              key: 'reviews',
              icon: Icons.star_outline_rounded,
              label: 'Reviews',
              onTap: () => _switchOrPush(
                context,
                'reviews',
                const GroupPartnerDashboardScreen(initialSection: 'reviews'),
              ),
            ),
          ],
        );

      default:
        return ('EXPLORE', const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthProvider().currentUser;
    final effectiveRole = role ?? user?.role;
    final (groupTitle, items) = _roleItems(context, effectiveRole);
    final roleLabel = effectiveRole == null
        ? 'Member'
        : RegistrationGuard.roleLabel(effectiveRole);

    return Drawer(
      backgroundColor: _bg,
      surfaceTintColor: Colors.transparent,
      width: 296,
      child: SafeArea(
        child: Column(
          children: [
            // Brand header
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _border)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonPrimary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.directions_run_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      AppConstants.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close menu',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: _muted),
                  ),
                ],
              ),
            ),

            // User identity strip
            if (user != null)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  children: [
                    PersonAvatar(
                      name: user.fullName,
                      url: user.avatarUrl,
                      radius: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName.isEmpty ? user.email : user.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            roleLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Scrollable nav items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                children: [
                  if (items.isNotEmpty) ...[
                    _sectionHeader(groupTitle),
                    for (final item in items) _tile(item),
                    const SizedBox(height: 14),
                  ],
                  _sectionHeader('FEED'),
                  _tile(
                    _DrawerEntry(
                      key: 'feed',
                      icon: Icons.newspaper_outlined,
                      label: 'All posts',
                      onTap: () => _push(context, const FeedScreen()),
                    ),
                  ),
                  _tile(
                    _DrawerEntry(
                      key: 'feed_saved',
                      icon: Icons.bookmark_border_rounded,
                      label: 'Saved posts',
                      onTap: () => _push(
                        context,
                        const FeedScreen(initialFilter: 'saved'),
                      ),
                    ),
                  ),
                  if (effectiveRole == ApiRole.INFLUENCER)
                    _tile(
                      _DrawerEntry(
                        key: 'feed_mine',
                        icon: Icons.article_outlined,
                        label: 'My posts',
                        onTap: () => _push(
                          context,
                          const FeedScreen(initialFilter: 'mine'),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  _sectionHeader('ACCOUNT'),
                  _tile(
                    _DrawerEntry(
                      key: 'notifications',
                      icon: Icons.notifications_none_rounded,
                      label: 'Notifications',
                      onTap: () => _push(context, const NotificationsScreen()),
                    ),
                  ),
                  if (effectiveRole == ApiRole.TOURISM_PARTNER) ...[
                    _tile(
                      _DrawerEntry(
                        key: 'my_bookings',
                        icon: Icons.event_available_outlined,
                        label: 'My bookings',
                        onTap: () => _push(
                          context,
                          const TourismMarketplaceScreen(initialTab: 1),
                        ),
                      ),
                    ),
                    _tile(
                      _DrawerEntry(
                        key: 'my_booking_payments',
                        icon: Icons.receipt_long_outlined,
                        label: 'Booking payments',
                        onTap: () => _push(
                          context,
                          const TourismMarketplaceScreen(initialTab: 1),
                        ),
                      ),
                    ),
                  ],
                  if (effectiveRole == ApiRole.VOLUNTEER)
                    _tile(
                      _DrawerEntry(
                        key: 'application',
                        icon: Icons.assignment_outlined,
                        label: 'My application',
                        onTap: () => _switchOrPush(
                          context,
                          'application',
                          const VolunteerDashboardScreen(
                            initialSection: 'application',
                          ),
                        ),
                      ),
                    ),
                  _tile(
                    _DrawerEntry(
                      key: 'profile',
                      icon: Icons.person_outline_rounded,
                      label: switch (effectiveRole) {
                        ApiRole.TEAM_CAPTAIN => 'Club profile',
                        ApiRole.CORPORATE_MANAGER => 'Company profile',
                        ApiRole.SCHOOL_COORDINATOR => 'School profile',
                        ApiRole.SPONSOR => 'Brand profile',
                        ApiRole.VENDOR => 'Business profile',
                        ApiRole.TOURISM_PARTNER => 'Partner profile',
                        _ => 'Profile and account',
                      },
                      onTap: () => _push(
                        context,
                        BusinessProfileScreen.supports(effectiveRole)
                            ? BusinessProfileScreen(role: effectiveRole!)
                            : const ProfileHubScreen(),
                      ),
                    ),
                  ),
                  _tile(
                    _DrawerEntry(
                      key: 'support',
                      icon: Icons.help_outline_rounded,
                      label: switch (effectiveRole) {
                        ApiRole.INFLUENCER => 'PR and media desk',
                        ApiRole.TEAM_CAPTAIN => 'Organizer desk',
                        ApiRole.CORPORATE_MANAGER => 'Corporate desk',
                        ApiRole.SCHOOL_COORDINATOR => 'School desk',
                        ApiRole.SPONSOR => 'Sponsorship desk',
                        ApiRole.VENDOR => 'Expo support',
                        ApiRole.TOURISM_PARTNER => 'Hospitality desk',
                        _ => 'Support',
                      },
                      onTap: () => _push(
                        context,
                        SupportTicketsScreen(userRole: effectiveRole),
                      ),
                    ),
                  ),
                  _tile(
                    _DrawerEntry(
                      key: 'home',
                      icon: Icons.home_outlined,
                      label: 'Marathon home',
                      onTap: () => _goHome(context),
                    ),
                  ),
                ],
              ),
            ),

            // Pinned Sign out button
            if (user != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: _border)),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _signOut(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: _border),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const IconTile(
                      Icons.logout_rounded,
                      color: Color(0xFFDC2626),
                      size: 24,
                    ),
                    label: const Text('Sign out'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
    child: Text(
      title,
      style: const TextStyle(
        color: Color(0xFF64748B),
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    ),
  );

  Widget _tile(_DrawerEntry item) {
    final active =
        activeSection != null &&
        item.key == activeSection &&
        item.key != 'home';
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: active ? _surface : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: item.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: active
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border(
                      left: BorderSide(
                        color: AppTheme.crimsonPrimary,
                        width: 3,
                      ),
                    ),
                  )
                : null,
            child: Row(
              children: [
                IconTile(
                  item.icon,
                  color: _drawerColor(item.key, active),
                  assetPath: _drawerAsset(item.key),
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? Colors.white : const Color(0xFFCBD5E1),
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (item.badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonPrimary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${item.badge}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String? _drawerAsset(String key) {
    final k = key.toLowerCase();
    if (k.contains('feed')) return 'assets/images/icon_3d_feed.jpg';
    if (k.contains('connect')) return 'assets/images/icon_3d_connect.jpg';
    if (k.contains('training')) return 'assets/images/icon_3d_training.jpg';
    if (k.contains('result') || k.contains('split')) {
      return 'assets/images/icon_3d_results.jpg';
    }
    if (k.contains('media') || k.contains('photo')) {
      return 'assets/images/icon_3d_media.jpg';
    }
    if (k.contains('video')) return 'assets/images/icon_3d_videos.jpg';
    if (k.contains('stay') || k.contains('booking') || k.contains('tourism')) {
      return 'assets/images/icon_3d_stays.jpg';
    }
    return null;
  }

  static Color _drawerColor(String key, bool active) {
    if (active) return AppTheme.crimsonPrimary;
    final k = key.toLowerCase();
    if (k.contains('notif')) return const Color(0xFFDC2626);
    if (k.contains('support') || k.contains('desk') || k.contains('help')) {
      return const Color(0xFF15803D);
    }
    if (k.contains('profile') || k.contains('account') || k.contains('sec')) {
      return const Color(0xFF1D4ED8);
    }
    if (k.contains('message') || k.contains('chat') || k.contains('comm')) {
      return const Color(0xFF2563EB);
    }
    if (k.contains('pay') || k.contains('invoice') || k.contains('payout')) {
      return const Color(0xFFD99B16);
    }
    if (k.contains('badge') || k.contains('bib') || k.contains('pass')) {
      return const Color(0xFF7C3AED);
    }
    if (k.contains('check') || k.contains('attend') || k.contains('shift')) {
      return const Color(0xFF0F766E);
    }
    if (k.contains('home') || k.contains('overview')) {
      return const Color(0xFFDC2626);
    }
    return const Color(0xFF475569);
  }
}
