import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show Json;
import '../../core/utils/vendors.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/labeled_dropdown.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/role_end_drawer.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../profile/profile_hub_screen.dart';
import '../support/support_tickets_screen.dart';
import 'bulk_runner_upload_sheet.dart';
import 'business_profile_screen.dart';
import 'partner_role_modules.dart';
import 'portal_parts.dart';
import 'sponsor_deal_section.dart';
import 'vendor_products_section.dart';
import 'portal_profile_screen.dart';
import '../../widgets/portal_overview_widgets.dart';
import '../../widgets/modern_kit.dart';
import '../communities/communities_screen.dart';
import '../volunteer/volunteer_desk_screen.dart';

const _groupRoles = {
  ApiRole.TEAM_CAPTAIN,
  ApiRole.CORPORATE_MANAGER,
  ApiRole.SCHOOL_COORDINATOR,
};
const _partnerRoles = {
  ApiRole.SPONSOR,
  ApiRole.VENDOR,
  ApiRole.TOURISM_PARTNER,
};

/// The pages of each portal: the website's path and the tab's label.
const _sections = {
  ApiRole.TEAM_CAPTAIN: {'overview': 'Overview', 'roster': 'Roster'},
  ApiRole.CORPORATE_MANAGER: {
    'overview': 'Overview',
    'roster': 'Roster',
    'billing': 'GST and billing',
  },
  ApiRole.SCHOOL_COORDINATOR: {
    'overview': 'Overview',
    'roster': 'Roster',
    'compliance': 'Consent',
  },
  ApiRole.SPONSOR: {
    'overview': 'Overview',
    'deal': 'Deal',
    'payments': 'Payments',
    'deliverables': 'Offers and giveaways',
  },
  ApiRole.VENDOR: {
    'overview': 'Overview',
    'products': 'Products',
    'stall': 'Stall',
    'payments': 'Payments',
    'compliance': 'Food safety',
  },
  ApiRole.TOURISM_PARTNER: {
    'overview': 'Overview',
    'packages': 'Packages',
    'bookings': 'Bookings',
    'payments': 'Payments',
    'reviews': 'Reviews',
  },
};

bool isGroupOrPartnerRole(ApiRole? role) =>
    _groupRoles.contains(role) || _partnerRoles.contains(role);

/// Dashboard for group managers (GET groups/dashboard) and partners (GET partners/dashboard).
/// Includes single and bulk (CSV / Excel) runner registration.
class GroupPartnerDashboardScreen extends StatefulWidget {
  /// The page to open, named as in the website's address (`/dashboard/vendor/payments` is
  /// `payments`). Unknown names open the overview.
  final String initialSection;
  const GroupPartnerDashboardScreen({
    super.key,
    this.initialSection = 'overview',
  });

  @override
  State<GroupPartnerDashboardScreen> createState() =>
      _GroupPartnerDashboardScreenState();
}

