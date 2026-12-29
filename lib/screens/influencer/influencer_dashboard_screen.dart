import 'package:flutter/material.dart';

import '../../widgets/modern_kit.dart';

import '../../widgets/profile_photo_card.dart';
import '../profile/profile_hub_screen.dart';

import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/credential_pdf.dart';
import '../../models/registration_models.dart';
import '../../models/support_content.dart';
import '../../models/user_model.dart';
import '../../models/volunteer_duty.dart' show indiaDateTime;
import '../../providers/auth_provider.dart';
import '../../widgets/contact.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/role_end_drawer.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../support/support_tickets_screen.dart';
import 'creator_sections.dart';
import 'influencer_registration_screen.dart';

/// Where a creator's application stands. An approved account counts even when the form does not
/// say so yet, but a declined form always reads as declined.
({bool approved, bool rejected}) creatorState(
  Map<String, dynamic> profile,
  String? registrationStatus,
  AccountStatus? account,
) {
  final status = '${profile['status'] ?? registrationStatus ?? ''}'
      .toLowerCase();
  final rejected = status == 'rejected';
  return (
    approved:
        status == 'approved' || (!rejected && account == AccountStatus.ACTIVE),
    rejected: rejected,
  );
}

String creatorReference(Object? id) {
  final s = '${id ?? ''}';
  return s.isEmpty
      ? ''
      : 'INF-${(s.length > 8 ? s.substring(0, 8) : s).toUpperCase()}';
}

String creatorPassNumber(Map<String, dynamic> profile, String? userId) {
  final explicit = '${profile['mediaPassNumber'] ?? ''}'.trim();
  if (explicit.isNotEmpty) return explicit;
  final id = '${profile['id'] ?? userId ?? '000000'}';
  return 'PRESS-2027-${(id.length > 6 ? id.substring(0, 6) : id).toUpperCase()}';
}

String creatorPromoCode(Map<String, dynamic> profile, String? fullName) {
  final explicit = '${profile['promoCode'] ?? ''}'.trim();
  if (explicit.isNotEmpty) return explicit;
  final stage = '${profile['stageName'] ?? ''}'.trim();
  final seed = (stage.isNotEmpty ? stage : fullName ?? '')
      .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
      .toUpperCase();
  return 'RAJGIR${seed.isEmpty
      ? 'CREATOR'
      : seed.length > 6
      ? seed.substring(0, 6)
      : seed}10';
}

const _declined =
    'Your media proposal was not accepted for this edition. Contact the PR desk if you have questions.';

Widget _creatorNotRegistered(BuildContext context, VoidCallback reload) =>
    SingleChildScrollView(
      child: EmptyState(
        icon: Icons.assignment_outlined,
        title: 'Finish your creator registration',
        message: 'Your account is set up as a creator, but we have not received your registration form yet. Complete it to unlock your dashboard.',
        actionLabel: 'Complete registration',
        onAction: () => Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (_) => const InfluencerRegistrationScreen(),
              ),
            )
            .then((_) => reload()),
      ),
    );

/// Creator & Media Hub for INFLUENCER accounts:
/// Tabs: Overview, Media Pass (QR), Deliverables, Brand Kit & Promo Code.
class InfluencerDashboardScreen extends StatefulWidget {
  final int initialTab;
  const InfluencerDashboardScreen({super.key, this.initialTab = 0});

  @override
  State<InfluencerDashboardScreen> createState() =>
      _InfluencerDashboardScreenState();
}

