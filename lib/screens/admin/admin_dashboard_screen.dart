import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/user_profile_menu_button.dart';
import 'admin_comms_tabs.dart';
import 'admin_moderation_tabs.dart';
import 'admin_ops_tabs.dart';
import 'admin_partners_tabs.dart';

class AdminDashboardScreen extends StatefulWidget {
  final int initialTab;
  const AdminDashboardScreen({super.key, this.initialTab = 0});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late int _currentTab;

  static const _tabs = [
    (Icons.dashboard_rounded, 'Overview'),
    (Icons.people_alt_rounded, 'Users'),
    (Icons.flag_rounded, 'Events'),
    (Icons.gavel_rounded, 'Appeals'),
    (Icons.shield_outlined, 'Moderation'),
    (Icons.support_agent_rounded, 'Support & Pay'),
    (Icons.campaign_rounded, 'Broadcasts'),
    (Icons.storefront_rounded, 'Partners'),
  ];

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab.clamp(0, _tabs.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthProvider().currentUser;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Admin Console'),
        actions: [
          const NotificationsBellButton(),
          UserProfileMenuButton(user: user),
        ],
      ),
      body: Column(
        children: [
          Container(
            height: 52,
            color: AppTheme.surfaceElevated,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: _tabs.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final active = idx == _currentTab;
                final tab = _tabs[idx];
                return GestureDetector(
                  onTap: () => setState(() => _currentTab = idx),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? AppTheme.crimsonPrimary
                          : AppTheme.inputFill,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: active
                            ? AppTheme.crimsonPrimary
                            : AppTheme.borderLight,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tab.$1,
                          size: 15,
                          color: active ? Colors.white : AppTheme.slateMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tab.$2,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: active
                                ? Colors.white
                                : AppTheme.obsidianHeadings,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: IndexedStack(
              index: _currentTab,
              children: [
                AdminOverviewTab(
                  onJumpToTab: (i) => setState(() => _currentTab = i),
                ),
                const AdminUsersTab(),
                const AdminEventsTab(),
                const AdminAppealsTab(),
                const AdminModerationTab(),
                const AdminSupportPaymentsTab(),
                const AdminBroadcastsLogsTab(),
                const AdminPartnersTourismTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