class _GroupPartnerDashboardScreenState
    extends State<GroupPartnerDashboardScreen>
    with TickerProviderStateMixin {
  final _api = ApiClient();
  final _scroll = ScrollController();
  bool _loading = true;
  String? _error;
  ApiUser? _user;
  Json? _data;
  int _version = 0;
  String _query = '';
  TabController? _tabs;
  Map<String, String> _pages = const {'overview': 'Overview'};

  ApiRole? get _role => _user?.role;
  bool get _isGroup => _groupRoles.contains(_role);
  String get _section => _pages.keys.elementAt(_tabs?.index ?? 0);
  Json get _profile =>
      (_data?['profile'] as Map?)?.cast<String, dynamic>() ?? const {};
  Json get _quota =>
      (_data?['quota'] as Map?)?.cast<String, dynamic>() ?? const {};
  Json get _identity =>
      (_data?['identity'] as Map?)?.cast<String, dynamic>() ?? const {};
  List<Json> get _runners => rowsOf(_data?['runners']);
  int get _used => intOf(_quota['used']);
  int get _max => intOf(_quota['maxRunnerQuota'], 50);
  int get _left => intOf(_quota['remaining'], math.max(0, _max - _used));
  String get _appeal => '${_quota['appealStatus'] ?? 'NONE'}';

  /// Companies and schools can add runners only after approval; teams start straight away.
  bool get _canAdd =>
      _user?.status == AccountStatus.ACTIVE || _role == ApiRole.TEAM_CAPTAIN;

  String get _orgName => filled(
    _profile['teamName'] ??
        _profile['companyName'] ??
        _profile['schoolName'] ??
        _profile['brandName'] ??
        _profile['businessName'],
    'Your organisation',
  );

  String get _memberLabel => switch (_role) {
    ApiRole.CORPORATE_MANAGER => 'Employee',
    ApiRole.SCHOOL_COORDINATOR => 'Student',
    _ => 'Club runner',
  };

  String get _defaultRelation => switch (_role) {
    ApiRole.CORPORATE_MANAGER => 'Colleague / Family',
    ApiRole.SCHOOL_COORDINATOR => 'Parent / Guardian',
    _ => 'Teammate / Family',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final user = await _api.getMe();
      final pages = _sections[user.role];
      final data = _groupRoles.contains(user.role)
          ? await _api.getGroupDashboard()
          : _partnerRoles.contains(user.role)
          ? await _api.getPartnerDashboard()
          : null;
      if (!mounted) return;
      setState(() {
        _user = user;
        _error = data == null
            ? 'This dashboard is for teams, companies, schools and partners.'
            : null;
        _data = data;
        _version++;
        if (pages != null && pages != _pages) _setPages(pages);
      });
    } catch (e) {
      if (!mounted) return;
      if (_data != null) {
        showSnack(context, errorText(e), error: true);
      } else {
        setState(
          () => _error = errorText(
            e,
            'Could not load your dashboard. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setPages(Map<String, String> pages) {
    // The website has the marketplace and the vendor's own stall on two pages.
    final wanted = widget.initialSection == 'stalls'
        ? 'stall'
        : widget.initialSection;
    final first = pages.keys.toList().indexOf(wanted);
    _pages = pages;
    _tabs?.dispose();
    _tabs =
        TabController(
          length: pages.length,
          initialIndex: first < 0 ? 0 : first,
          vsync: this,
        )..addListener(() {
          if (!mounted) return;
          setState(() {});
          if (_scroll.hasClients) _scroll.jumpTo(0);
        });
  }

  void _open(String section) {
    final i = _pages.keys.toList().indexOf(section);
    if (i >= 0) _tabs?.animateTo(i);
  }

  void _support() => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => SupportTicketsScreen(userRole: _role)),
  );

  Future<void> _editProfile() async {
    final role = _role;
    if (role == null) return;
    if (BusinessProfileScreen.supports(role)) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BusinessProfileScreen(role: role)),
      );
      if (mounted) await _load();
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PortalProfileScreen(
          role: role.name,
          identity: _identity,
          profile: _profile,
        ),
      ),
    );
    if (saved != true || !mounted) return;
    showSnack(context, 'Profile saved.');
    await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    endDrawer: RoleEndDrawer(
      role: _role,
      activeSection: _tabs == null ? 'overview' : _section,
      onSelectSection: _open,
    ),
    appBar: AppBar(
      title: Text(switch (_role) {
        ApiRole.TEAM_CAPTAIN => 'My Club',
        ApiRole.CORPORATE_MANAGER => 'Company Portal',
        ApiRole.SCHOOL_COORDINATOR => 'School Portal',
        ApiRole.SPONSOR => 'Sponsor Portal',
        ApiRole.VENDOR => 'My Stall',
        ApiRole.TOURISM_PARTNER => 'My Property',
        _ => 'Portal',
      }),
      actions: [
        const NotificationsBellButton(),
        IconButton(
          tooltip: 'Help and support',
          icon: const Icon(Icons.support_agent_rounded),
          onPressed: _support,
        ),
        const RoleDrawerButton(),
        const SizedBox(width: 4),
      ],
      bottom: _tabs == null || _error != null
          ? null
          : TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [for (final label in _pages.values) Tab(text: label)],
            ),
    ),
    floatingActionButton:
        _isGroup &&
            _error == null &&
            _left > 0 &&
            _canAdd &&
            const {'overview', 'roster'}.contains(_section)
        ? FloatingActionButton.extended(
            onPressed: _openAddOptions,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: Text('Add ${_memberLabel.toLowerCase()}'),
          )
        : null,
    body: _loading
        ? const SkeletonList()
        : RefreshIndicator(
            onRefresh: _load,
            child: SingleChildScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _error != null
                    ? [ErrorState(message: _error!, onRetry: _load)]
                    : [
                        if (_section == 'overview') ...[
                          _headerCard(),
                          const SizedBox(height: 16),
                        ],
                        if (_section == 'overview' &&
                            !_isGroup &&
                            _role != null)
                          PartnerOverview(
                            key: ValueKey('po$_version'),
                            role: _role!,
                            profile: _profile,
                            accountStatus: '${_identity['status'] ?? ''}',
                          ),
                        if (_isGroup) ..._groupSection() else _partnerSection(),
                        if (_section == 'overview') ...[
                          const GroupLabel('Shortcuts'),
                          ShortcutGrid(
                            padding: EdgeInsets.zero,
                            tiles: [
                              for (final (i, (icon, title, _, onTap))
                                  in _quickActions().indexed)
                                ShortcutTile(
                                  icon: icon,
                                  label: title,
                                  color: [
                                    AppTheme.crimsonPrimary,
                                    const Color(0xFF1D4ED8),
                                    AppTheme.stupaGold,
                                    AppTheme.successGreen,
                                    const Color(0xFF7C3AED),
                                    const Color(0xFF0F766E),
                                  ][i % 6],
                                  onTap: onTap,
                                ),
                            ],
                          ),
                          const GroupLabel('Account'),
                          GroupCard(
                            margin: EdgeInsets.zero,
                            children: [
                              NavRow(
                                icon: Icons.business_outlined,
                                color: AppTheme.crimsonPrimary,
                                title: 'Organisation profile',
                                subtitle: 'Name, contact and details',
                                onTap: _editProfile,
                              ),
                              NavRow(
                                icon: Icons.manage_accounts_outlined,
                                color: const Color(0xFF1D4ED8),
                                title: 'Photo, password & account',
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ProfileHubScreen(),
                                  ),
                                ),
                              ),
                              NavRow(
                                icon: Icons.support_agent_rounded,
                                color: AppTheme.successGreen,
                                title: 'Help & support',
                                onTap: _support,
                              ),
                            ],
                          ),
                        ],
                      ],
              ),
            ),
          ),
  );

  List<(IconData, String, String, VoidCallback)> _quickActions() {
    void communities() =>
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const CommunitiesScreen()));
    final has = _pages.containsKey;
    return switch (_role) {
      ApiRole.TEAM_CAPTAIN ||
      ApiRole.CORPORATE_MANAGER ||
      ApiRole.SCHOOL_COORDINATOR => [
        (
          Icons.groups_rounded,
          _role == ApiRole.TEAM_CAPTAIN
              ? 'Manage Squad Roster'
              : _role == ApiRole.CORPORATE_MANAGER
              ? 'Employees'
              : 'Students',
          _role == ApiRole.TEAM_CAPTAIN
              ? 'Add or track runners in your club'
              : _role == ApiRole.CORPORATE_MANAGER
              ? 'Add employees manually or via Excel'
              : 'Add students manually or via Excel',
          () => _open('roster'),
        ),
        (
          Icons.forum_outlined,
          _role == ApiRole.TEAM_CAPTAIN
              ? 'Communities'
              : _role == ApiRole.CORPORATE_MANAGER
              ? 'Company Communities'
              : 'School Communities',
          _role == ApiRole.TEAM_CAPTAIN
              ? 'Coordinate runs & chats'
              : _role == ApiRole.CORPORATE_MANAGER
              ? 'Engage participating employees'
              : 'Manage student run groups',
          communities,
        ),
        if (has('billing'))
          (
            Icons.receipt_long_outlined,
            'GST & Billing',
            'Manage invoices & billing status',
            () => _open('billing'),
          ),
        if (has('compliance'))
          (
            Icons.verified_user_outlined,
            'Consent',
            'Review minor runner consents',
            () => _open('compliance'),
          ),
        (
          Icons.badge_outlined,
          _role == ApiRole.TEAM_CAPTAIN
              ? 'Club Profile'
              : _role == ApiRole.CORPORATE_MANAGER
              ? 'Corporate Profile'
              : 'School Profile',
          _role == ApiRole.TEAM_CAPTAIN
              ? 'Update club details & photo'
              : _role == ApiRole.CORPORATE_MANAGER
              ? 'Update GSTIN & contact info'
              : 'Update institution details',
          _editProfile,
        ),
        (
          Icons.support_agent_rounded,
          'Support',
          'View alerts & broadcasts',
          _support,
        ),
      ],
      ApiRole.SPONSOR => [
        (
          Icons.card_giftcard_rounded,
          'Offers & Giveaways',
          'Submit or track items for admin approval',
          () => _open('deliverables'),
        ),
        (
          Icons.badge_outlined,
          'Brand Profile',
          'Update brand details, website & photo',
          _editProfile,
        ),
        (
          Icons.support_agent_rounded,
          'Sponsor Support',
          'Reach the partnerships desk',
          _support,
        ),
      ],
      ApiRole.VENDOR => [
        (
          Icons.inventory_2_outlined,
          'Products',
          'Add products & submit for review',
          () => _open('products'),
        ),
        (
          Icons.storefront_outlined,
          'My Stall & Move-In',
          'Browse released stalls & pay online',
          () => _open('stall'),
        ),
        (
          Icons.payments_outlined,
          'Payments & Receipts',
          'Track stall payments & refunds',
          () => _open('payments'),
        ),
        (
          Icons.verified_outlined,
          'Food Safety',
          'Manage FSSAI details & document',
          () => _open('compliance'),
        ),
        (
          Icons.chat_bubble_outline_rounded,
          'Expo desk',
          'Message the expo organisers',
          () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => VolunteerDeskScreen(
                title: 'Expo desk',
                mineRole: 'VENDOR',
                emptyMessage:
                    'Write to the expo desk about your products, stall, payment or move-in.',
                load: () async =>
                    rowsOf((await _api.getVendorMessages())['messages']),
                send: _api.sendVendorMessage,
              ),
            ),
          ),
        ),
        (
          Icons.support_agent_rounded,
          'Support',
          'Check approval alerts & updates',
          _support,
        ),
      ],
      _ => [
        for (final e in _pages.entries.skip(1))
          (
            switch (e.key) {
              'packages' => Icons.hotel_outlined,
              'bookings' => Icons.event_available_outlined,
              'payments' => Icons.credit_card_outlined,
              'reviews' => Icons.star_outline_rounded,
              _ => Icons.inventory_2_outlined,
            },
            e.value,
            switch (e.key) {
              'packages' => 'Create or update stays, tours & transfers',
              'bookings' => 'Reply to requests & manage guests',
              'payments' => 'Track revenue, refunds & export CSV',
              'reviews' => 'Read guest feedback & ratings',
              _ => 'Open ${e.value.toLowerCase()}',
            },
            () => _open(e.key),
          ),
        (
          Icons.badge_outlined,
          'Property Profile',
          'Update property details & photo',
          _editProfile,
        ),
        (
          Icons.support_agent_rounded,
          'Support',
          'Reach the hospitality desk',
          _support,
        ),
      ],
    };
  }

  Widget _partnerSection() => switch (_role) {
    ApiRole.VENDOR when _section == 'products' => VendorProductsSection(
      key: ValueKey('products$_version'),
      onOpen: _open,
      onChanged: _load,
    ),
    ApiRole.SPONSOR when _section == 'deal' || _section == 'payments' =>
      SponsorDealSection(
        key: ValueKey('deal$_version$_section'),
        section: _section,
      ),
    ApiRole.SPONSOR => SponsorPortalSection(
      section: _section,
      profile: _profile,
      version: _version,
      onEdit: _editProfile,
      onSupport: _support,
      onOpen: _open,
    ),
    ApiRole.VENDOR => VendorPortalSection(
      section: _section,
      profile: _profile,
      version: _version,
      onChanged: _load,
      onEdit: _editProfile,
      onSupport: _support,
      onOpen: _open,
    ),
    _ => TourismPartnerPortalSection(
      section: _section,
      profile: _profile,
      version: _version,
      onEdit: _editProfile,
      onOpen: _open,
    ),
  };

  Widget _headerCard() {
    final status = filled(
      _profile['status'] ?? _data?['accountStatus'] ?? _user?.status.name,
      'pending',
    ).toLowerCase();
    final label = _role == ApiRole.VENDOR && vendorStatusLabels[status] != null
        ? vendorStatusLabels[status]!
        : switch (status) {
            'approved' || 'active_listing' => 'Approved',
            'active' => 'Active',
            'rejected' => 'Not approved',
            'suspended' => 'Suspended',
            _ => 'Waiting for approval',
          };
    final code = '${_profile['teamJoinCode'] ?? ''}';
    final ok = const {
      'approved',
      'active',
      'active_listing',
      'stall_allocated',
    }.contains(status);
    final bad = const {'rejected', 'suspended'}.contains(status);
    final kind = switch (_role) {
      ApiRole.TEAM_CAPTAIN => 'Running club',
      ApiRole.CORPORATE_MANAGER => 'Company',
      ApiRole.SCHOOL_COORDINATOR => 'School or college',
      ApiRole.SPONSOR => 'Sponsor',
      ApiRole.VENDOR => 'Expo vendor',
      _ => 'Tourism partner',
    };
    return HeroCard(
      gradient: _isGroup ? AppTheme.heroGradient : AppTheme.nightGradient,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StatusPill(
                    label,
                    color: ok
                        ? const Color(0xFF4ADE80)
                        : (bad
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFFBBF24)),
                    icon: ok
                        ? Icons.verified_rounded
                        : (bad ? Icons.block_rounded : Icons.schedule_rounded),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Edit profile',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.edit_outlined, size: 19),
                onPressed: _editProfile,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            kind.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w600,
              color: Color(0xFFF2C46A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _orgName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: AppTheme.displayFamily,
              fontSize: 25,
              height: 1.15,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.2,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Contact: ${_identity['fullName'] ?? ''}',
            style: const TextStyle(fontSize: 12.5, color: Color(0xB3FFFFFF)),
          ),
          if (_isGroup) ...[
            const SizedBox(height: 16),
            Container(height: 1, color: Colors.white.withValues(alpha: 0.16)),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final (v, l) in [
                  ('$_used', '${_memberLabel}s'),
                  ('$_left', 'Slots left'),
                  ('$_max', 'Quota'),
                ])
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          l,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xB3FFFFFF),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (code.isNotEmpty) ...[
            const SizedBox(height: 14),
            Material(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(40),
              child: InkWell(
                borderRadius: BorderRadius.circular(40),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: code));
                  showSnack(context, 'Copied $code');
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Join code $code',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ groups

  List<Widget> _groupSection() => switch (_section) {
    'roster' => _roster(),
    'billing' => _billing(),
    'compliance' => _consent(),
    _ => _groupOverview(),
  };

  Widget? _pendingNotice() => _canAdd
      ? null
      : const NoticeCard(
          title: 'Your organisation is waiting for approval',
          message:
              'You can add runners once the organisers approve your account.',
        );

  String get _appealLabel => switch (_appeal) {
    'NONE' => 'Standard ($_max)',
    'PENDING' => 'In review',
    'APPROVED' => 'Approved',
    'REJECTED' => 'Not approved',
    _ => _appeal,
  };

  List<Widget> _groupOverview() {
    final p = _profile;
    final text = Theme.of(context).textTheme;
    final asked = _quota['appealRequestedQuota'];
    final planned =
        p['estimatedMembers'] ?? p['estimatedPasses'] ?? p['estimatedStudents'];
    final pending = _pendingNotice();
    return [
      if (pending != null) pending,
      if (_role == ApiRole.CORPORATE_MANAGER && '${p['gstin'] ?? ''}'.isEmpty)
        NoticeCard(
          title: 'GSTIN not added yet',
          message:
              'Add your company GSTIN if you need GST-compliant tax invoices.',
          actionLabel: 'Add GSTIN',
          onAction: _editProfile,
        ),
      if (_role == ApiRole.SCHOOL_COORDINATOR &&
          p['parentalConsentAgreed'] != true)
        _consentPending(),
      QuotaUtilizationCard(
        used: _used,
        max: _max,
        memberLabel: switch (_role) {
          ApiRole.CORPORATE_MANAGER => 'Employee',
          ApiRole.SCHOOL_COORDINATOR => 'Student',
          _ => 'Club Runner',
        },
        planned: planned,
      ),
      CountGrid([
        (
          label: '${_memberLabel}s',
          value: '$_used',
          hint: '$_left slots left',
          onTap: () => _open('roster'),
        ),
        (
          label: 'Planned',
          value: '${planned ?? '-'}',
          hint: 'Given when you registered',
          onTap: null,
        ),
        if (_role == ApiRole.CORPORATE_MANAGER)
          (
            label: 'GSTIN',
            value: filled(p['gstin'], 'Not provided'),
            hint: 'For tax invoices',
            onTap: () => _open('billing'),
          )
        else
          (
            label: 'City',
            value: filled(p['city'], 'Rajgir'),
            hint: _role == ApiRole.TEAM_CAPTAIN
                ? 'Home club base'
                : 'Institution location',
            onTap: null,
          ),
        (
          label: 'Higher limit',
          value: _appealLabel,
          hint: asked == null ? 'For 50+ runners' : 'Asked for $asked',
          onTap: null,
        ),
      ]),
      const SizedBox(height: 2),
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Runner limit', style: text.titleMedium),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: _max == 0 ? 0 : (_used / _max).clamp(0.0, 1.0),
              minHeight: 8,
              color: AppTheme.crimsonPrimary,
              backgroundColor: AppTheme.borderLight,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 8),
            Text('$_used of $_max runners registered', style: text.bodySmall),
            const SizedBox(height: 12),
            if (_appeal == 'PENDING')
              const Text('The organisers are looking at your request.')
            else
              OutlinedButton(
                onPressed: _openAppeal,
                child: const Text('Ask for a higher limit'),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      FactsCard(
        title: switch (_role) {
          ApiRole.CORPORATE_MANAGER => 'Company details',
          ApiRole.SCHOOL_COORDINATOR => 'Institution details',
          _ => 'Club details',
        },
        rows: switch (_role) {
          ApiRole.CORPORATE_MANAGER => [
            ('Company', p['companyName']),
            ('Email domain', p['officialEmailDomain']),
            ('Your designation', p['designation']),
            ('CSR focus', filled(p['csrFocus'], 'Employee wellness')),
          ],
          ApiRole.SCHOOL_COORDINATOR => [
            ('Institution', p['schoolName']),
            ('Board or university', p['boardAffiliation']),
            ('Teacher in charge', p['teacherInCharge']),
            ('Designation', p['teacherDesignation']),
          ],
          _ => [
            ('Club', p['teamName']),
            ('Affiliation', filled(p['clubAffiliation'], 'Independent')),
            ('Estimated members', p['estimatedMembers']),
            ('Notes', p['notes']),
          ],
        },
        actionLabel: 'Edit profile',
        onAction: _editProfile,
      ),
    ];
  }

  List<Widget> _billing() => [
    const TabIntro(
      'GST & billing',
      subtitle: 'Used on your company tax invoices.',
    ),
    FactsCard(
      title: 'Registered billing information',
      subtitle: 'Used for corporate tax invoices.',
      rows: [
        ('Legal company name', _profile['companyName']),
        ('GSTIN', filled(_profile['gstin'], 'Not provided yet')),
        (
          'Billing address',
          filled(_profile['billingAddress'], 'Not provided yet'),
        ),
        ('Registered employees', '$_used runners'),
        ('Approved limit', '$_max runners'),
      ],
      actionLabel: 'Update GST and billing',
      onAction: _editProfile,
    ),
  ];

  Widget _consentPending() => const NoticeCard(
    title: 'Parental consent pending',
    message: 'The consent declaration for student runners is not confirmed yet. Contact support before race day.',
  );

  List<Widget> _consent() {
    final p = _profile;
    final agreed = p['parentalConsentAgreed'] == true;
    return [
      const TabIntro(
        'Consent',
        subtitle: 'Guardian consent for student runners.',
      ),
      if (agreed)
        NoticeCard(
          tone: NoticeTone.success,
          title: 'Consent declaration on file',
          message:
              'Guardian and institutional consent is declared for ${filled(p['schoolName'], 'your school')}.',
        )
      else
        _consentPending(),
      FactsCard(
        title: 'Compliance record',
        rows: [
          ('Institution', p['schoolName']),
          ('Teacher in charge', p['teacherInCharge']),
          ('Designation', p['teacherDesignation']),
          ('Parental consent', agreed ? 'Yes, confirmed' : 'Pending'),
          ('Student runners', '$_used of $_max'),
        ],
        actionLabel: 'Edit teacher details',
        onAction: _editProfile,
      ),
    ];
  }

  List<Widget> _roster() {
    final pending = _pendingNotice();
    final member = _memberLabel.toLowerCase();
    return [
      if (pending != null) pending,
      if (_left <= 0)
        NoticeCard(
          title: 'You have reached your limit of $_max runners',
          message: _appeal == 'PENDING'
              ? 'Your request for a higher limit is in review.'
              : 'Ask the organisers for a higher limit to add more.',
          actionLabel: _appeal == 'PENDING' ? null : 'Ask for a higher limit',
          onAction: _openAppeal,
        ),
      TabIntro(
        '${_memberLabel}s',
        subtitle: '$_used of $_max registered · $_left slots left',
      ),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          value: _max == 0 ? 0 : (_used / _max).clamp(0, 1).toDouble(),
          minHeight: 6,
        ),
      ),
      const SizedBox(height: 14),
      if (_runners.length > 4)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search name, email, phone or bib',
              prefixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(40),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(40),
                borderSide: BorderSide(color: AppTheme.borderLight),
              ),
            ),
          ),
        ),
      if (_runners.isEmpty)
        EmptyState(
          icon: Icons.directions_run_rounded,
          title: 'No ${member}s yet',
          message: 'Add one $member at a time, or upload a CSV or Excel file.',
        ),
      for (final r in _runners.where(
        (r) =>
            _query.isEmpty ||
            [
              r['fullName'],
              r['email'],
              r['phone'],
              r['bibNumber'],
              r['bibName'],
            ].any((v) => '${v ?? ''}'.toLowerCase().contains(_query)),
      ))
        _RunnerCard(
          key: ValueKey(r['userId']),
          runner: r,
          onEdit: () => _openRunner(r),
          onDelete: () => _deleteRunner(r),
        ),
    ];
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    if (await runWithSnack(context, action, success: success) && mounted) {
      await _load();
    }
  }

  Future<void> _openAppeal() async {
    final least = math.max(51, _max + 1);
    final appeal = await showAppSheet<({int quota, String reason})>(
      context,
      title: 'Ask for a higher limit',
      builder: (_) => _AppealForm(least: least),
    );
    if (appeal == null || !mounted) return;
    await _run(
      () => _api.submitQuotaAppeal(
        requestedQuota: appeal.quota,
        reason: appeal.reason,
      ),
      'Sent to the organisers.',
    );
  }

  Future<void> _openAddOptions() async {
    final bulk = await showAppSheet<bool>(
      context,
      title: 'Add ${_memberLabel.toLowerCase()}s',
      builder: (ctx) => Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_add_alt_1_rounded),
            title: const Text('One at a time'),
            subtitle: const Text('Fill in a form'),
            onTap: () => Navigator.pop(ctx, false),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.upload_file_rounded),
            title: const Text('Upload CSV or Excel'),
            subtitle: const Text('Many at once from a .csv or .xlsx file'),
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (bulk == null || !mounted) return;
    if (!bulk) return _openRunner();
    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BulkRunnerUploadSheet(
        memberLabel: _memberLabel,
        defaultRelation: _defaultRelation,
        defaultCity: filled(_profile['city'], 'Rajgir'),
      ),
    );
    if (added == null || !mounted) return;
    showSnack(
      context,
      '$added runner${added == 1 ? '' : 's'} registered with their own login.',
    );
    await _load();
  }

  Future<void> _openRunner([Json? runner]) async {
    final id = '${runner?['userId'] ?? ''}';
    final payload = await showModalBottomSheet<Json>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => _AddRunnerSheet(
        existingRunner: runner,
        defaultCity: filled(_profile['city'], 'Rajgir'),
        defaultRelation: _defaultRelation,
        memberLabel: _memberLabel,
      ),
    );
    if (payload == null || !mounted) return;
    runner == null
        ? await _run(() => _api.addManagedRunner(payload), 'Runner added.')
        : await _run(
            () => _api.updateManagedRunner(id, payload),
            'Runner updated.',
          );
  }

  Future<void> _deleteRunner(Json runner) async {
    if (!await confirmDialog(
      context,
      title: 'Remove ${runner['fullName'] ?? 'this runner'}?',
      message:
          'Their login and entry ${runner['registrationNumber'] ?? ''} are deleted. Entries with a payment on record can only be removed by the organisers.',
      confirm: 'Remove',
    )) {
      return;
    }
    if (!mounted) return;
    await _run(
      () => _api.deleteManagedRunner('${runner['userId']}'),
      'Runner removed.',
    );
  }
}

