import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/chat/chat_socket_service.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/animated_header_icon_button.dart';
import '../../widgets/animated_reveal.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/rajgir_drawer.dart';
import '../../widgets/status_card.dart';
import '../auth/login_screen.dart';
import '../chat/chat_list_screen.dart';
import '../notifications/notifications_screen.dart';
import '../support/support_tickets_screen.dart';

class HomeScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const HomeScreen({super.key, this.onSelectTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ApiUser? _currentUser;
  bool _backendOnline = true;
  int _unreadChatCount = 0;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  final List<StreamSubscription> _chatSubs = [];

  @override
  void initState() {
    super.initState();
    _currentUser = AuthProvider().currentUser;
    AuthProvider().addListener(_onAuthChanged);
    _chatSubs.addAll([
      ChatSocketService().onMessageNew.listen((_) => _loadUnreadChat()),
      ChatSocketService().onChannelRead.listen((_) => _loadUnreadChat()),
    ]);
    _loadUser();
    _checkBackend();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    try {
      final live = await ApiClient().getPublicEvents();
      if (mounted && live.isNotEmpty) {
        setState(() => _categories = live);
      }
    } catch (_) {}
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() => _currentUser = AuthProvider().currentUser);
      _loadUnreadChat();
    }
  }

  @override
  void dispose() {
    for (final s in _chatSubs) {
      s.cancel();
    }
    AuthProvider().removeListener(_onAuthChanged);
    super.dispose();
  }

  Future<void> _loadUnreadChat() async {
    final user = _currentUser;
    if (user == null || user.role == null) {
      if (mounted && _unreadChatCount != 0) {
        setState(() => _unreadChatCount = 0);
      }
      return;
    }
    try {
      final count = await ApiClient().getChatUnread();
      if (mounted) setState(() => _unreadChatCount = count);
    } catch (_) {}
  }

  Future<void> _openChat() async {
    final user = _currentUser;
    if (user == null) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
      await _loadUser();
      return;
    }
    if (user.role == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Complete your race or volunteer registration to unlock community chat.'),
          action: widget.onSelectTab != null
              ? SnackBarAction(label: 'My Hub', onPressed: () => widget.onSelectTab!(3))
              : null,
        ),
      );
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatListScreen()));
    await _loadUnreadChat();
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => NotificationsScreen(currentUser: _currentUser)),
    );
    await _loadUnreadChat();
  }

  Future<void> _openSupport() async {
    if (_currentUser == null) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
      await _loadUser();
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SupportTicketsScreen(userRole: _currentUser?.role)),
    );
  }

  Future<void> _loadUser() async {
    final cached = await SessionStorage.getCachedUser();
    if (mounted) setState(() => _currentUser = cached);

    try {
      final token = await SessionStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final fresh = await ApiClient().getMe();
        if (mounted) setState(() => _currentUser = fresh);
        await _loadUnreadChat();
      } else if (mounted) {
        setState(() {
          _currentUser = null;
          _unreadChatCount = 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _checkBackend() async {
    try {
      final online = await ApiClient().checkHealth();
      if (mounted) setState(() => _backendOnline = online);
    } catch (_) {
      if (mounted) setState(() => _backendOnline = false);
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      drawer: RajgirDrawer(
        currentUser: _currentUser,
        onSelectTab: widget.onSelectTab,
        onUserChanged: _loadUser,
      ),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 12,
        title: Builder(
          builder: (ctx) => InkWell(
            onTap: () => Scaffold.of(ctx).openDrawer(),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.menu_rounded, color: AppTheme.obsidianHeadings, size: 22),
                  const SizedBox(width: 8),
                  Image.asset(
                    'assets/images/mainLogo.png',
                    height: 30,
                    cacheWidth: 200,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.directions_run_rounded,
                      color: AppTheme.crimsonPrimary,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'RAJGIR MARATHON',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_backendOnline)
                              const PulsingDot(color: AppTheme.successGreen, size: 6)
                            else
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(color: AppTheme.errorRed, shape: BoxShape.circle),
                              ),
                            const SizedBox(width: 5),
                            Text(
                              _backendOnline ? 'LIVE • 21 NOV 2027' : 'OFFLINE',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: _backendOnline ? AppTheme.successGreen : AppTheme.errorRed,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          AnimatedHeaderIconButton(
            icon: Icons.chat_bubble_outline_rounded,
            tooltip: 'Community & Direct Chat',
            badgeCount: _unreadChatCount,
            onPressed: _openChat,
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: AnimatedHeaderIconButton(
              icon: Icons.notifications_none_rounded,
              tooltip: 'Notifications & Updates',
              showDot: _unreadChatCount > 0,
              onPressed: _openNotifications,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.crimsonPrimary,
        onRefresh: () async {
          await _loadUser();
          await _checkBackend();
          await _loadEvents();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // 1. Personalized Athlete Pass / Event Card
            FadeSlideIn(index: 0, child: _buildTopPassCard()),
            const SizedBox(height: 16),

            // 2. Quick Actions Dock (Native App Shortcuts)
            FadeSlideIn(index: 1, child: _buildQuickActionDock()),
            const SizedBox(height: 22),

            // 3. Horizontal Race Categories Carousel
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Race Categories',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                TextButton(
                  onPressed: () => widget.onSelectTab?.call(1),
                  child: const Text(
                    'View All',
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 174,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                itemBuilder: (context, index) => _buildRaceDeckCard(_categories[index]),
              ),
            ),
            const SizedBox(height: 22),

            // 4. Participate & Roles (Compact App List)
            const Text(
              'Participate & Roles',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 10),
            _buildRoleGrid(),
            const SizedBox(height: 22),

            // 5. Race Day Essentials Strip
            const Text(
              'Race Day Essentials',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 10),
            _buildEssentialsStrip(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopPassCard() {
    final user = _currentUser;
    final firstName = (user?.firstName.isNotEmpty == true)
        ? user!.firstName
        : (user?.fullName.split(' ').first ?? 'Runner');

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF141824), Color(0xFF23293D)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF141824).withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -18,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.crimsonPrimary.withValues(alpha: 0.14),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.crimsonPrimary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        user != null ? (user.role?.name.replaceAll('_', ' ') ?? 'ATHLETE') : 'EDITION 2027',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const Spacer(),
                    const _CompactCountdownBadge(),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  user != null ? '${_greeting()}, $firstName' : 'Rajgir Heritage Marathon',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user != null
                      ? (user.role != null
                          ? 'Your portal, digital bib, and race updates are ready.'
                          : 'Choose a race category or volunteer track to get started.')
                      : 'Vishwa Shanti Stupa • 42.2K, 21.1K, 10K, 5K & 3K',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.78),
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: AnimatedScaleTap(
                        onTap: () {
                          if (user != null && user.role != null) {
                            final dash = RegistrationGuard.dashboardForRole(user.role);
                            if (dash != null) {
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => dash)).then((_) => _loadUser());
                              return;
                            }
                          }
                          RegistrationGuard.openRunnerRegistration(
                            context,
                            initialDistance: _categories.firstWhere((c) => c.isOpenForRegistration, orElse: () => _categories.first).distance,
                            knownUser: user,
                          ).then((_) => _loadUser());
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: AppTheme.crimsonPrimary,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                user != null && user.role != null ? 'Open My Portal' : 'Register Now',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (user == null) ...[
                      const SizedBox(width: 10),
                      AnimatedScaleTap(
                        onTap: () {
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())).then((_) => _loadUser());
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                          ),
                          child: const Text(
                            'Sign In',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionDock() {
    return Row(
      children: [
        _quickActionItem(
          icon: Icons.badge_outlined,
          label: 'My Hub',
          color: AppTheme.crimsonPrimary,
          onTap: () => widget.onSelectTab?.call(3),
        ),
        const SizedBox(width: 10),
        _quickActionItem(
          icon: Icons.flag_outlined,
          label: 'Races',
          color: const Color(0xFF1D4ED8),
          onTap: () => widget.onSelectTab?.call(1),
        ),
        const SizedBox(width: 10),
        _quickActionItem(
          icon: Icons.chat_bubble_outline_rounded,
          label: 'Chat',
          color: const Color(0xFF0F766E),
          badge: _unreadChatCount,
          onTap: _openChat,
        ),
        const SizedBox(width: 10),
        _quickActionItem(
          icon: Icons.support_agent_rounded,
          label: 'Helpdesk',
          color: AppTheme.stupaGoldDark,
          onTap: _openSupport,
        ),
      ],
    );
  }

  Widget _quickActionItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    int badge = 0,
  }) {
    return Expanded(
      child: AnimatedScaleTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  if (badge > 0)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppTheme.crimsonPrimary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRaceDeckCard(RaceCategory cat) {
    final isOpen = cat.isOpenForRegistration;
    String statusText = 'Open';
    BadgeVariant badgeVariant = BadgeVariant.success;
    if (cat.registrationState == 'NOT_YET_OPEN') {
      statusText = cat.registrationOpensAt != null
          ? 'Opens ${DateFormat('d MMM').format(cat.registrationOpensAt!.toLocal())}'
          : 'Soon';
      badgeVariant = BadgeVariant.warning;
    } else if (cat.registrationState == 'CLOSED') {
      statusText = 'Closed';
      badgeVariant = BadgeVariant.neutral;
    } else if (cat.isSoldOut) {
      statusText = 'Sold Out';
      badgeVariant = BadgeVariant.warning;
    } else if (cat.spotsLeft != null) {
      statusText = '${cat.spotsLeft} left';
    }

    return Container(
      width: 215,
      margin: const EdgeInsets.only(right: 12),
      child: AnimatedScaleTap(
        onTap: () {
          if (isOpen) {
            RegistrationGuard.openRunnerRegistration(
              context,
              initialDistance: cat.distance,
              knownUser: _currentUser,
            ).then((_) => _loadUser());
          } else {
            widget.onSelectTab?.call(1);
          }
        },
        child: StatusCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.crimsonBorder),
                    ),
                    child: Text(
                      cat.distance,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                  ),
                  MetricBadge(label: statusText, variant: badgeVariant),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cat.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Start ${cat.formattedStartTime} • Min ${cat.minAge} yrs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '₹${cat.fee}',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isOpen ? AppTheme.obsidianHeadings : AppTheme.inputFill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isOpen ? 'Enter →' : 'Details',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isOpen ? Colors.white : AppTheme.slateMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 2.05,
      children: [
        _buildCompactRoleTile(
          icon: Icons.volunteer_activism_rounded,
          color: AppTheme.crimsonPrimary,
          title: 'Volunteer',
          subtitle: 'Join race crew',
          onTap: () => RegistrationGuard.openVolunteerRegistration(context, knownUser: _currentUser).then((_) => _loadUser()),
        ),
        _buildCompactRoleTile(
          icon: Icons.groups_rounded,
          color: const Color(0xFF1D4ED8),
          title: 'Teams & Corp',
          subtitle: 'Group rosters',
          onTap: () => RegistrationGuard.openGroupPartnerRegistration(context, knownUser: _currentUser).then((_) => _loadUser()),
        ),
        _buildCompactRoleTile(
          icon: Icons.explore_rounded,
          color: const Color(0xFF0F766E),
          title: 'Explore Rajgir',
          subtitle: 'Stays & travel',
          onTap: () => widget.onSelectTab?.call(2),
        ),
        _buildCompactRoleTile(
          icon: Icons.campaign_rounded,
          color: const Color(0xFFB45309),
          title: 'Creators',
          subtitle: 'Media pass',
          onTap: () => RegistrationGuard.openInfluencerRegistration(context, knownUser: _currentUser).then((_) => _loadUser()),
        ),
      ],
    );
  }

  Widget _buildCompactRoleTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return AnimatedScaleTap(
      onTap: onTap,
      child: StatusCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEssentialsStrip() {
    final items = [
      (Icons.medical_services_outlined, AppTheme.crimsonPrimary, 'Aid Every 1.5 km'),
      (Icons.water_drop_outlined, const Color(0xFF2563EB), 'Hydration & Gels'),
      (Icons.sensors_rounded, AppTheme.stupaGoldDark, 'RFID Chip Timing'),
      (Icons.workspace_premium_outlined, AppTheme.successGreen, 'Finisher Medal'),
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final item = items[i];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.$1, size: 16, color: item.$2),
                const SizedBox(width: 6),
                Text(
                  item.$3,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.charcoalBody),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CompactCountdownBadge extends StatefulWidget {
  const _CompactCountdownBadge();

  @override
  State<_CompactCountdownBadge> createState() => _CompactCountdownBadgeState();
}

class _CompactCountdownBadgeState extends State<_CompactCountdownBadge> {
  static final DateTime _raceStart = DateTime.parse('${AppConstants.raceDate}T05:00:00+05:30');
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _compute();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() => _remaining = _compute());
    });
  }

  Duration _compute() {
    final diff = _raceStart.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final days = _remaining.inDays;
    final hours = _remaining.inHours % 24;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 12, color: Colors.white70),
          const SizedBox(width: 4),
          Text(
            '${days}d ${hours}h to race',
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
