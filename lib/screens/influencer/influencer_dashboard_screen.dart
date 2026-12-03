import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/registration_models.dart';
import '../../models/user_model.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../support/support_tickets_screen.dart';

/// Dashboard for INFLUENCER accounts backed by GET /auth/me + GET /registrations/me.
class InfluencerDashboardScreen extends StatefulWidget {
  const InfluencerDashboardScreen({super.key});

  @override
  State<InfluencerDashboardScreen> createState() => _InfluencerDashboardScreenState();
}

class _InfluencerDashboardScreenState extends State<InfluencerDashboardScreen> {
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
      final results = await Future.wait([
        _api.getMe(),
        _api.getMyRegistration(),
      ]);
      final user = results[0] as ApiUser;
      final reg = results[1] as MyRegistration;

      if (user.role != ApiRole.INFLUENCER) {
        _error = 'This dashboard is reserved for Creator & Influencer accounts.';
      } else {
        _user = user;
        _registration = reg;
      }
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Could not load your creator dashboard. Please try again.';
    }

    if (mounted) setState(() => _loading = false);
  }

  BadgeVariant _statusBadgeVariant(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'active':
        return BadgeVariant.success;
      case 'rejected':
      case 'suspended':
        return BadgeVariant.primary;
      default:
        return BadgeVariant.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _registration?.profile ?? {};
    final statusStr = (profile['status'] ?? _registration?.status ?? _user?.status.name ?? 'pending').toString();
    final isApproved = statusStr.toLowerCase() == 'approved' || _user?.status == AccountStatus.ACTIVE;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Creator & Media Hub'),
        actions: [
          IconButton(
            tooltip: 'Help & Support',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SupportTicketsScreen(userRole: ApiRole.INFLUENCER),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      StatusCard(
                        child: Column(
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 40, color: AppTheme.crimsonPrimary),
                            const SizedBox(height: 12),
                            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                            const SizedBox(height: 16),
                            TextButton(onPressed: _load, child: const Text('Retry')),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Creator Header Card
                      StatusCard(
                        backgroundColor: AppTheme.warmHeritage,
                        border: Border.all(color: AppTheme.stupaGoldBorder),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: AppTheme.stupaGoldBorder),
                              ),
                              child: const Icon(Icons.campaign_rounded, color: Color(0xFFB45309), size: 26),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (profile['stageName'] ?? _user?.fullName ?? 'Creator').toString(),
                                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _user?.email ?? '',
                                    style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                                  ),
                                  const SizedBox(height: 8),
                                  MetricBadge(
                                    label: statusStr.toUpperCase().replaceAll('_', ' '),
                                    variant: _statusBadgeVariant(statusStr),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Accreditation Status Banner
                      StatusCard(
                        backgroundColor: isApproved ? const Color(0xFFF0FDF4) : const Color(0xFFFFFBEB),
                        border: Border.all(
                          color: isApproved ? const Color(0xFFBBF7D0) : const Color(0xFFFDE68A),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              isApproved ? Icons.verified_rounded : Icons.hourglass_top_rounded,
                              color: isApproved ? AppTheme.successGreen : AppTheme.stupaGoldDark,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isApproved ? 'Media Accreditation Approved' : 'Application Under Review',
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isApproved
                                        ? 'Your Creator & Media pass is active. Collect your media armband at the Rajgir Convention Centre Expo.'
                                        : 'The organizing committee is reviewing your social profile and deliverables. You will be notified once approved.',
                                    style: const TextStyle(fontSize: 12.5, color: AppTheme.charcoalBody, height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Profile Details Card (Real API data only)
                      StatusCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Creator Profile',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 12),
                            _detailRow('Primary Platform', profile['primaryPlatform']),
                            _detailRow('Profile URL', profile['profileUrl']),
                            _detailRow('Follower Count', profile['followerCount']),
                            _detailRow('Engagement Rate', profile['engagementRate']),
                            _detailRow('City', profile['city']),
                            _detailRow('Target Niche', profile['targetNiche']),
                            _detailRow('Deliverables', profile['collaborationDeliverables']),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Support CTA
                      StatusCard(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SupportTicketsScreen(userRole: ApiRole.INFLUENCER),
                            ),
                          );
                        },
                        child: const Row(
                          children: [
                            Icon(Icons.support_agent_rounded, color: AppTheme.crimsonPrimary),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Media & Creator Support', style: TextStyle(fontWeight: FontWeight.w700)),
                                  Text(
                                    'Raise a ticket for media zone passes or brand kit',
                                    style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                                  ),
                                ],
                              ),
                            ),
                            Icon(Icons.arrow_forward_ios_rounded, size: 15, color: AppTheme.slateMuted),
                          ],
                        ),
                      ),
                    ],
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
            width: 120,
            child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.slateMuted)),
          ),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