/// One roster entry. The first password stays hidden until it is asked for.
class _RunnerCard extends StatefulWidget {
  final Json runner;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _RunnerCard({
    super.key,
    required this.runner,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_RunnerCard> createState() => _RunnerCardState();
}

class _RunnerCardState extends State<_RunnerCard> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final r = widget.runner;
    final text = Theme.of(context).textTheme;
    final password = r['passwordChangedAt'] == null
        ? '${r['initialTempPassword'] ?? ''}'
        : '';
    final bib = '${r['bibNumber'] ?? ''}';
    // The server refuses to delete an entry once the bib or kit is out.
    final locked = bib.isNotEmpty || r['kitCollectedAt'] != null;
    final paid = '${r['paymentStatus'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 4),
                  Text('${r['fullName'] ?? ''}', style: text.titleMedium),
                  Text(
                    [
                      '${r['distance'] ?? ''}',
                      '${r['registrationNumber'] ?? ''}',
                      if (r['ageOnRaceDay'] is num)
                        '${r['ageOnRaceDay']} years on race day',
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  FactRows([
                    ('Email', r['email']),
                    ('Mobile', r['phone']),
                    ('Bib', bib.isEmpty ? 'Not allotted yet' : bib),
                    ('Name on bib', r['bibName']),
                    ('T-shirt', r['tshirtSize']),
                    (
                      'Entry',
                      switch (paid) {
                        '' => '',
                        'CONFIRMED' => 'Confirmed',
                        _ =>
                          '${paid[0]}${paid.substring(1).toLowerCase().replaceAll('_', ' ')}',
                      },
                    ),
                    (
                      'Added by',
                      switch (r['registrationSource']) {
                        'SELF_REGISTERED' => 'The runner',
                        'SCHOOL_REGISTERED' => 'School',
                        'CORPORATE_REGISTERED' => 'Company',
                        'TEAM_REGISTERED' => 'Team',
                        _ => '',
                      },
                    ),
                  ]),
                  if (password.isEmpty)
                    Text(
                      'The runner has set their own password.',
                      style: text.bodySmall,
                    )
                  else ...[
                    const SizedBox(height: 4),
                    Text(
                      'First password: ${_show ? password : '••••••••'}',
                      style: text.titleSmall,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () => setState(() => _show = !_show),
                          child: Text(_show ? 'Hide' : 'Show'),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: password));
                            showSnack(
                              context,
                              'Password copied. Share it privately with the runner.',
                            );
                          },
                          child: const Text('Copy'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Edit or remove',
              icon: Icon(
                Icons.more_vert_rounded,
                size: 20,
                color: AppTheme.slateMuted,
              ),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(value: widget.onEdit, child: const Text('Edit')),
                PopupMenuItem(
                  value: widget.onDelete,
                  enabled: !locked,
                  child: Text(
                    locked ? 'Cannot remove: bib or kit issued' : 'Remove',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AppealForm extends StatefulWidget {
  final int least;
  const _AppealForm({required this.least});

  @override
  State<_AppealForm> createState() => _AppealFormState();
}

class _AppealFormState extends State<_AppealForm> {
  final _form = GlobalKey<FormState>();
  late final _quota = TextEditingController(
    text: '${math.min(5000, math.max(100, widget.least + 49))}',
  );
  final _reason = TextEditingController();

  @override
  void dispose() {
    _quota.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        TextFormField(
          controller: _quota,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Total runners you need',
          ),
          validator: (v) {
            final n = int.tryParse((v ?? '').trim());
            return n == null || n < widget.least || n > 5000
                ? 'Enter ${widget.least} to 5000'
                : null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _reason,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Why do you need more places?',
            alignLabelWithHint: true,
          ),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Fill this in' : null,
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, (
              quota: int.parse(_quota.text.trim()),
              reason: _reason.text.trim(),
            ));
          },
          child: const Text('Send request'),
        ),
      ],
    ),
  );
}

/// Single managed-runner form (POST groups/runners or PATCH groups/runners/:runnerUserId).
/// Add / edit a managed runner (backend AddManagedRunnerDto / UpdateManagedRunnerDto), same fields as the
/// website roster form: the runner gets their own login with the email and initial password set here.
class _AddRunnerSheet extends StatefulWidget {
  final Map<String, dynamic>? existingRunner;
  final String defaultCity;
  final String defaultRelation;
  final String memberLabel;
  const _AddRunnerSheet({
    this.existingRunner,
    this.defaultCity = 'Rajgir',
    this.defaultRelation = 'Teammate / Family',
    this.memberLabel = 'Runner',
  });

