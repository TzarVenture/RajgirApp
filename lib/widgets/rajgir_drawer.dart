import 'package:flutter/material.dart';

import '../config/app_constants.dart';
import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/utils/registration_guard.dart';
import '../models/user_model.dart';
import '../screens/admin/admin_dashboard_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/role_chooser_screen.dart';
import '../screens/auth/signup_screen.dart';
import '../screens/communities/communities_screen.dart';
import '../screens/media/media_screen.dart';
import '../screens/group_partner/group_partner_dashboard_screen.dart';
import '../screens/influencer/influencer_dashboard_screen.dart';
import '../screens/profile/profile_hub_screen.dart';
import '../screens/runner/runner_choose_race_screen.dart';
import '../screens/runner/runner_dashboard_screen.dart';
import '../screens/runner/runner_module_launcher.dart';
import '../screens/support/support_tickets_screen.dart';
import '../screens/tourism/tourism_marketplace_screen.dart';
import '../screens/volunteer/report_incident_screen.dart';
import '../screens/volunteer/volunteer_dashboard_screen.dart';
import 'metric_badge.dart';

class RajgirDrawer extends StatelessWidget {
  final ApiUser? currentUser;
  final ValueChanged<int>? onSelectTab;
  final VoidCallback? onUserChanged;

  const RajgirDrawer({
    super.key,
    this.currentUser,
    this.onSelectTab,
    this.onUserChanged,
  });

