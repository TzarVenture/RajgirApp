import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/storage/session_storage.dart';
import '../core/utils/registration_guard.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/unread_provider.dart';
import 'auth/login_screen.dart';
import 'community/community_hub_screen.dart';
import 'me/me_screen.dart';
import 'media/media_screen.dart';
import 'races/races_screen.dart';
import 'results/results_screen.dart';
import 'training/training_screen.dart';

/// The app's tabs. Which ones show depends on the signed-in role.
enum ShellTab { home, explore, train, community, results, me }

/// Role-aware bottom navigation:
/// - no role yet: Home (marathon) · Train · Community · Results · You
/// - runner: My Race · Explore · Train · Community · You
/// - other roles: role Home · Explore · Community · Results · You
///
/// [initialIndex] keeps the old tab codes used by notification links:
/// 0 marathon home, 1 training, 2 chats, 3 clubs, 4 results, 5 media, 9 role home.
class MainShellScreen extends StatefulWidget {
  final int initialIndex;
  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with SingleTickerProviderStateMixin {
  /// Soft cross-fade when switching tabs (the pages themselves stay alive in the IndexedStack).
  late final AnimationController _tabFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  ApiUser? _user;
  ShellTab _tab = ShellTab.home;
  bool _redirectingToLogin = false;
  final Set<ShellTab> _opened = {};
  final _communityKey = GlobalKey<CommunityHubScreenState>();
  int _communityInitial = 0;

  ApiRole? get _role => _user?.role;

  List<ShellTab> get _tabs => switch (_role) {
    null => const [
      ShellTab.home,
      ShellTab.train,
      ShellTab.community,
      ShellTab.results,
      ShellTab.me,
    ],
    ApiRole.RUNNER => const [
      ShellTab.home,
      ShellTab.explore,
      ShellTab.train,
      ShellTab.community,
      ShellTab.me,
    ],
    _ => const [
      ShellTab.home,
      ShellTab.explore,
      ShellTab.community,
      ShellTab.results,
      ShellTab.me,
    ],
  };

  @override
  void initState() {
    super.initState();
    _user = AuthProvider().currentUser;
    AuthProvider().addListener(_onAuthChanged);
    ApiClient().loadEventInfo().then((_) {
      if (mounted) setState(() {});
    });
    if (_user == null) {
      SessionStorage.getCachedUser().then((u) {
        if (mounted && _user == null && u != null) setState(() => _user = u);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _selectLegacy(widget.initialIndex, haptic: false),
    );
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    _tabFade.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted) return;
    final u = AuthProvider().currentUser;
    if (u != null &&
        (u.role != _role ||
            u.id != _user?.id ||
            u.avatarUrl != _user?.avatarUrl)) {
      setState(() {
        final roleChanged = u.role != _role;
        _user = u;
        if (roleChanged) {
          _opened.clear();
          _tab = ShellTab.home;
        }
      });
    }
    if (_redirectingToLogin || AuthProvider().isAuthenticated) return;
    _redirectingToLogin = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    });
  }