  @override
  State<_AddRunnerSheet> createState() => _AddRunnerSheetState();
}

class _AddRunnerSheetState extends State<_AddRunnerSheet> {
  static const _sizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];
  static const _bloods = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _dob = TextEditingController();
  final _bib = TextEditingController();
  final _est = TextEditingController();
  final _emName = TextEditingController();
  final _emRel = TextEditingController();
  final _emPhone = TextEditingController();
  final _medical = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();
  List<RaceCategory> _categories = RaceCategoryCatalog.current
      .where((c) => !c.isClosed && !c.isSoldOut)
      .toList();
  late String _distance = _categories.isEmpty
      ? RaceCategoryCatalog.current.first.distance
      : _categories.first.distance;
  String _gender = 'Male';

  /// Empty until someone chooses: a guessed blood group is dangerous.
  String _blood = '';
  bool _bloodMissing = false;
  String _tshirt = 'M';
  bool _showPwd = true;
  String _suggested = '';

  bool get _isEditing => widget.existingRunner != null;

  /// The race can no longer change once the bib or kit is out (server rule).
  bool get _raceLocked =>
      '${widget.existingRunner?['bibNumber'] ?? ''}'.isNotEmpty ||
      widget.existingRunner?['kitCollectedAt'] != null;

  RaceCategory? get _race => [
    ..._categories,
    ...RaceCategoryCatalog.current,
  ].where((c) => c.distance == _distance).firstOrNull;
  bool get _timed => _race?.isTimed ?? true;