class _InfluencerDashboardScreenState extends State<InfluencerDashboardScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  late final TabController _tabCtrl;

  bool _loading = true;
  String? _error;
  ApiUser? _user;
  MyRegistration? _registration;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 3),
    );
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user =
          AuthProvider().currentUser ??
          await SessionStorage.getCachedUser() ??
          await _api.getMe();
      final reg = await _api.getMyRegistration();

      if (user.role != ApiRole.INFLUENCER) {
        _error =
            'This dashboard is reserved for Creator & Influencer accounts.';
      } else {
        _user = user;
        _registration = reg;
      }
    } on ApiException catch (e) {
      _error = e.statusCode == 429
          ? 'Too many requests. Please wait a few seconds and tap Retry.'
          : e.message;
    } catch (_) {
      _error = 'Could not load your creator dashboard. Please try again.';
    }

    if (mounted) setState(() => _loading = false);
  }

  Color _platformAccent(String platform) {
    final p = platform.toLowerCase();
    if (p.contains('instagram')) return const Color(0xFFE1306C);
    if (p.contains('youtube')) return const Color(0xFFFF0000);
    if (p.contains('strava')) return const Color(0xFFFC4C02);
    if (p.contains('facebook')) return const Color(0xFF1877F2);
    if (p.contains('twitter') || p.contains('x')) {
      return AppTheme.obsidianHeadings;
    }
    return AppTheme.crimsonPrimary;
  }

  String _promoCodeFor(Map<String, dynamic> profile) =>
      creatorPromoCode(profile, _user?.fullName);

  String _mediaPassNumberFor(Map<String, dynamic> profile) =>
      creatorPassNumber(profile, _user?.id);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      endDrawer: RoleEndDrawer(
        role: ApiRole.INFLUENCER,
        activeSection: switch (_tabCtrl.index) {
          1 => 'pass',
          2 => 'deliverables',
          3 => 'brand',
          _ => 'overview',
        },
        onSelectSection: (s) => _tabCtrl.animateTo(switch (s) {
          'pass' => 1,
          'deliverables' => 2,
          'brand' => 3,
          _ => 0,
        }),
      ),
      appBar: AppBar(
        title: const Text('Creator Studio'),
        actions: [
          const NotificationsBellButton(),
          IconButton(
            tooltip: 'PR & Media Desk',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const InfluencerPrDeskScreen(),
                ),
              );
            },
          ),
          const RoleDrawerButton(),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Home'),
            Tab(text: 'Media Pass'),
            Tab(text: 'Deliverables'),
            Tab(text: 'Brand Kit'),
          ],
        ),
      ),
      body: _loading
          ? const SkeletonList(count: 4, height: 120)
          : _error != null
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                StatusCard(
                  child: Column(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 40,
                        color: AppTheme.crimsonPrimary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 16),
                      TextButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                ),
              ],
            )
          : _registration?.profile == null
          ? _creatorNotRegistered(context, _load)
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildOverviewTab(),
                _buildMediaPassTab(),
                const CreatorDeliverables(),
                _buildBrandKitTab(),
              ],
            ),
    );
  }

  Widget _buildOverviewTab() {
    final profile = _registration?.profile ?? {};
    final (approved: isApproved, rejected: isRejected) = creatorState(
      profile,
      _registration?.status,
      _user?.status,
    );
    final platform = (profile['primaryPlatform'] ?? 'Creator').toString();
    final accent = _platformAccent(platform);
    final promo = _promoCodeFor(profile);
    final passNo = _mediaPassNumberFor(profile);
    final stageName = (profile['stageName'] ?? _user?.fullName ?? 'Creator')
        .toString();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Dark Heritage Hero Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.nightGradient,
              borderRadius: BorderRadius.circular(AppTheme.rXl - 4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(
                        Icons.campaign_rounded,
                        color: Color(0xFFFDE68A),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stageName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _heroPill(
                                isApproved
                                    ? 'Accredited'
                                    : isRejected
                                    ? 'Declined'
                                    : 'Under review',
                                isApproved
                                    ? AppTheme.successSoft
                                    : const Color(0xFFFDE68A),
                                isApproved
                                    ? AppTheme.successGreen
                                    : const Color(0xFF78350F),
                              ),
                              _heroPill(
                                platform,
                                Colors.white.withValues(alpha: 0.14),
                                Colors.white,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _heroStat(
                        'Followers',
                        (profile['followerCount'] ?? '--').toString(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _heroStat(
                        'Engagement',
                        (profile['engagementRate'] ?? '--').toString(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _heroStat('Pass ID', passNo.split('-').last),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Shortcuts
          ShortcutGrid(
            padding: EdgeInsets.zero,
            tiles: [
              ShortcutTile(
                icon: Icons.qr_code_2_rounded,
                label: 'Media pass',
                color: AppTheme.crimsonPrimary,
                onTap: () => _tabCtrl.animateTo(1),
              ),
              ShortcutTile(
                icon: Icons.inventory_2_outlined,
                label: 'Deliverables',
                color: const Color(0xFF1D4ED8),
                onTap: () => _tabCtrl.animateTo(2),
              ),
              ShortcutTile(
                icon: Icons.confirmation_number_outlined,
                label: promo,
                color: AppTheme.stupaGold,
                onTap: () => _tabCtrl.animateTo(3),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Accreditation Status Banner
          StatusCard(
            backgroundColor: isApproved
                ? AppTheme.successSoft
                : AppTheme.warmHeritage,
            border: Border.all(
              color: isApproved
                  ? AppTheme.borderLight
                  : AppTheme.stupaGoldBorder,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isApproved
                      ? Icons.verified_rounded
                      : isRejected
                      ? Icons.cancel_outlined
                      : Icons.hourglass_top_rounded,
                  color: isApproved
                      ? AppTheme.successGreen
                      : AppTheme.stupaGoldDark,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isApproved
                            ? 'Media accreditation approved'
                            : isRejected
                            ? 'Proposal declined'
                            : 'Application under review',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isApproved
                            ? 'Collect your VIP Press Pass & armband at the Rajgir Convention Centre Expo.'
                            : isRejected
                            ? _declined
                            : 'The PR team reviews creator profiles within 48 to 72 hours.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.charcoalBody,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          CreatorMilestones(
            profile: profile,
            approved: isApproved,
            rejected: isRejected,
            passNumber: passNo,
            promoCode: promo,
            onTab: _tabCtrl.animateTo,
          ),
          const SizedBox(height: 14),
          const MediaItinerary(),
          const SizedBox(height: 14),
          const PressContacts(),
          const SizedBox(height: 14),

          // Profile Details Card
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Application',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                _detailRow('Platform', profile['primaryPlatform']),
                _detailRow('Profile URL', profile['profileUrl']),
                _detailRow('City', profile['city']),
                _detailRow('Niche', profile['targetNiche']),
                _detailRow(
                  'Deliverables',
                  profile['collaborationDeliverables'],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPassTab() {
    final profile = _registration?.profile ?? {};
    final isApproved = creatorState(
      profile,
      _registration?.status,
      _user?.status,
    ).approved;
    final passNo = _mediaPassNumberFor(profile);
    final infId = (profile['id'] ?? _user?.id ?? 'creator').toString();
    final stageName = (profile['stageName'] ?? _user?.fullName ?? 'Creator')
        .toString();
    final platform = (profile['primaryPlatform'] ?? 'Media').toString();
    final legalName = (profile['fullName'] ?? _user?.fullName ?? '').toString();
    final reference = creatorReference(profile['id'] ?? _user?.id);
    final qr = 'RAJGIR-PRESS-PASS:$infId:$passNo';
    final clearance = isApproved
        ? 'VIP ALL-ACCESS MEDIA CLEARANCE'
        : 'PENDING COMMITTEE CLEARANCE';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppTheme.darkPanel),
                child: Row(
                  children: [
                    const Icon(
                      Icons.camera_alt_rounded,
                      color: Color(0xFFFDE68A),
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'VIP PRESS & MEDIA PASS',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    MetricBadge(
                      label: isApproved ? 'ACTIVE' : 'PENDING',
                      variant: isApproved
                          ? BadgeVariant.success
                          : BadgeVariant.warning,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.baseCanvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: QrImageView(
                        data: qr,
                        size: 168,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      passNo,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      legalName,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '$stageName · $platform',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.slateMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$clearance\nRef: $reference · Valid: Race Weekend 2027',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AppTheme.crimsonPrimary,
                        ),
                        SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Pickup: Rajgir Convention Centre Expo',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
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
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => runWithSnack(
            context,
            () => printPdf(
              mediaPassPdf(
                name: legalName,
                stageName: '${profile['stageName'] ?? ''}',
                platform: platform,
                passNumber: passNo,
                reference: reference,
                clearance: clearance,
                qr: qr,
              ),
              passNo,
            ),
          ),
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('Print / save pass'),
        ),
        ..._mediaZonesSection(),
      ],
    );
  }

  Widget _buildBrandKitTab() {
    final profile = _registration?.profile ?? {};
    final promo = _promoCodeFor(profile);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.warmHeritage,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.stupaGoldBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: AppTheme.stupaGoldDark,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your referral promo code',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.stupaGoldBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        promo,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          color: AppTheme.crimsonPrimary,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: promo));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Copied $promo')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('Copy'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.crimsonPrimary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const CampaignTags(),
        const SizedBox(height: 14),
        const LogoDownload(),
        ..._brandAssetsSection(promo),
      ],
    );
  }

  // ---------------------------------------------------------------- website /influencer/pass zones & protocols
  List<Widget> _mediaZonesSection() {
    const zones = [
      (
        'Zone 1: Finish Line Elevated Photo Gantry',
        'Elevated camera staging platform 15 meters after the timing mats. Clear direct sightlines for runner finish smiles and podium arrivals.',
        'Open 05:30 AM – 12:30 PM',
      ),
      (
        'Zone 2: Start Arena VIP Media Pen',
        'Positioned directly adjacent to the elite corral gun line. Ideal for countdown reels, runner crowd energy, and VIP flag-off shots.',
        'Open 04:30 AM – 06:15 AM',
      ),
      (
        'Zone 3: Mixed Interview Zone & Media Lounge',
        'Air-conditioned work lounge with dedicated high-speed Wi-Fi, battery charging stations, live checkpoint feeds, and athlete interview backdrop.',
        'Open 05:00 AM – 04:00 PM',
      ),
      (
        'Zone 4: Lead Media Truck (Reservation Required)',
        'Slow-speed electric media vehicle driving ahead of the Full Marathon lead pack. Requires pre-booking via PR helpdesk.',
        'Departs 04:45 AM Sharp',
      ),
    ];
    const rules = [
      (
        'Handheld Rigs & Gimbals (Pre-Approved)',
        'Smartphones, mirrorless cameras, action cams, and handheld gimbals are permitted in all designated media zones without special paperwork.',
      ),
      (
        'Drones & Heavy Cinema Rigs (Clearance Required)',
        'Unmanned Aerial Vehicles (UAVs) require DGCA pilot registration and local administration approval. Do not hover directly above crowded starting corrals.',
      ),
      (
        'Course Etiquette Reminder',
        'Never cross directly in front of runners or obstruct hydration stations. A minimum 2-meter buffer must be maintained from running athletes at all times.',
      ),
    ];
    return [
      const SizedBox(height: 18),
      const Text(
        'Authorized Media Zones & Clearances',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 4),
      Text(
        'Your accreditation tier grants physical access to the following secured event zones on race day.',
        style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
      ),
      const SizedBox(height: 10),
      for (final (t, d, h) in zones)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: AppTheme.successGreen,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      d,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.charcoalBody,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      h,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.stupaGoldLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.stupaGoldBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Camera Gear & Drone Operation Protocols',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            for (final (t, d) in rules)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      d,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppTheme.charcoalBody,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }

  // ---------------------------------------------------------------- website /influencer/brand-kit assets
  List<Widget> _brandAssetsSection(String promo) {
    final url = 'https://rajgirmarathon.com/register/runner?ref=$promo';
    final palette = [
      ('Brand Red', '#E31B23', Color(0xFFE31B23)),
      ('Charcoal Deep', '#111827', const Color(0xFF111827)),
      ('Historic Gold', '#D97706', Color(0xFFD97706)),
      ('Soft Surface', '#F9FAFB', Color(0xFFF9FAFB)),
    ];
    const clips = [
      (
        'Vishwa Shanti Stupa & Ratnagiri Hill Aerials',
        'Panoramic sunrise drone shots over the Peace Pagoda and the course curves.\n4K 60fps • ProRes / MP4 • 120MB',
      ),
      (
        'Ancient Nalanda University Ruins Course Cutaways',
        'Red brick stupas and ancient learning halls along the 42K turnaround.\n4K 24fps • Color Graded • 95MB',
      ),
      (
        'Rajgir Hot Springs (Brahmakund) & Venu Vana',
        'Steam rising from the hot springs, and bamboo groves.\n1080p 60fps • High Dynamic Range • 70MB',
      ),
      (
        'Start / Finish Line Arena & Stadium Grandstands',
        'Convention centre arena, timing arches, and the finish chute.\n4K 60fps • Stadium Lighting • 140MB',
      ),
    ];
    void copy(String v) {
      Clipboard.setData(ClipboardData(text: v));
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Copied $v')));
    }

    Widget box(Widget child) => Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: child,
    );
    return [
      box(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Direct Registration URL',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            SelectableText(
              url,
              style: TextStyle(fontSize: 12, color: AppTheme.crimsonPrimary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => copy(url),
                  icon: const Icon(Icons.link_rounded, size: 16),
                  label: const Text('Copy Link'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '10% follower discount · All distances · Unlimited redemptions',
              style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
            ),
          ],
        ),
      ),
      box(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Official Brand Color Palette (tap to copy HEX)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (n, hex, c) in palette)
                  InkWell(
                    onTap: () => copy(hex),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          n,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          hex,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      box(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Official 4K B-Roll & Drone Library',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              'Broadcast-cleared footage, royalty-free for media. Request download links from the PR helpdesk.',
              style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
            ),
            const SizedBox(height: 8),
            for (final (t, m) in clips)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  Icons.movie_outlined,
                  color: AppTheme.crimsonPrimary,
                ),
                title: Text(
                  t,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(m, style: const TextStyle(fontSize: 11)),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      ProfilePhotoCard(user: _user),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ProfileHubScreen())),
        icon: const Icon(Icons.manage_accounts_outlined, size: 18),
        label: const Text('Profile, password & delete account'),
      ),
    ];
  }

  Widget _heroPill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }

  Widget _heroStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFFFDE68A),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated My Application screen for INFLUENCER accounts.
class InfluencerApplicationScreen extends StatefulWidget {
  const InfluencerApplicationScreen({super.key});

  @override
  State<InfluencerApplicationScreen> createState() =>
      _InfluencerApplicationScreenState();
}

class _InfluencerApplicationScreenState
    extends State<InfluencerApplicationScreen> {
  final _api = ApiClient();
  bool _loading = true;
  String? _error;
  ApiUser? _user;
  MyRegistration? _registration;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user =
          AuthProvider().currentUser ??
          await SessionStorage.getCachedUser() ??
          await _api.getMe();
      final reg = await _api.getMyRegistration();
      if (mounted) {
        setState(() {
          _user = user;
          _registration = reg;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.statusCode == 429
              ? 'Too many requests. Please wait a few seconds and tap Retry.'
              : e.message;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load your application.');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final profile = _registration?.profile ?? {};
    final (approved: isApproved, rejected: isRejected) = creatorState(
      profile,
      _registration?.status,
      _user?.status,
    );

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('My Application'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: _loading
          ? Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : _error == null && _registration?.profile == null
          ? _creatorNotRegistered(context, _load)
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: StatusCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 38,
                        color: AppTheme.crimsonPrimary,
                      ),
                      const SizedBox(height: 10),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Status Timeline Card
                  StatusCard(
                    backgroundColor: isApproved
                        ? AppTheme.successSoft
                        : AppTheme.warmHeritage,
                    border: Border.all(
                      color: isApproved
                          ? AppTheme.borderLight
                          : AppTheme.stupaGoldBorder,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isApproved
                                  ? Icons.verified_rounded
                                  : isRejected
                                  ? Icons.cancel_rounded
                                  : Icons.hourglass_top_rounded,
                              color: isApproved
                                  ? AppTheme.successGreen
                                  : isRejected
                                  ? AppTheme.crimsonPrimary
                                  : AppTheme.stupaGoldDark,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isApproved
                                    ? 'Accreditation Approved'
                                    : isRejected
                                    ? 'Application Not Accepted'
                                    : 'Under PR & Media Review',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            MetricBadge(
                              label: isApproved
                                  ? 'Approved'
                                  : isRejected
                                  ? 'Declined'
                                  : 'In review',
                              variant: isApproved
                                  ? BadgeVariant.success
                                  : isRejected
                                  ? BadgeVariant.primary
                                  : BadgeVariant.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _stepRow(
                          '1. Proposal Submitted',
                          'Received by Rajgir Marathon PR Team',
                          true,
                        ),
                        _stepRow(
                          '2. Channel & Reach Review',
                          isApproved || isRejected
                              ? 'Completed'
                              : 'The PR team answers within 48 to 72 hours',
                          isApproved || isRejected,
                        ),
                        _stepRow(
                          '3. VIP Press Pass & Brand Kit',
                          'Unlocked upon approval',
                          isApproved,
                        ),
                        if (isApproved)
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const InfluencerDashboardScreen(
                                  initialTab: 1,
                                ),
                              ),
                            ),
                            child: const Text('View media pass'),
                          ),
                        if (isRejected) ...[
                          const Text(_declined),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const InfluencerPrDeskScreen(),
                              ),
                            ),
                            child: const Text('Contact the PR desk'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  StatusCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Submitted Details',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _appRow(
                          'Reference',
                          creatorReference(profile['id'] ?? _user?.id),
                        ),
                        _appRow(
                          'Submitted',
                          indiaDateTime(profile['submittedAt'] as String?),
                        ),
                        _appRow(
                          'Full Name',
                          profile['fullName'] ?? _user?.fullName,
                        ),
                        _appRow('Stage Name', profile['stageName']),
                        _appRow('Email', profile['email'] ?? _user?.email),
                        _appRow('Phone', profile['phone'] ?? _user?.phone),
                        _appRow('Platform', profile['primaryPlatform']),
                        _appRow('Profile URL', profile['profileUrl']),
                        _appRow('Followers', profile['followerCount']),
                        _appRow('Engagement', profile['engagementRate']),
                        _appRow('City', profile['city']),
                        _appRow('Country', profile['country']),
                        _appRow('Target Niche', profile['targetNiche']),
                        _appRow(
                          'Deliverables',
                          profile['collaborationDeliverables'],
                        ),
                        if (isApproved) ...[
                          _appRow(
                            'Pass number',
                            creatorPassNumber(profile, _user?.id),
                          ),
                          _appRow(
                            'Promo code',
                            creatorPromoCode(profile, _user?.fullName),
                          ),
                        ],
                        if ('${profile['profileUrl'] ?? ''}'.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () =>
                                openLink(context, '${profile['profileUrl']}'),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: const Text('Open channel'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _stepRow(String title, String sub, bool done) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 18,
            color: done ? AppTheme.successGreen : AppTheme.slateMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  sub,
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _appRow(String label, dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated PR & Media Desk screen for INFLUENCER accounts.
class InfluencerPrDeskScreen extends StatelessWidget {
  const InfluencerPrDeskScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final faqs = kSupportDesks['INFLUENCER']!.faqs;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('PR & Media Desk')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.darkPanel,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.mic_external_on_rounded,
                      color: Color(0xFFFDE68A),
                      size: 22,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'PR & Media Liaison',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Press inquiries, drone permits, filming zones & interview requests.',
                  style: TextStyle(fontSize: 13, color: Colors.white70),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SupportTicketsScreen(
                            userRole: ApiRole.INFLUENCER,
                            customTitle: 'PR & Media Tickets',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.confirmation_number_outlined,
                      size: 17,
                    ),
                    label: const Text(
                      'Submit PR Request / View Tickets',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.crimsonPrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Press & Media FAQs',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          ...faqs.map(
            (f) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: AppTheme.surfaceElevated,
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: AppTheme.borderLight),
              ),
              child: ExpansionTile(
                shape: const Border(),
                title: Text(
                  f.question,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  Text(
                    f.answer,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.charcoalBody,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const PressContacts(),
        ],
      ),
    );
  }
}