  void _go(ShellTab tab, {bool haptic = true}) {
    if (!_tabs.contains(tab)) tab = ShellTab.home;
    if (tab == _tab) return;
    if (haptic) HapticFeedback.selectionClick();
    setState(() => _tab = tab);
    if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _tabFade.forward(from: 0);
    }
    UnreadCounts().refresh();
  }

  /// Old tab codes → new tabs (screens still call onSelectTab with these).
  void _selectLegacy(int code, {bool haptic = true}) {
    switch (code) {
      case 0:
        _go(_role == null ? ShellTab.home : ShellTab.explore, haptic: haptic);
      case 1:
        if (_tabs.contains(ShellTab.train)) {
          _go(ShellTab.train, haptic: haptic);
        } else {
          _push(TrainingScreen(onSelectTab: _selectLegacy));
        }
      case 2 || 3:
        _communityInitial = code == 2 ? 0 : 1;
        _communityKey.currentState?.show(_communityInitial);
        _go(ShellTab.community, haptic: haptic);
      case 4:
        if (_tabs.contains(ShellTab.results)) {
          _go(ShellTab.results, haptic: haptic);
        } else {
          _push(ResultsScreen(onSelectTab: _selectLegacy));
        }
      case 5:
        _push(const MediaScreen());
      case 9:
        _go(ShellTab.home, haptic: haptic);
    }
  }

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  Widget _page(ShellTab t) {
    final races = RacesScreen(onSelectTab: _selectLegacy);
    return switch (t) {
      ShellTab.home =>
        _role == null
            ? races
            : (RegistrationGuard.dashboardForRole(_role) ?? races),
      ShellTab.explore => races,
      ShellTab.train => TrainingScreen(onSelectTab: _selectLegacy),
      ShellTab.community => CommunityHubScreen(
        key: _communityKey,
        onSelectTab: _selectLegacy,
        initial: _communityInitial,
      ),
      ShellTab.results => ResultsScreen(onSelectTab: _selectLegacy),
      ShellTab.me => MeScreen(onSelectTab: _selectLegacy),
    };
  }

  (String, IconData, IconData) _meta(ShellTab t) => switch (t) {
    ShellTab.home => switch (_role) {
      null => ('Home', Icons.home_outlined, Icons.home_rounded),
      ApiRole.RUNNER => (
        'My Race',
        Icons.directions_run_outlined,
        Icons.directions_run_rounded,
      ),
      ApiRole.VOLUNTEER => (
        'My Shift',
        Icons.badge_outlined,
        Icons.badge_rounded,
      ),
      ApiRole.INFLUENCER => (
        'Studio',
        Icons.videocam_outlined,
        Icons.videocam_rounded,
      ),
      _ => (
        'Portal',
        Icons.space_dashboard_outlined,
        Icons.space_dashboard_rounded,
      ),
    },
    ShellTab.explore => (
      'Explore',
      Icons.explore_outlined,
      Icons.explore_rounded,
    ),
    ShellTab.train => (
      'Train',
      Icons.fitness_center_outlined,
      Icons.fitness_center_rounded,
    ),
    ShellTab.community => (
      'Community',
      Icons.forum_outlined,
      Icons.forum_rounded,
    ),
    ShellTab.results => (
      'Results',
      Icons.emoji_events_outlined,
      Icons.emoji_events_rounded,
    ),
    ShellTab.me => ('You', Icons.person_outline_rounded, Icons.person_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    if (!tabs.contains(_tab)) _tab = ShellTab.home;
    _opened.add(_tab);
    final index = tabs.indexOf(_tab);

    return PopScope(
      canPop: _tab == ShellTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(ShellTab.home);
      },
      child: Scaffold(
        body: FadeTransition(
          opacity: CurvedAnimation(
            parent: _tabFade,
            curve: Curves.easeOutCubic,
          ).drive(Tween(begin: 0.35, end: 1)),
          child: IndexedStack(
            index: index,
            children: [
              for (final t in tabs)
                _opened.contains(t)
                    ? KeyedSubtree(
                        key: ValueKey('${t.name}-${_role?.name}'),
                        child: _page(t),
                      )
                    : const SizedBox.shrink(),
            ],
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.borderLight)),
            boxShadow: AppTheme.isDark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x0D15120F),
                      blurRadius: 20,
                      offset: Offset(0, -4),
                    ),
                  ],
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.1,
            child: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => _go(tabs[i]),
              destinations: [
                for (final t in tabs)
                  NavigationDestination(
                    icon: _icon(t, false),
                    selectedIcon: _icon(t, true),
                    label: _meta(t).$1,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _icon(ShellTab t, bool selected) {
    final m = _meta(t);
    final icon = Icon(selected ? m.$3 : m.$2);
    if (t != ShellTab.community) return icon;
    return ListenableBuilder(
      listenable: UnreadCounts(),
      builder: (_, child) =>
          CountBadge(count: UnreadCounts().chat, child: child!),
      child: icon,
    );
  }
}