  /// The bib shows the first name until another name is typed.
  void _suggestBib(String first) {
    final now = first.trim().toUpperCase();
    final next = now.substring(0, math.min(20, now.length));
    if (_bib.text.isEmpty || _bib.text == _suggested) _bib.text = next;
    _suggested = next;
  }

  @override
  void initState() {
    super.initState();
    _emRel.text = widget.defaultRelation;
    _city.text = widget.defaultCity;
    _state.text = 'Bihar';
    _pin.text = '803116';
    _loadLiveCategories();
    final r = widget.existingRunner;
    if (r != null) {
      String g(String k) => (r[k] ?? '').toString();
      _first.text = g('firstName');
      _last.text = g('lastName');
      _email.text = g('email');
      _phone.text = g('phone');
      final dobRaw = g('dateOfBirth');
      _dob.text = dobRaw.length >= 10 ? dobRaw.substring(0, 10) : dobRaw;
      _bib.text = g('bibName');
      _est.text = g('estimatedFinishTime');
      _emName.text = g('emergencyName');
      if (g('emergencyRelation').isNotEmpty) {
        _emRel.text = g('emergencyRelation');
      }
      _emPhone.text = g('emergencyPhone');
      _medical.text = g('medicalNotes');
      if (g('city').isNotEmpty) _city.text = g('city');
      if (g('state').isNotEmpty) _state.text = g('state');
      if (g('pincode').isNotEmpty) _pin.text = g('pincode');
      if (g('distance').isNotEmpty) _distance = g('distance');
      if (const ['Male', 'Female', 'Other'].contains(g('gender'))) {
        _gender = g('gender');
      }
      _blood = g('bloodGroup');
      if (_sizes.contains(g('tshirtSize'))) _tshirt = g('tshirtSize');
    } else {
      _password.text = _generatePassword();
    }
  }

