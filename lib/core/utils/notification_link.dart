import 'package:flutter/material.dart';

import '../../models/community_model.dart';
import '../../models/user_model.dart';
import '../../screens/communities/communities_screen.dart';
import '../../screens/communities/community_detail_screen.dart';
import '../../screens/group_partner/group_partner_dashboard_screen.dart';
import '../../screens/influencer/influencer_dashboard_screen.dart';
import '../../screens/main_shell.dart';
import '../../screens/runner/runner_choose_race_screen.dart';
import '../../screens/runner/race_day_check_in_screen.dart';
import '../../screens/runner/runner_payment_screen.dart';
import '../../screens/runner/runner_dashboard_screen.dart';
import '../../screens/runner/runner_module_launcher.dart';
import '../../screens/support/support_tickets_screen.dart';
import '../../screens/tourism/tourism_marketplace_screen.dart';
import '../../screens/volunteer/volunteer_dashboard_screen.dart';
import '../../widgets/ui.dart';
import '../api/api_client.dart';
import 'registration_guard.dart';

/// The app screen for a website address sent with a notification
/// (website: components/dashboard/notificationHref.ts). Null when there is nothing to open.
/// A [MainShellScreen] stands for one of the main tabs.
Widget? notificationTarget(String? href, String? category, ApiRole? role) {
  final path = Uri.tryParse((href ?? '').trim())?.path ?? '';
  final parts = path.split('/').where((p) => p.isNotEmpty).toList();
  String at(int i) => i < parts.length ? parts[i] : '';
  final home = RegistrationGuard.dashboardForRole(role);

  if ((category ?? '').toUpperCase() == 'CHAT' &&
      (parts.isEmpty || path == '/dashboard')) {
    return const MainShellScreen(initialIndex: 2);
  }
  switch (at(0)) {
    case 'chat':
      return const MainShellScreen(initialIndex: 2);
    case 'training':
      return const MainShellScreen(initialIndex: 1);
    case 'results':
      return const MainShellScreen(initialIndex: 4);
    case 'media':
      return const MainShellScreen(initialIndex: 5);
    case 'trips':
      return const TourismMarketplaceScreen(initialTab: 1);
    case 'tourism':
      return const TourismMarketplaceScreen();
    case 'community':
      return _community(at(1));
    case 'admin':
      // The admin console is website-only.
      return null;
    case 'dashboard':
      break;
    default:
      return null;
  }

  if (at(1) == 'support' || at(2) == 'support') {
    return role == ApiRole.INFLUENCER
        ? const InfluencerPrDeskScreen()
        : SupportTicketsScreen(userRole: role);
  }
  return switch (at(1)) {
    '' => home,
    'notifications' => null,
    'communities' => _community(at(2)),
    'runner' => _runner(at(2)),
    'volunteer' => VolunteerDashboardScreen(
      initialSection: switch (at(2)) {
        'shift' => 'duty',
        'sop' => 'sops',
        final s => s,
      },
    ),
    'influencer' => switch (at(2)) {
      'application' => const InfluencerApplicationScreen(),
      'pass' => const InfluencerDashboardScreen(initialTab: 1),
      'deliverables' => const InfluencerDashboardScreen(initialTab: 2),
      'brand-kit' => const InfluencerDashboardScreen(initialTab: 3),
      _ => const InfluencerDashboardScreen(),
    },
    'team' ||
    'corporate' ||
    'school' ||
    'sponsor' ||
    'vendor' ||
    'tourism' => GroupPartnerDashboardScreen(initialSection: at(2)),
    _ => home,
  };
}

Widget _runner(String page) => switch (page) {
  'race' => const RunnerChooseRaceScreen(),
  'check-in' => const RaceDayCheckInScreen(),
  'pay' => const RunnerPaymentScreen(),
  'splits' => const RunnerModuleLauncher(module: RunnerModule.splits),
  'bib' => const RunnerModuleLauncher(module: RunnerModule.bib),
  'medical' => const RunnerModuleLauncher(module: RunnerModule.medical),
  'training' => const RunnerModuleLauncher(module: RunnerModule.training),
  'invoice' => const RunnerModuleLauncher(module: RunnerModule.invoice),
  'profile' => const RunnerModuleLauncher(module: RunnerModule.profile),
  _ => const RunnerDashboardScreen(),
};

Widget _community(String id) => id.isEmpty || id == 'new'
    ? const CommunitiesScreen()
    : CommunityLinkScreen(id: id);

/// Loads a community that is only known by its id, then shows it.
class CommunityLinkScreen extends StatefulWidget {
  final String id;
  const CommunityLinkScreen({super.key, required this.id});

  @override
  State<CommunityLinkScreen> createState() => _CommunityLinkScreenState();
}

class _CommunityLinkScreenState extends State<CommunityLinkScreen> {
  late Future<ClubCommunity> _load = ApiClient().getCommunity(widget.id);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _load,
    builder: (_, snap) {
      if (snap.hasData) return CommunityDetailScreen(community: snap.data!);
      return Scaffold(
        appBar: AppBar(title: const Text('Community')),
        body: snap.hasError
            ? ErrorState(
                message: errorText(snap.error!),
                onRetry: () =>
                    setState(() => _load = ApiClient().getCommunity(widget.id)),
              )
            : const SkeletonList(),
      );
    },
  );
}
