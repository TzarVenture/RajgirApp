import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/race_entry_rules.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/home_sections.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/ui.dart';
import '../auth/role_chooser_screen.dart';
import '../feed/feed_screen.dart';
import '../runner/runner_connect_screen.dart';
import '../tourism/tourism_marketplace_screen.dart';

class RacesScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const RacesScreen({super.key, this.onSelectTab});

  @override
  State<RacesScreen> createState() => _RacesScreenState();
}

class _RacesScreenState extends State<RacesScreen> {
  /// Only races that came from the server: the built-in list must not look open for registration.
  List<RaceCategory> _categories = RaceCategoryCatalog.isLive
      ? RaceCategoryCatalog.current
      : const [];
  bool _racesLoading = true;
  bool _racesFailed = false;
  ApiUser? _currentUser;

  @override
  void initState() {
    super.initState();
    AuthProvider().addListener(_onAuthChanged);
    _loadAll();
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    // Only read the new state: fetching the profile here would notify this listener again, forever.
    if (mounted) setState(() => _currentUser = AuthProvider().currentUser);
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadEvents(), _loadUser()]);
  }

  Future<void> _loadEvents() async {
    var failed = false;
    var live = _categories;
    try {
      live = await ApiClient().getPublicEvents();
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _categories = live;
        _racesFailed = failed && live.isEmpty;
        _racesLoading = false;
      });
    }
  }

  Future<void> _loadUser() async {
    final cached =
        AuthProvider().currentUser ?? await SessionStorage.getCachedUser();
    if (mounted) setState(() => _currentUser = cached);
    try {
      final token = await SessionStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final fresh = await ApiClient().getMe();
        if (mounted) setState(() => _currentUser = fresh);
      }
    } catch (_) {}
  }

  void _openDashboardOrRegister() {
    final user = _currentUser;
    final dash = user?.role != null
        ? RegistrationGuard.dashboardForRole(user!.role!)
        : null;
    if (dash != null && widget.onSelectTab != null) {
      widget.onSelectTab!(9);
    } else if (dash != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => dash));
    } else {
      // Website parity: "Register" opens the role chooser (runner, volunteer, team, partner...).
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const RoleChooserScreen()))
          .then((_) => _loadUser());
    }
  }

  Future<void> _handleCategoryAction(RaceCategory cat) async {
    await RegistrationGuard.openRunnerRegistration(
      context,
      initialDistance: cat.distance,
      // A race that cannot be booked yet: sign up now and choose the race later.
      initialPickLater: !cat.isBookable,
      knownUser: _currentUser,
    );
    _loadUser();
  }

  @override
  Widget build(BuildContext context) {
    final firstName = (_currentUser?.firstName ?? '').trim();

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        titleSpacing: 20,
        title: Image.asset(
          'assets/images/rajgir_new_logo.png',
          height: 36,
          cacheWidth: 180,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
          errorBuilder: (_, __, ___) => Icon(
            Icons.directions_run_rounded,
            color: AppTheme.crimsonPrimary,
            size: 26,
          ),
        ),
        actions: [
          NotificationsBellButton(
            onOpenChatTab: () => widget.onSelectTab?.call(2),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.crimsonPrimary,
        onRefresh: _loadAll,
        child: _racesLoading && _categories.isEmpty
            ? ListView(
                padding: EdgeInsets.zero,
                children: const [SkeletonList(count: 4, height: 140)],
              )
            : Column(
                children: [
                  if (_racesFailed) _failedNotice(),
                  Expanded(
                    child: HomeContent(
                      races: _categories,
                      greeting: firstName.isEmpty
                          ? null
                          : 'Welcome, $firstName',
                      hasRole: _currentUser?.role != null,
                      onMain: _openDashboardOrRegister,
                      onExplore: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const TourismMarketplaceScreen(),
                        ),
                      ),
                      onRace: _handleCategoryAction,
                      quickLinks: [
                        if (_currentUser != null)
                          (
                            Icons.newspaper_outlined,
                            'Feed',
                            () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const FeedScreen(),
                              ),
                            ),
                          ),
                        if (_currentUser?.role == ApiRole.RUNNER)
                          (
                            Icons.people_outline_rounded,
                            'Connect',
                            () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const RunnerConnectScreen(),
                              ),
                            ),
                          ),
                        (
                          Icons.fitness_center_outlined,
                          'Training',
                          () => widget.onSelectTab?.call(1),
                        ),
                        (
                          Icons.emoji_events_outlined,
                          'Results',
                          () => widget.onSelectTab?.call(4),
                        ),
                        (
                          Icons.photo_library_outlined,
                          'Media',
                          () => widget.onSelectTab?.call(5),
                        ),
                        (
                          Icons.hotel_outlined,
                          'Stays',
                          () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const TourismMarketplaceScreen(),
                            ),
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

  Widget _failedNotice() => Container(
    color: AppTheme.stupaGoldLight,
    padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Race categories could not be loaded right now.',
            style: TextStyle(fontSize: 13, color: AppTheme.charcoalBody),
          ),
        ),
        TextButton(
          onPressed: () {
            setState(() => _racesLoading = true);
            _loadEvents();
          },
          child: const Text('Try again'),
        ),
      ],
    ),
  );
}