  static String _generatePassword() {
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ',
        lower = 'abcdefghijkmnopqrstuvwxyz',
        digits = '23456789',
        symbols = '@#\$!';
    final r = math.Random.secure();
    String pick(String p) => p[r.nextInt(p.length)];
    final chars = [
      pick(upper),
      pick(lower),
      pick(digits),
      pick(symbols),
      pick(upper),
      pick(lower),
      pick(digits),
      pick(lower),
      pick(digits),
      pick(upper),
    ]..shuffle(r);
    return chars.join();
  }

  Future<void> _loadLiveCategories() async {
    try {
      final live = (await ApiClient().getPublicEvents())
          .where((c) => !c.isClosed && !c.isSoldOut && !c.isNotYetOpen)
          .toList();
      if (mounted && live.isNotEmpty) {
        setState(() {
          _categories = live;
          // A runner being edited keeps their race, even when it is closed now.
          if (!_isEditing && !_categories.any((c) => c.distance == _distance)) {
            _distance = _categories.first.distance;
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [
      _first,
      _last,
      _email,
      _phone,
      _password,
      _dob,
      _bib,
      _est,
      _emName,
      _emRel,
      _emPhone,
      _medical,
      _city,
      _state,
      _pin,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;
  String? _mobile(String? v) =>
      RegExp(r'^\d{10}$').hasMatch((v ?? '').trim()) ? null : '10 digits';

  Widget _drop(
    String label,
    String value,
    List<String> items,
    ValueChanged<String> onChanged,
  ) => LabeledDropdown(
    label: label,
    value: value,
    items: items,
    onChanged: (v) => setState(() => onChanged(v)),
  );

  String _raceLabel(String distance) {
    final race = [
      ..._categories,
      ...RaceCategoryCatalog.current,
    ].where((c) => c.distance == distance).firstOrNull;
    return race == null || race.title.isEmpty
        ? distance
        : '$distance, ${race.title}';
  }

  Widget _two(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 10),
      Expanded(child: b),
    ],
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final distances = {
      ..._categories.map((c) => c.distance),
      _distance,
    }.toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEditing
                    ? 'Edit ${widget.memberLabel}'
                    : 'Add ${widget.memberLabel}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _isEditing ? 'Update the runner\'s race and contact details.' : 'They get an individual runner login, bib number and QR pass. Share the email and initial password with them.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.slateMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              _two(
                CustomTextField(
                  controller: _first,
                  label: 'First Name *',
                  maxLength: 64,
                  validator: _req,
                  onChanged: _isEditing ? null : _suggestBib,
                ),
                CustomTextField(
                  controller: _last,
                  label: 'Last Name *',
                  maxLength: 64,
                  validator: _req,
                ),
              ),
              gap,
              if (!_isEditing) ...[
                CustomTextField(
                  controller: _email,
                  label: 'Email (for runner login) *',
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) =>
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch((v ?? '').trim())
                      ? null
                      : 'Enter a valid email',
                ),
                gap,
              ],
              CustomTextField(
                controller: _phone,
                label: 'Mobile (10 digits) *',
                keyboardType: TextInputType.phone,
                maxLength: 10,
                validator: _mobile,
              ),
              gap,
              if (!_isEditing) ...[
                CustomTextField(
                  controller: _password,
                  label: 'Initial Login Password (min 8 chars) *',
                  obscureText: !_showPwd,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _showPwd ? 'Hide' : 'Show',
                        icon: Icon(
                          _showPwd
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _showPwd = !_showPwd),
                      ),
                      IconButton(
                        tooltip: 'Auto-generate',
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 20),
                        onPressed: () => setState(
                          () => _password.text = _generatePassword(),
                        ),
                      ),
                    ],
                  ),
                  validator: (v) => (v ?? '').trim().length < 8
                      ? 'Minimum 8 characters'
                      : null,
                ),
                gap,
              ],
              if (_raceLocked)
                Text(
                  'Race: $_distance. It cannot change after the bib or kit is issued.',
                )
              else
                LabeledDropdown(
                  label: 'Race Category *',
                  value: _raceLabel(_distance),
                  items: [for (final d in distances) _raceLabel(d)],
                  onChanged: (v) => setState(
                    () => _distance = distances.firstWhere(
                      (d) => _raceLabel(d) == v,
                    ),
                  ),
                ),
              gap,
              CustomTextField(
                controller: _dob,
                label: 'Date of Birth *',
                readOnly: true,
                validator: _req,
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate:
                        DateTime.tryParse(_dob.text) ?? DateTime(2000, 1, 1),
                    firstDate: DateTime(1930),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) {
                    _dob.text =
                        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                  }
                },
              ),
              gap,
              _drop('Gender *', _gender, const [
                'Male',
                'Female',
                'Other',
              ], (v) => _gender = v),
              gap,
              CustomTextField(
                controller: _bib,
                label: 'Name on Bib *',
                maxLength: 20,
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
              ),
              gap,
              _two(
                LabeledDropdown(
                  label: 'Blood Group *',
                  value: _blood,
                  hint: 'Choose',
                  items: [
                    ..._bloods,
                    if (_blood.isNotEmpty && !_bloods.contains(_blood)) _blood,
                  ],
                  onChanged: (v) => setState(() {
                    _blood = v;
                    _bloodMissing = false;
                  }),
                ),
                _drop('T-Shirt Size *', _tshirt, _sizes, (v) => _tshirt = v),
              ),
              gap,
              if (_timed) ...[
                CustomTextField(
                  controller: _est,
                  label: 'Expected Finish (H:MM, optional)',
                  hint: 'e.g. 2:05',
                  validator: (v) {
                    final t = (v ?? '').trim();
                    return t.isEmpty || RegExp(r'^\d{1,2}:[0-5]\d$').hasMatch(t)
                        ? null
                        : 'Use H:MM';
                  },
                ),
                gap,
              ],
              CustomTextField(
                controller: _emName,
                maxLength: 64,
                label: 'Emergency Contact Name *',
                validator: _req,
              ),
              gap,
              _two(
                CustomTextField(
                  controller: _emRel,
                  maxLength: 32,
                  label: 'Emergency Relation *',
                  validator: _req,
                ),
                CustomTextField(
                  controller: _emPhone,
                  label: 'Emergency Phone *',
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  validator: _mobile,
                ),
              ),
              gap,
              CustomTextField(
                controller: _medical,
                label: 'Medical Notes (optional)',
                hint: 'Allergies, asthma, etc.',
              ),
              gap,
              CustomTextField(
                controller: _city,
                maxLength: 64,
                label: 'City *',
                validator: _req,
              ),
              gap,
              _two(
                CustomTextField(
                  controller: _state,
                  maxLength: 64,
                  label: 'State *',
                  validator: _req,
                ),
                CustomTextField(
                  controller: _pin,
                  label: 'Pincode *',
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  validator: (v) =>
                      RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                      ? null
                      : '6 digits',
                ),
              ),
              const SizedBox(height: 18),
              if (_bloodMissing) ...[
                Text(
                  'Choose the blood group.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.errorRed,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              CustomButton(
                text: _isEditing ? 'Save Changes' : 'Add ${widget.memberLabel}',
                width: double.infinity,
                onPressed: () {
                  setState(() => _bloodMissing = _blood.isEmpty);
                  if (!_formKey.currentState!.validate() || _bloodMissing) {
                    return;
                  }
                  String t(TextEditingController c) => c.text.trim();
                  Navigator.pop(context, {
                    'firstName': t(_first),
                    'lastName': t(_last),
                    if (!_isEditing) 'email': t(_email).toLowerCase(),
                    'phone': t(_phone),
                    if (!_isEditing) 'password': t(_password),
                    if (!_raceLocked) 'categoryDistance': _distance,
                    'dateOfBirth': t(_dob),
                    'gender': _gender,
                    'bloodGroup': _blood,
                    'tshirtSize': _tshirt,
                    'bibName': t(_bib).toUpperCase(),
                    // Sent empty on an edit, so that a value can be cleared.
                    if (_timed && (_isEditing || t(_est).isNotEmpty))
                      'estimatedFinishTime': t(_est),
                    'emergencyName': t(_emName),
                    'emergencyRelation': t(_emRel),
                    'emergencyPhone': t(_emPhone),
                    if (_isEditing || t(_medical).isNotEmpty)
                      'medicalNotes': t(_medical),
                    'city': t(_city),
                    'state': t(_state),
                    'pincode': t(_pin),
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