  void _navigateRequiresAuth(BuildContext context, VoidCallback onAuthorized) {
    Navigator.of(context).pop(); // Close drawer
    if (currentUser != null) {
      onAuthorized();
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            onLoginSuccess: () {
              Navigator.of(context).pop();
              onUserChanged?.call();
              onAuthorized();
            },
          ),
        ),
      );
    }
  }

  void _selectTab(BuildContext context, int tabIndex) {
    Navigator.of(context).pop(); // Close drawer
    onSelectTab?.call(tabIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            // Brand Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 16, 18),
              decoration: const BoxDecoration(
                color: AppTheme.warmHeritage,
                border: Border(
                  bottom: BorderSide(color: AppTheme.stupaGoldBorder),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/mainLogo.png',
                        height: 40,
                        cacheWidth: 200,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.directions_run_rounded,
                          color: AppTheme.crimsonPrimary,
                          size: 36,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.4,
                                color: AppTheme.stupaGoldDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppTheme.slateMuted,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // User Card or Login CTA
                  if (currentUser != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.stupaGoldBorder),
                      ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 18,
                            backgroundColor: AppTheme.crimsonSoft,
                            child: Icon(
                              Icons.person_rounded,
                              color: AppTheme.crimsonPrimary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  currentUser!.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                MetricBadge(
                                  label: currentUser!.role?.name ?? 'MEMBER',
                                  variant: BadgeVariant.gold,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (_) => const LoginScreen(),
                                    ),
                                  )
                                  .then((_) => onUserChanged?.call());
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.crimsonPrimary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Sign In',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (_) => const SignupScreen(),
                                    ),
                                  )
                                  .then((_) => onUserChanged?.call());
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              'Sign Up',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // Navigation Items (role-aware portal menu when registered, public menu otherwise)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                children: [
                  if (currentUser?.role != null) ...[
                    ..._buildRoleMenu(context, currentUser!.role!),
                  ] else ...[
                    _sectionHeader('EXPLORE'),
                    _drawerItem(
                      icon: Icons.home_rounded,
                      label: 'Home',
                      onTap: () => _selectTab(context, 0),
                    ),
                    _drawerItem(
                      icon: Icons.directions_run_rounded,
                      label: 'Training',
                      onTap: () => _selectTab(context, 1),
                    ),
                    _drawerItem(
                      icon: Icons.chat_bubble_rounded,
                      label: 'Chat',
                      onTap: () => _selectTab(context, 2),
                    ),
                    _drawerItem(
                      icon: Icons.groups_rounded,
                      label: 'Community',
                      onTap: () => _selectTab(context, 3),
                    ),
                    _drawerItem(
                      icon: Icons.emoji_events_rounded,
                      label: 'Results',
                      onTap: () => _selectTab(context, 4),
                    ),
                    _drawerItem(
                      icon: Icons.photo_library_rounded,
                      label: 'Photos, Videos & Press',
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MediaScreen(),
                          ),
                        );
                      },
                    ),
                    _drawerItem(
                      icon: Icons.hotel_rounded,
                      iconColor: AppTheme.stupaGoldDark,
                      label: 'Stays & Tourism',
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const TourismMarketplaceScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 24),
                    _sectionHeader('PARTICIPATE'),
                    if (currentUser?.role == null)
                      _drawerItem(
                        icon: Icons.how_to_reg_rounded,
                        iconColor: AppTheme.crimsonPrimary,
                        label: 'Register Here — Choose Your Role',
                        onTap: () {
                          Navigator.of(context).pop();
                          Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (_) => const RoleChooserScreen(),
                                ),
                              )
                              .then((_) => onUserChanged?.call());
                        },
                      ),
                    _drawerItem(
                      icon: Icons.directions_run_rounded,
                      iconColor: AppTheme.crimsonPrimary,
                      label: 'Runner Registration & Bib',
                      onTap: () {
                        Navigator.of(context).pop();
                        RegistrationGuard.openRunnerRegistration(
                          context,
                          knownUser: currentUser,
                        ).then((_) {
                          onUserChanged?.call();
                        });
                      },
                    ),
                    _drawerItem(
                      icon: Icons.volunteer_activism_rounded,
                      iconColor: AppTheme.stupaGoldDark,
                      label: 'Volunteer Crew',
                      onTap: () {
                        Navigator.of(context).pop();
                        RegistrationGuard.openVolunteerRegistration(
                          context,
                          knownUser: currentUser,
                        ).then((_) {
                          onUserChanged?.call();
                        });
                      },
                    ),
                    _drawerItem(
                      icon: Icons.campaign_rounded,
                      iconColor: const Color(0xFF7C3AED),
                      label: 'Creator & Media Pass',
                      onTap: () {
                        Navigator.of(context).pop();
                        RegistrationGuard.openInfluencerRegistration(
                          context,
                          knownUser: currentUser,
                        ).then((_) {
                          onUserChanged?.call();
                        });
                      },
                    ),
                    _drawerItem(
                      icon: Icons.groups_rounded,
                      iconColor: const Color(0xFF0284C7),
                      label: 'Teams, Corporate & Partners',
                      onTap: () {
                        Navigator.of(context).pop();
                        RegistrationGuard.openGroupPartnerRegistration(
                          context,
                          knownUser: currentUser,
                        ).then((_) {
                          onUserChanged?.call();
                        });
                      },
                    ),
                  ],

                  const Divider(height: 24),
                  _sectionHeader('COMMUNITY & SUPPORT'),
                  _drawerItem(
                    icon: Icons.groups_rounded,
                    iconColor: AppTheme.crimsonPrimary,
                    label: 'Club Communities & Chat',
                    onTap: () => _navigateRequiresAuth(context, () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CommunitiesScreen(),
                        ),
                      );
                    }),
                  ),
                  _drawerItem(
                    icon: Icons.support_agent_rounded,
                    iconColor: AppTheme.successGreen,
                    label: 'Support & Helpdesk',
                    onTap: () => _navigateRequiresAuth(context, () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              SupportTicketsScreen(userRole: currentUser?.role),
                        ),
                      );
                    }),
                  ),
                  _drawerItem(
                    icon: Icons.person_rounded,
                    label: 'Profile & Account',
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context)
                          .push(
                            MaterialPageRoute(
                              builder: (_) => const ProfileHubScreen(),
                            ),
                          )
                          .then((_) => onUserChanged?.call());
                    },
                  ),
                  if (currentUser?.role != null)
                    _drawerItem(
                      icon: Icons.home_outlined,
                      label: 'Marathon Home',
                      onTap: () => _selectTab(context, 0),
                    ),
                  if (currentUser != null)
                    _drawerItem(
                      icon: Icons.logout_rounded,
                      iconColor: AppTheme.errorRed,
                      label: 'Sign Out',
                      onTap: () async {
                        final nav = Navigator.of(context);
                        nav.pop();
                        await ApiClient().logout();
                        onUserChanged?.call();
                        nav.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRoleMenu(BuildContext context, ApiRole role) {
    void pushPage(Widget page) {
      Navigator.of(context).pop();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    }

    switch (role) {
      case ApiRole.SUPER_ADMIN:
        return [
          _sectionHeader('ADMIN CONSOLE'),
          _drawerItem(
            icon: Icons.admin_panel_settings_rounded,
            iconColor: AppTheme.crimsonPrimary,
            label: 'Admin Overview',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 0)),
          ),
          _drawerItem(
            icon: Icons.people_alt_rounded,
            label: 'Users & Accounts',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 1)),
          ),
          _drawerItem(
            icon: Icons.flag_rounded,
            label: 'Race Categories',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 2)),
          ),
          _drawerItem(
            icon: Icons.gavel_rounded,
            label: 'Appeals & Applications',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 3)),
          ),
          _drawerItem(
            icon: Icons.shield_outlined,
            label: 'Communities & Chat Reports',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 4)),
          ),
          _drawerItem(
            icon: Icons.support_agent_rounded,
            label: 'Support & Payments',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 5)),
          ),
          _drawerItem(
            icon: Icons.campaign_rounded,
            label: 'Broadcasts & Audit Logs',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 6)),
          ),
          _drawerItem(
            icon: Icons.storefront_rounded,
            label: 'Sponsors, Stalls & Tourism',
            onTap: () => pushPage(const AdminDashboardScreen(initialTab: 7)),
          ),
        ];
      case ApiRole.VOLUNTEER:
        return [
          _sectionHeader('DUTY'),
          _drawerItem(
            icon: Icons.grid_view_rounded,
            iconColor: AppTheme.crimsonPrimary,
            label: 'Overview',
            onTap: () => pushPage(const VolunteerDashboardScreen()),
          ),
          _drawerItem(
            icon: Icons.schedule_rounded,
            label: 'Shift control',
            onTap: () => pushPage(
              const VolunteerDashboardScreen(initialSection: 'duty'),
            ),
          ),
          _drawerItem(
            icon: Icons.badge_outlined,
            label: 'Accreditation badge',
            onTap: () => pushPage(
              const VolunteerDashboardScreen(initialSection: 'badge'),
            ),
          ),
          _drawerItem(
            icon: Icons.fact_check_outlined,
            label: 'Station checklist',
            onTap: () => pushPage(
              const VolunteerDashboardScreen(initialSection: 'checklist'),
            ),
          ),
          _drawerItem(
            icon: Icons.warning_amber_rounded,
            iconColor: AppTheme.crimsonPrimary,
            label: 'Incident desk',
            onTap: () => pushPage(const ReportIncidentScreen()),
          ),
          _drawerItem(
            icon: Icons.menu_book_outlined,
            label: 'Field manual',
            onTap: () => pushPage(
              const VolunteerDashboardScreen(initialSection: 'sops'),
            ),
          ),
          const Divider(height: 20),
          _sectionHeader('ACCOUNT'),
          _drawerItem(
            icon: Icons.assignment_outlined,
            label: 'My application',
            onTap: () => pushPage(
              const VolunteerDashboardScreen(initialSection: 'application'),
            ),
          ),
          _drawerItem(
            icon: Icons.person_outline_rounded,
            label: 'Profile and account',
            onTap: () => pushPage(const ProfileHubScreen()),
          ),
          _drawerItem(
            icon: Icons.help_outline_rounded,
            label: 'Support',
            onTap: () => pushPage(
              const SupportTicketsScreen(
                userRole: ApiRole.VOLUNTEER,
                customTitle: 'Volunteer Support Desk',
              ),
            ),
          ),
          _drawerItem(
            icon: Icons.home_outlined,
            label: 'Marathon home',
            onTap: () => _selectTab(context, 0),
          ),
        ];
      case ApiRole.RUNNER:
        return [
          _sectionHeader('RACE'),
          _drawerItem(
            icon: Icons.grid_view_rounded,
            iconColor: AppTheme.crimsonPrimary,
            label: 'Overview',
            onTap: () => pushPage(const RunnerDashboardScreen()),
          ),
          _drawerItem(
            icon: Icons.badge_outlined,
            label: 'Bib pass',
            onTap: () =>
                pushPage(const RunnerModuleLauncher(module: RunnerModule.bib)),
          ),
          _drawerItem(
            icon: Icons.speed_rounded,
            label: 'Results and splits',
            onTap: () => pushPage(
              const RunnerModuleLauncher(module: RunnerModule.splits),
            ),
          ),
          _drawerItem(
            icon: Icons.flag_outlined,
            label: 'Races',
            onTap: () => pushPage(const RunnerChooseRaceScreen()),
          ),
          const Divider(height: 20),
          _sectionHeader('PREPARE'),
          _drawerItem(
            icon: Icons.directions_run_rounded,
            label: 'Training plan',
            onTap: () => pushPage(
              const RunnerModuleLauncher(module: RunnerModule.training),
            ),
          ),
          _drawerItem(
            icon: Icons.medical_information_outlined,
            label: 'Medical profile',
            onTap: () => pushPage(
              const RunnerModuleLauncher(module: RunnerModule.medical),
            ),
          ),
          _drawerItem(
            icon: Icons.receipt_long_outlined,
            label: 'Invoice and certificate',
            onTap: () => pushPage(
              const RunnerModuleLauncher(module: RunnerModule.invoice),
            ),
          ),
          _drawerItem(
            icon: Icons.groups_outlined,
            label: 'Communities',
            onTap: () => _selectTab(context, 3),
          ),
          const Divider(height: 20),
          _sectionHeader('ACCOUNT'),
          _drawerItem(
            icon: Icons.person_outline_rounded,
            label: 'Profile and account',
            onTap: () => pushPage(
              const RunnerModuleLauncher(module: RunnerModule.profile),
            ),
          ),
          _drawerItem(
            icon: Icons.help_outline_rounded,
            label: 'Support',
            onTap: () => pushPage(
              const SupportTicketsScreen(
                userRole: ApiRole.RUNNER,
                customTitle: 'Runner Support Desk',
              ),
            ),
          ),
          _drawerItem(
            icon: Icons.hotel_outlined,
            iconColor: AppTheme.stupaGoldDark,
            label: 'Stays & Tourism',
            onTap: () => pushPage(const TourismMarketplaceScreen()),
          ),
          _drawerItem(
            icon: Icons.home_outlined,
            label: 'Marathon home',
            onTap: () => _selectTab(context, 0),
          ),
        ];
      case ApiRole.INFLUENCER:
        return [
          _sectionHeader('CAMPAIGN'),
          _drawerItem(
            icon: Icons.timeline_rounded,
            iconColor: AppTheme.crimsonPrimary,
            label: 'Overview',
            onTap: () =>
                pushPage(const InfluencerDashboardScreen(initialTab: 0)),
          ),
          _drawerItem(
            icon: Icons.badge_outlined,
            label: 'Media pass',
            onTap: () =>
                pushPage(const InfluencerDashboardScreen(initialTab: 1)),
          ),
          _drawerItem(
            icon: Icons.inventory_2_outlined,
            label: 'Deliverables',
            onTap: () =>
                pushPage(const InfluencerDashboardScreen(initialTab: 2)),
          ),
          _drawerItem(
            icon: Icons.auto_awesome_outlined,
            iconColor: AppTheme.stupaGoldDark,
            label: 'Brand kit and promo code',
            onTap: () =>
                pushPage(const InfluencerDashboardScreen(initialTab: 3)),
          ),
          const Divider(height: 20),
          _sectionHeader('ACCOUNT'),
          _drawerItem(
            icon: Icons.assignment_outlined,
            label: 'My application',
            onTap: () => pushPage(const InfluencerApplicationScreen()),
          ),
          _drawerItem(
            icon: Icons.person_outline_rounded,
            label: 'Profile and account',
            onTap: () => pushPage(const ProfileHubScreen()),
          ),
          _drawerItem(
            icon: Icons.help_outline_rounded,
            label: 'PR and media desk',
            onTap: () => pushPage(const InfluencerPrDeskScreen()),
          ),
          _drawerItem(
            icon: Icons.home_outlined,
            label: 'Marathon home',
            onTap: () => _selectTab(context, 0),
          ),
        ];
      case ApiRole.TEAM_CAPTAIN:
      case ApiRole.CORPORATE_MANAGER:
      case ApiRole.SCHOOL_COORDINATOR:
        return [
          _sectionHeader('GROUP PORTAL'),
          _drawerItem(
            icon: Icons.groups_rounded,
            iconColor: const Color(0xFF0284C7),
            label: 'Overview & Roster',
            onTap: () => pushPage(const GroupPartnerDashboardScreen()),
          ),
          _drawerItem(
            icon: Icons.volunteer_activism_rounded,
            label: 'Communities',
            onTap: () => _selectTab(context, 3),
          ),
          _drawerItem(
            icon: Icons.hotel_rounded,
            iconColor: AppTheme.stupaGoldDark,
            label: 'Stays & Tourism',
            onTap: () => pushPage(const TourismMarketplaceScreen()),
          ),
          _drawerItem(
            icon: Icons.home_outlined,
            label: 'Marathon home',
            onTap: () => _selectTab(context, 0),
          ),
        ];
      case ApiRole.SPONSOR:
      case ApiRole.VENDOR:
      case ApiRole.TOURISM_PARTNER:
        return [
          _sectionHeader('PARTNER PORTAL'),
          _drawerItem(
            icon: Icons.business_center_rounded,
            iconColor: const Color(0xFF0F766E),
            label: role == ApiRole.SPONSOR
                ? 'Sponsor Overview & Offers'
                : role == ApiRole.VENDOR
                ? 'Expo Stalls & Payments'
                : 'Listings & Guest Bookings',
            onTap: () => pushPage(const GroupPartnerDashboardScreen()),
          ),
          _drawerItem(
            icon: Icons.hotel_rounded,
            iconColor: AppTheme.stupaGoldDark,
            label: 'Stays & Tourism',
            onTap: () => pushPage(const TourismMarketplaceScreen()),
          ),
          _drawerItem(
            icon: Icons.support_agent_rounded,
            label: 'Partner Support Desk',
            onTap: () => pushPage(
              SupportTicketsScreen(
                userRole: role,
                customTitle: 'Partner Support Desk',
              ),
            ),
          ),
          _drawerItem(
            icon: Icons.home_outlined,
            label: 'Marathon home',
            onTap: () => _selectTab(context, 0),
          ),
        ];
    }
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
          color: AppTheme.coolGrey,
        ),
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    Color? iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(
          icon,
          size: 22,
          color: iconColor ?? AppTheme.obsidianHeadings,
        ),
        title: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
