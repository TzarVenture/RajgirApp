import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/ui.dart';
import 'admin_comms_tabs.dart';
import 'admin_content_tabs.dart';
import 'admin_moderation_tabs.dart';
import 'admin_money_tabs.dart';
import 'admin_ops_tabs.dart';
import 'admin_partners_tabs.dart';
import 'admin_people_tabs.dart';
import 'admin_results_tab.dart';
import 'admin_tourism_tabs.dart';

typedef AdminPage = ({String id, IconData icon, String label});

/// The sections of the console, grouped as in the menu.
const Map<String, List<AdminPage>> adminMenu = {
  'Summary': [
    (id: 'overview', icon: Icons.dashboard_rounded, label: 'Overview'),
    (id: 'revenue', icon: Icons.bar_chart_rounded, label: 'Revenue'),
    (id: 'reports', icon: Icons.download_rounded, label: 'Reports'),
  ],
  'Race': [
    (id: 'runners', icon: Icons.directions_run_rounded, label: 'Runners'),
    (id: 'live', icon: Icons.sos_rounded, label: 'Live race'),
    (id: 'results', icon: Icons.emoji_events_rounded, label: 'Results'),
    (id: 'events', icon: Icons.flag_rounded, label: 'Race categories'),
    (id: 'payments', icon: Icons.payments_rounded, label: 'Payments'),
  ],
  'People': [
    (
      id: 'applications',
      icon: Icons.gavel_rounded,
      label: 'Applications and appeals',
    ),
    (id: 'groups', icon: Icons.groups_rounded, label: 'Teams and partners'),
    (
      id: 'volunteers',
      icon: Icons.volunteer_activism_rounded,
      label: 'Volunteers',
    ),
    (id: 'creators', icon: Icons.videocam_rounded, label: 'Creators'),
  ],
  'Partners': [
    (
      id: 'vendors',
      icon: Icons.storefront_rounded,
      label: 'Vendors and stalls',
    ),
    (id: 'sponsors', icon: Icons.handshake_rounded, label: 'Sponsors'),
    (id: 'tourism', icon: Icons.hotel_rounded, label: 'Tourism'),
  ],
  'Content': [
    (id: 'albums', icon: Icons.photo_library_rounded, label: 'Photo albums'),
    (
      id: 'media',
      icon: Icons.play_circle_outline_rounded,
      label: 'Videos, posts and press kit',
    ),
    (id: 'press', icon: Icons.newspaper_rounded, label: 'Press releases'),
    (id: 'cms', icon: Icons.article_outlined, label: 'Site text'),
  ],
  'Messages': [
    (id: 'support', icon: Icons.support_agent_rounded, label: 'Support'),
    (id: 'broadcasts', icon: Icons.campaign_rounded, label: 'Broadcasts'),
    (
      id: 'moderation',
      icon: Icons.shield_outlined,
      label: 'Chat reports and communities',
    ),
  ],
  'System': [
    (id: 'users', icon: Icons.people_alt_rounded, label: 'Users and roles'),
    (id: 'permissions', icon: Icons.key_rounded, label: 'Permissions'),
    (id: 'audit', icon: Icons.history_rounded, label: 'Audit log'),
    (id: 'settings', icon: Icons.settings_rounded, label: 'Settings'),
  ],
};

/// The section that a link of the website's admin area, such as `/admin/stall-payments`, belongs to.
String adminSectionForLink(String link) {
  final path = Uri.tryParse(link)?.path ?? '';
  final part = path.replaceFirst(RegExp(r'^/admin/?'), '').split('/').first;
  return switch (part) {
    'approvals' || 'appeals' => 'applications',
    'registrations' => 'runners',
    'expo-stalls' || 'stall-payments' => 'vendors',
    'chat-reports' || 'communities' => 'moderation',
    'partners' => 'groups',
    'notifications' => 'broadcasts',
    'analytics' => 'revenue',
    _ =>
      adminMenu.values.expand((g) => g).any((p) => p.id == part)
          ? part
          : 'overview',
  };
}

class AdminDashboardScreen extends StatefulWidget {
  /// The id of a section in [adminMenu].
  final String section;
  const AdminDashboardScreen({super.key, this.section = 'overview'});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late String _section = widget.section;

