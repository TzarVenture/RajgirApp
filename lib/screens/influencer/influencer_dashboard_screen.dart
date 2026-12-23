import 'package:flutter/material.dart';

import '../../widgets/profile_photo_card.dart';
import '../profile/profile_hub_screen.dart';

import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../models/registration_models.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../support/support_tickets_screen.dart';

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
      return const Color(0xFF111827);
    }
    return AppTheme.crimsonPrimary;
  }

  String _promoCodeFor(Map<String, dynamic> profile) {
    final explicit = (profile['promoCode'] ?? '').toString().trim();
    if (explicit.isNotEmpty) return explicit;
    final seed = (profile['stageName'] ?? _user?.fullName ?? 'CREATOR')
        .toString()
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toUpperCase();
    final short = seed.length > 6
        ? seed.substring(0, 6)
        : (seed.isEmpty ? 'CREATOR' : seed);
    return 'RAJGIR${short}10';
  }

  String _mediaPassNumberFor(Map<String, dynamic> profile) {
    final explicit = (profile['mediaPassNumber'] ?? '').toString().trim();
    if (explicit.isNotEmpty) return explicit;
    final id = (profile['id'] ?? _user?.id ?? '000000').toString();
    final short = id.length >= 6
        ? id.substring(0, 6).toUpperCase()
        : id.toUpperCase();
    return 'PRESS-2027-$short';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Creator & Media Hub'),
        actions: [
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
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: AppTheme.crimsonPrimary,
          unselectedLabelColor: AppTheme.slateMuted,
          indicatorColor: AppTheme.crimsonPrimary,
          tabs: const [
            Tab(icon: Icon(Icons.timeline_rounded, size: 18), text: 'Overview'),
            Tab(icon: Icon(Icons.badge_outlined, size: 18), text: 'Media Pass'),
            Tab(
              icon: Icon(Icons.inventory_2_outlined, size: 18),
              text: 'Deliverables',
            ),
            Tab(
              icon: Icon(Icons.auto_awesome_outlined, size: 18),
              text: 'Brand Kit',
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : _error != null
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                StatusCard(
                  child: Column(
                    children: [
                      const Icon(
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
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildOverviewTab(),
                _buildMediaPassTab(),
                _buildDeliverablesTab(),
                _buildBrandKitTab(),
              ],
            ),
    );
  }

  Widget _buildOverviewTab() {
    final profile = _registration?.profile ?? {};
    final statusStr =
        (profile['status'] ??
                _registration?.status ??
                _user?.status.name ??
                'pending')
            .toString();
    final isApproved =
        statusStr.toLowerCase() == 'approved' ||
        _user?.status == AccountStatus.ACTIVE;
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
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1A1216), Color(0xFF31141B)],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.crimsonPrimary.withValues(alpha: 0.16),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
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
                        borderRadius: BorderRadius.circular(14),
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
                              fontWeight: FontWeight.w900,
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
                                    ? 'ACCREDITED'
                                    : statusStr.toUpperCase(),
                                isApproved
                                    ? const Color(0xFFDCFCE7)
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
                        'FOLLOWERS',
                        (profile['followerCount'] ?? '--').toString(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _heroStat(
                        'ENGAGEMENT',
                        (profile['engagementRate'] ?? '--').toString(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _heroStat('PASS ID', passNo.split('-').last),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Quick Jump Strip
          Row(
            children: [
              Expanded(
                child: _quickTile(
                  Icons.qr_code_2_rounded,
                  'Media Pass',
                  AppTheme.crimsonPrimary,
                  () => _tabCtrl.animateTo(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickTile(
                  Icons.inventory_2_rounded,
                  'Deliverables',
                  const Color(0xFF1D4ED8),
                  () => _tabCtrl.animateTo(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickTile(
                  Icons.confirmation_number_rounded,
                  promo,
                  AppTheme.stupaGoldDark,
                  () => _tabCtrl.animateTo(3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Accreditation Status Banner
          StatusCard(
            backgroundColor: isApproved
                ? const Color(0xFFF0FDF4)
                : AppTheme.warmHeritage,
            border: Border.all(
              color: isApproved
                  ? const Color(0xFFBBF7D0)
                  : AppTheme.stupaGoldBorder,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isApproved
                      ? Icons.verified_rounded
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
                            ? 'Media Accreditation Approved'
                            : 'Application Under Review',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isApproved
                            ? 'Collect your VIP Press Pass & armband at the Rajgir Convention Centre Expo.'
                            : 'PR & Media team reviews creator profiles within 48–72 hours.',
                        style: const TextStyle(
                          fontSize: 12.5,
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

          // Profile Details Card
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Application',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
    final statusStr =
        (profile['status'] ??
                _registration?.status ??
                _user?.status.name ??
                'pending')
            .toString();
    final isApproved =
        statusStr.toLowerCase() == 'approved' ||
        _user?.status == AccountStatus.ACTIVE;
    final passNo = _mediaPassNumberFor(profile);
    final infId = (profile['id'] ?? _user?.id ?? 'creator').toString();
    final stageName = (profile['stageName'] ?? _user?.fullName ?? 'Creator')
        .toString();
    final platform = (profile['primaryPlatform'] ?? 'Media').toString();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.borderLight),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1A1216), Color(0xFFB91C1C)],
                  ),
                ),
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
                          fontWeight: FontWeight.w900,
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
                        data: 'RAJGIR-PRESS-PASS:$infId:$passNo',
                        size: 168,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      passNo,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$stageName · $platform',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.slateMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Divider(height: 24),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AppTheme.crimsonPrimary,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Pickup: Rajgir Convention Centre Expo',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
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
        ..._mediaZonesSection(),
      ],
    );
  }

  Widget _buildDeliverablesTab() {
    const deliverables = [
      (
        title: 'Course Preview Reel',
        platform: 'Reel / Shorts',
        window: 'Race Week (T-7 Days)',
        tags: ['#RajgirMarathon2027', '#RunThroughHistory'],
        color: AppTheme.crimsonPrimary,
      ),
      (
        title: 'Runner Kit & Bib Unboxing',
        platform: 'Post / Carousel',
        window: 'Expo Days (19–20 Nov)',
        tags: ['#RajgirMarathon', '#MarathonKit'],
        color: Color(0xFF1D4ED8),
      ),
      (
        title: 'Race Day Morning Live',
        platform: 'Live Stories & Video',
        window: 'Race Day (4:30–11:30 AM)',
        tags: ['#RajgirMarathonLive', '#FinishLine'],
        color: Color(0xFF0F766E),
      ),
      (
        title: 'Heritage Experience Recap',
        platform: 'Longform / Reel',
        window: 'Post-Race (+3 Days)',
        tags: ['#ExploreBihar', '#RunRajgir'],
        color: AppTheme.stupaGoldDark,
      ),
    ];

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: deliverables.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final d = deliverables[idx];
        return StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: d.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Center(
                      child: Text(
                        '${idx + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: d.color,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${d.platform} · ${d.window}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: d.tags
                    .map(
                      (t) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.inputFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Text(
                          t,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: d.color,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBrandKitTab() {
    final profile = _registration?.profile ?? {};
    final promo = _promoCodeFor(profile);
    const hashtags = [
      '#RajgirMarathon2027',
      '#RunThroughHistory',
      '#ExploreBihar',
      '#RunRajgir',
      '#RajgirMarathonLive',
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.warmHeritage,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.stupaGoldBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: AppTheme.stupaGoldDark,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Your Referral Promo Code',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.stupaGoldBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        promo,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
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
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Official Hashtags',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: hashtags
                    .map(
                      (h) => ActionChip(
                        label: Text(
                          h,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: h));
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text('Copied $h')));
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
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
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 4),
      const Text(
        'Your accreditation tier grants physical access to the following secured event zones on race day.',
        style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
      ),
      const SizedBox(height: 10),
      for (final (t, d, h) in zones)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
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
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      d,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.charcoalBody,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      h,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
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
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.stupaGoldBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Camera Gear & Drone Operation Protocols',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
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
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      d,
                      style: const TextStyle(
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
    const palette = [
      ('Brand Red', '#E31B23', Color(0xFFE31B23)),
      ('Charcoal Deep', '#111827', Color(0xFF111827)),
      ('Historic Gold', '#D97706', Color(0xFFD97706)),
      ('Soft Surface', '#F9FAFB', Color(0xFFF9FAFB)),
    ];
    const clips = [
      (
        'Vishwa Shanti Stupa & Ratnagiri Hill Aerials',
        '4K 60fps • ProRes / MP4 • 120MB',
      ),
      (
        'Ancient Nalanda University Ruins Course Cutaways',
        '4K 24fps • Color Graded • 95MB',
      ),
      (
        'Rajgir Hot Springs (Brahmakund) & Venu Vana',
        '1080p 60fps • High Dynamic Range • 70MB',
      ),
      (
        'Start / Finish Line Arena & Stadium Grandstands',
        '4K 60fps • Stadium Lighting • 140MB',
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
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
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            SelectableText(
              url,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.crimsonPrimary,
              ),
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
            const Text(
              '10% follower discount · All distances · Unlimited redemptions',
              style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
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
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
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
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          hex,
                          style: const TextStyle(
                            fontSize: 10,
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
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            const Text(
              'Broadcast-cleared footage, royalty-free for media. Request download links from the PR helpdesk.',
              style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
            ),
            const SizedBox(height: 8),
            for (final (t, m) in clips)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(
                  Icons.movie_outlined,
                  color: AppTheme.crimsonPrimary,
                ),
                title: Text(
                  t,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }

  Widget _heroStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Color(0xFFFDE68A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickTile(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
            ],
          ),
        ),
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
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.slateMuted,
              ),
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
    final statusStr =
        (profile['status'] ??
                _registration?.status ??
                _user?.status.name ??
                'pending')
            .toString();
    final isApproved =
        statusStr.toLowerCase() == 'approved' ||
        _user?.status == AccountStatus.ACTIVE;
    final isRejected = statusStr.toLowerCase() == 'rejected';

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('My Application'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: StatusCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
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
                        ? const Color(0xFFF0FDF4)
                        : AppTheme.warmHeritage,
                    border: Border.all(
                      color: isApproved
                          ? const Color(0xFFBBF7D0)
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
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            MetricBadge(
                              label: statusStr.toUpperCase(),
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
                          'Evaluating platform & deliverables',
                          isApproved || isRejected,
                        ),
                        _stepRow(
                          '3. VIP Press Pass & Brand Kit',
                          'Unlocked upon approval',
                          isApproved,
                        ),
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
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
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
                        _appRow('Target Niche', profile['targetNiche']),
                        _appRow(
                          'Deliverables',
                          profile['collaborationDeliverables'],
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
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.slateMuted,
                  ),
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
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.slateMuted,
              ),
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
    const faqs = [
      (
        'Drone & Aerial Filming Permits',
        'Drone flights near Ratnagiri Hills and Start/Finish corrals require prior DGCA clearance and Rajgir Marathon PR approval at least 7 days before race day.',
      ),
      (
        'VIP Press Zone & Corral Access',
        'Approved creators receive a Press Armband at the Rajgir Convention Centre Expo (19–20 Nov) granting access to the Media Risers and Finish Chute.',
      ),
      (
        'Elite Athlete Interviews',
        'Post-race mixed-zone interviews are scheduled from 08:30 AM to 10:30 AM on Race Day. Submit a request via PR Tickets to reserve a slot.',
      ),
      (
        'Promo Code & Deliverable Tracking',
        'Share your assigned promo code from the Brand Kit tab. Deliverable links can be coordinated directly with the PR liaison team.',
      ),
    ];

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('PR & Media Desk')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A1216), Color(0xFF31141B)],
              ),
              borderRadius: BorderRadius.circular(20),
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
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Press inquiries, drone permits, filming zones & interview requests.',
                  style: TextStyle(fontSize: 12.5, color: Colors.white70),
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
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.crimsonPrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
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
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          ...faqs.map(
            (f) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: ExpansionTile(
                shape: const Border(),
                title: Text(
                  f.$1,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  Text(
                    f.$2,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.charcoalBody,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          StatusCard(
            child: const Row(
              children: [
                Icon(
                  Icons.mail_outline_rounded,
                  color: AppTheme.crimsonPrimary,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Press Email',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        'press@rajgirmarathon.com',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
