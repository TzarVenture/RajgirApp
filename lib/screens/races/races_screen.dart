import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/rajgir_drawer.dart';
import '../../widgets/user_profile_menu_button.dart';
import '../runner/runner_registration_wizard.dart';
import '../auth/role_chooser_screen.dart';
import '../tourism/tourism_marketplace_screen.dart';

class RacesScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const RacesScreen({super.key, this.onSelectTab});

  @override
  State<RacesScreen> createState() => _RacesScreenState();
}

class _RacesScreenState extends State<RacesScreen> {
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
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
    if (mounted) _loadUser();
  }

  Future<void> _loadAll() async {
    await Future.wait([_loadEvents(), _loadUser()]);
  }

  Future<void> _loadEvents() async {
    try {
      final live = await ApiClient().getPublicEvents();
      if (mounted && live.isNotEmpty) {
        setState(() => _categories = live);
      }
    } catch (_) {}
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
    if (dash != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => dash));
    } else {
      // Website parity: "Register" opens the role chooser (runner, volunteer, team, partner...).
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const RoleChooserScreen()))
          .then((_) => _loadUser());
    }
  }

  Future<void> _handleCategoryAction(RaceCategory cat) async {
    if (cat.isClosed || cat.isNotYetOpen || cat.isSoldOut) {
      if (_currentUser?.role == ApiRole.RUNNER) {
        _openDashboardOrRegister();
      } else {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                const RunnerRegistrationWizard(initialPickLater: true),
          ),
        );
        _loadUser();
      }
      return;
    }
    await RegistrationGuard.openRunnerRegistration(
      context,
      initialDistance: cat.distance,
      knownUser: _currentUser,
    );
    _loadUser();
  }

  @override
  Widget build(BuildContext context) {
    final firstName = (_currentUser?.firstName ?? 'Runner')
        .trim()
        .toUpperCase();

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      drawer: RajgirDrawer(
        currentUser: _currentUser,
        onSelectTab: widget.onSelectTab,
        onUserChanged: _loadUser,
      ),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0.5,
        titleSpacing: 4,
        leading: Builder(
          builder: (ctx) => Center(
            child: Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.only(left: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderLight),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Scaffold.of(ctx).openDrawer(),
                  child: const Tooltip(
                    message: 'Menu',
                    child: Icon(
                      Icons.menu_rounded,
                      size: 20,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Image.asset(
          'assets/images/mainLogo.png',
          height: 34,
          cacheWidth: 180,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.directions_run_rounded,
            color: AppTheme.crimsonPrimary,
            size: 26,
          ),
        ),
        actions: [
          NotificationsBellButton(
            onOpenChatTab: () => widget.onSelectTab?.call(2),
          ),
          UserProfileMenuButton(
            user: _currentUser,
            onProfileChanged: _loadUser,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.crimsonPrimary,
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _buildWelcomeCountdownCard(firstName),
            const SizedBox(height: 14),
            _buildRegistrationStatusCard(),
            const SizedBox(height: 12),
            _buildTourismPromoCard(),
            const SizedBox(height: 22),
            _sectionHeader(
              icon: Icons.flag_rounded,
              title: 'RACES',
              trailing: '${_categories.length} Distances',
            ),
            const SizedBox(height: 12),
            ..._categories.map(_buildRaceCategoryCard),
            const SizedBox(height: 12),
            _sectionHeader(
              icon: Icons.event_note_rounded,
              title: 'RACE WEEK',
              trailing: 'Nov 2027',
            ),
            const SizedBox(height: 12),
            _buildRaceWeekTimeline(),
            const SizedBox(height: 22),
            _sectionHeader(
              icon: Icons.campaign_rounded,
              title: 'UPDATES',
              trailing: 'Preview',
            ),
            const SizedBox(height: 12),
            _buildAnnouncementsSection(),
            const SizedBox(height: 22),
            _buildBottomCtaCard(),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String title,
    String? trailing,
  }) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppTheme.crimsonSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: AppTheme.crimsonPrimary),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const Spacer(),
        if (trailing != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Text(
              trailing,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.slateMuted,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWelcomeCountdownCard(String firstName) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -12,
            child: Icon(
              Icons.terrain_rounded,
              size: 132,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _heroChip(Icons.calendar_today_rounded, '21 NOV 2027'),
                    const SizedBox(width: 8),
                    _heroChip(Icons.location_on_rounded, 'Rajgir, Bihar'),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'WELCOME, $firstName',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Vishwa Shanti Stupa · Ratnagiri Hills',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFCBD5E1),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppTheme.crimsonPrimary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.crimsonPrimary.withValues(
                            alpha: 0.45,
                          ),
                        ),
                      ),
                      child: const Icon(
                        Icons.directions_run_rounded,
                        color: Colors.white,
                        size: 25,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _RaceCountdownRow(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTheme.crimsonPrimary),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegistrationStatusCard() {
    final hasRole = _currentUser?.role != null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: hasRole
                  ? AppTheme.successGreen.withValues(alpha: 0.12)
                  : AppTheme.stupaGoldLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              hasRole ? Icons.verified_rounded : Icons.how_to_reg_rounded,
              color: hasRole ? AppTheme.successGreen : AppTheme.stupaGoldDark,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasRole ? 'Entry Active' : 'Get Your Race Bib',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasRole
                      ? 'Bib, splits & pass ready'
                      : 'Runner, volunteer, team or partner',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slateMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: _openDashboardOrRegister,
            icon: Icon(
              hasRole ? Icons.dashboard_rounded : Icons.arrow_forward_rounded,
              size: 16,
            ),
            label: Text(
              hasRole ? 'Hub' : 'Join',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTourismPromoCard() {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const TourismMarketplaceScreen()),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.hotel_rounded,
                color: Color(0xFF1D4ED8),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Stays & Travel Packages',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Hotels, shuttles & tours in Rajgir',
                    style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 15,
              color: AppTheme.slateMuted,
            ),
          ],
        ),
      ),
    );
  }

  Color _accentForDistance(String distance) {
    if (distance.contains('35')) return const Color(0xFF991B1B);
    if (distance.contains('21')) return AppTheme.crimsonPrimary;
    if (distance.contains('10')) return const Color(0xFF0F766E);
    if (distance.contains('5')) return const Color(0xFF1D4ED8);
    return AppTheme.stupaGoldDark;
  }

  IconData _perkIcon(String perk) {
    final lower = perk.toLowerCase();
    if (lower.contains('medal')) return Icons.military_tech_rounded;
    if (lower.contains('shirt') ||
        lower.contains('tee') ||
        lower.contains('kit')) {
      return Icons.checkroom_rounded;
    }
    if (lower.contains('chip') ||
        lower.contains('rfid') ||
        lower.contains('time')) {
      return Icons.timer_rounded;
    }
    if (lower.contains('breakfast') ||
        lower.contains('food') ||
        lower.contains('refresh')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('hydra') || lower.contains('water')) {
      return Icons.water_drop_rounded;
    }
    if (lower.contains('cert')) return Icons.workspace_premium_rounded;
    return Icons.star_rounded;
  }

  Widget _buildRaceCategoryCard(RaceCategory cat) {
    final accent = _accentForDistance(cat.distance);
    final unavailable = cat.isClosed || cat.isNotYetOpen || cat.isSoldOut;
    final badgeText = cat.isClosed
        ? 'Closed'
        : cat.isNotYetOpen
        ? 'Soon'
        : cat.isSoldOut
        ? 'Sold Out'
        : cat.isTimed
        ? (cat.distance.contains('21') ? 'Popular' : 'Timed')
        : 'Fun Run';

    final ctaText = unavailable ? 'Pick Later' : 'Register';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 7,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(18),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (cat.imageUrl != null && cat.imageUrl!.isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          cat.imageUrl!,
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            cat.distance,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            cat.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: unavailable
                                ? AppTheme.inputFill
                                : AppTheme.crimsonSoft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: unavailable
                                  ? AppTheme.slateMuted
                                  : AppTheme.crimsonPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 4-item visual icon stat strip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.baseCanvas,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _miniStat(
                              Icons.wb_sunny_outlined,
                              cat.formattedStartTime,
                            ),
                          ),
                          Expanded(
                            child: _miniStat(
                              Icons.hourglass_bottom_rounded,
                              cat.formattedCutoff,
                            ),
                          ),
                          Expanded(
                            child: _miniStat(
                              Icons.person_outline_rounded,
                              '${cat.minAge}+',
                            ),
                          ),
                          Expanded(
                            child: _miniStat(
                              Icons.currency_rupee_rounded,
                              '${cat.fee}',
                              bold: true,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if ((cat.terrain != null && cat.terrain!.isNotEmpty) ||
                        cat.perks.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (cat.terrain != null && cat.terrain!.isNotEmpty)
                            _visualChip(
                              Icons.terrain_rounded,
                              cat.terrain!,
                              accent: AppTheme.stupaGoldDark,
                            ),
                          ...cat.perks.map((p) => _visualChip(_perkIcon(p), p)),
                        ],
                      ),
                    ],

                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => _handleCategoryAction(cat),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: unavailable
                              ? AppTheme.stupaGoldDark
                              : accent,
                          side: BorderSide(
                            color: unavailable
                                ? AppTheme.stupaGoldBorder
                                : accent.withValues(alpha: 0.35),
                          ),
                          backgroundColor: unavailable
                              ? AppTheme.stupaGoldLight.withValues(alpha: 0.45)
                              : accent.withValues(alpha: 0.06),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              ctaText,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.arrow_forward_rounded, size: 15),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(IconData icon, String value, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AppTheme.stupaGoldDark),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              color: AppTheme.obsidianHeadings,
            ),
          ),
        ),
      ],
    );
  }

  Widget _visualChip(IconData icon, String label, {Color? accent}) {
    final c = accent ?? AppTheme.slateMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: c),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.charcoalBody,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRaceWeekTimeline() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          _timelineRow(
            day: '19',
            month: 'NOV',
            color: AppTheme.stupaGoldDark,
            icon: Icons.badge_outlined,
            title: 'Expo & Bib Pickup',
            time: '10 AM – 8 PM',
            place: 'Kund Ground',
            showLine: true,
          ),
          _timelineRow(
            day: '20',
            month: 'NOV',
            color: AppTheme.stupaGoldDark,
            icon: Icons.badge_outlined,
            title: 'Expo & Bib Pickup',
            time: '10 AM – 6 PM',
            place: 'Kund Ground',
            showLine: true,
          ),
          _timelineRow(
            day: '21',
            month: 'NOV',
            color: AppTheme.crimsonPrimary,
            icon: Icons.flag_rounded,
            title: 'Race Day Flag-Off',
            time: '5:00 AM',
            place: 'Shanti Stupa',
            showLine: false,
          ),
        ],
      ),
    );
  }

  Widget _timelineRow({
    required String day,
    required String month,
    required Color color,
    required IconData icon,
    required String title,
    required String time,
    required String place,
    required bool showLine,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 44,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    day,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: color,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    month,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
            if (showLine)
              Container(width: 2, height: 22, color: AppTheme.borderLight),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 15, color: color),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _visualChip(Icons.access_time_rounded, time),
                    _visualChip(Icons.location_on_outlined, place),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementsSection() {
    return SizedBox(
      height: 126,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _announcementTile(
            icon: Icons.confirmation_number_outlined,
            tag: 'THIS WEEK',
            color: AppTheme.crimsonPrimary,
            title: 'Early-Bird Open',
            subtitle: 'Pick distance & claim bib',
          ),
          _announcementTile(
            icon: Icons.groups_rounded,
            tag: 'NEXT WEEK',
            color: AppTheme.stupaGoldDark,
            title: 'Weekend Long Runs',
            subtitle: 'Local club group sessions',
          ),
          _announcementTile(
            icon: Icons.badge_outlined,
            tag: 'EXPO',
            color: const Color(0xFF1D4ED8),
            title: 'Bring ID & QR Pass',
            subtitle: 'Collect kit before race day',
          ),
        ],
      ),
    );
  }

  Widget _announcementTile({
    required IconData icon,
    required String tag,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: 196,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomCtaCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.auto_awesome_rounded,
                color: AppTheme.crimsonPrimary,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Run 2,500 Years of History',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _openDashboardOrRegister,
                  icon: const Icon(Icons.directions_run_rounded, size: 17),
                  label: const Text(
                    'Register',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.crimsonPrimary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.onSelectTab?.call(1),
                  icon: const Icon(Icons.fitness_center_rounded, size: 17),
                  label: const Text(
                    'Training',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RaceCountdownRow extends StatefulWidget {
  const _RaceCountdownRow();

  @override
  State<_RaceCountdownRow> createState() => _RaceCountdownRowState();
}

class _RaceCountdownRowState extends State<_RaceCountdownRow> {
  static final DateTime _raceStartUtc = DateTime.utc(2027, 11, 20, 23, 30);
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _compute();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _remaining = _compute());
    });
  }

  Duration _compute() {
    final diff = _raceStartUtc.difference(DateTime.now().toUtc());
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
    final mins = _remaining.inMinutes % 60;
    final secs = _remaining.inSeconds % 60;

    return Row(
      children: [
        Expanded(child: _tile(days.toString(), 'DAYS', highlight: true)),
        const SizedBox(width: 8),
        Expanded(child: _tile(hours.toString().padLeft(2, '0'), 'HRS')),
        const SizedBox(width: 8),
        Expanded(child: _tile(mins.toString().padLeft(2, '0'), 'MIN')),
        const SizedBox(width: 8),
        Expanded(child: _tile(secs.toString().padLeft(2, '0'), 'SEC')),
      ],
    );
  }

  Widget _tile(String value, String label, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: highlight
            ? AppTheme.crimsonPrimary
            : Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlight
              ? AppTheme.crimsonPrimary
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: highlight
                  ? Colors.white.withValues(alpha: 0.9)
                  : const Color(0xFFCBD5E1),
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}