  /// Sections visited before this one, so Back returns to them.
  final List<String> _before = [];

  AdminPage get _page => adminMenu.values
      .expand((g) => g)
      .firstWhere(
        (p) => p.id == _section,
        orElse: () => adminMenu.values.first.first,
      );

  void _open(String id) {
    if (id == _section) return;
    setState(() {
      _before.add(_section);
      _section = id;
    });
  }

  Widget _body() => switch (_page.id) {
    'revenue' => const AdminRevenueTab(),
    'reports' => const AdminReportsTab(),
    'runners' => const AdminRunnersTab(),
    'live' => const AdminLiveRaceTab(),
    'results' => const AdminResultsTab(),
    'events' => const AdminEventsTab(),
    'payments' => const AdminPaymentsTab(),
    'applications' => const AdminAppealsTab(),
    'groups' => const AdminDirectoryTab(),
    'volunteers' => const AdminVolunteersTab(),
    'creators' => const AdminCreatorsTab(),
    'vendors' => const AdminVendorsTab(),
    'sponsors' => const AdminSponsorsTab(),
    'tourism' => const AdminTourismTab(),
    'albums' => const AdminAlbumsTab(),
    'media' => const AdminMediaTab(),
    'press' => const AdminPressTab(),
    'cms' => const AdminCmsTab(),
    'support' => const AdminSupportTab(),
    'broadcasts' => const AdminBroadcastsTab(),
    'moderation' => const AdminModerationTab(),
    'users' => AdminUsersTab(myId: AuthProvider().currentUser?.id),
    'permissions' => const AdminPermissionsTab(),
    'audit' => const AdminAuditTab(),
    'settings' => const AdminSettingsTab(),
    _ => AdminOverviewTab(onOpen: _open),
  };

  Widget _menu(ValueChanged<String> onTap) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final group in adminMenu.entries) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 16, 6),
          child: Text(
            group.key.toUpperCase(),
            style: TextStyle(
              fontSize: 11.5,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w600,
              color: AppTheme.slateMuted,
            ),
          ),
        ),
        for (final p in group.value)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            child: ListTile(
              dense: true,
              leading: Icon(p.icon, size: 20),
              title: Text(p.label, style: const TextStyle(fontSize: 15)),
              selected: p.id == _section,
              selectedColor: AppTheme.crimsonPrimary,
              selectedTileColor: AppTheme.crimsonSoft,
              onTap: () => onTap(p.id),
            ),
          ),
      ],
    ],
  );

  Future<void> _choose() async {
    final id = await showAppSheet<String>(
      context,
      title: 'Admin console',
      builder: (sheet) => Material(
        type: MaterialType.transparency,
        child: _menu((id) => Navigator.pop(sheet, id)),
      ),
    );
    if (id != null && mounted) _open(id);
  }

  @override
  Widget build(BuildContext context) {
    // Tablets on their side have room for the menu next to the section.
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = KeyedSubtree(key: ValueKey(_section), child: _body());
    return PopScope(
      canPop: _before.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _section = _before.removeLast());
      },
      child: Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(
          title: const Text('Admin console'),
          actions: [const NotificationsBellButton(), const SizedBox(width: 4)],
        ),
        body: wide
            ? Row(
                children: [
                  SizedBox(
                    width: 280,
                    child: Material(
                      type: MaterialType.transparency,
                      child: SingleChildScrollView(child: _menu(_open)),
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: body),
                ],
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Material(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(AppTheme.rLg),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppTheme.rLg),
                        onTap: _choose,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppTheme.rLg),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: Row(
                            children: [
                              IconTile(
                                _page.icon,
                                color: AppTheme.crimsonPrimary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'SECTION',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        letterSpacing: 1.1,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.slateMuted,
                                      ),
                                    ),
                                    Text(
                                      _page.label,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.obsidianHeadings,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'Change',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.crimsonPrimary,
                                ),
                              ),
                              Icon(
                                Icons.menu_rounded,
                                color: AppTheme.crimsonPrimary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: body),
                ],
              ),
      ),
    );
  }
}
