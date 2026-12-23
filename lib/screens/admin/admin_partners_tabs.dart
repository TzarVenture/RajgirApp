import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

class AdminPartnersTourismTab extends StatefulWidget {
  const AdminPartnersTourismTab({super.key});

  @override
  State<AdminPartnersTourismTab> createState() =>
      _AdminPartnersTourismTabState();
}

class _AdminPartnersTourismTabState extends State<AdminPartnersTourismTab> {
  final _api = ApiClient();
  int _section = 0; // 0=Sponsors, 1=Stalls, 2=Tourism
  bool _loading = true;
  List<Map<String, dynamic>> _offers = [];
  List<Map<String, dynamic>> _giveaways = [];
  List<Map<String, dynamic>> _stalls = [];
  List<Map<String, dynamic>> _tourismPackages = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final sponsors = await _api.getAdminSponsorSubmissions();
      final stalls = await _api.getAdminStalls();
      final pkgs = await _api.getAdminTourismPackages();
      if (mounted) {
        setState(() {
          _offers = ((sponsors['offers'] as List?) ?? const [])
              .map((e) => (e as Map).cast<String, dynamic>())
              .toList();
          _giveaways = ((sponsors['giveaways'] as List?) ?? const [])
              .map((e) => (e as Map).cast<String, dynamic>())
              .toList();
          _stalls = stalls;
          _tourismPackages = pkgs;
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reviewOffer(String id, String decision) async {
    try {
      await _api.reviewAdminSponsorOffer(id, decision);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _reviewGiveaway(String id, String decision) async {
    try {
      await _api.reviewAdminSponsorGiveaway(id, decision);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _reviewTourism(String id, String decision) async {
    try {
      await _api.reviewAdminTourismPackage(
        id,
        decision,
        note: decision == 'reject'
            ? 'Please update details and resubmit.'
            : null,
      );
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(child: _subChip(0, 'Sponsors')),
              const SizedBox(width: 8),
              Expanded(child: _subChip(1, 'Stalls (${_stalls.length})')),
              const SizedBox(width: 8),
              Expanded(
                child: _subChip(2, 'Tourism (${_tourismPackages.length})'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.crimsonPrimary,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(14),
                    children: _section == 0
                        ? _buildSponsorsList()
                        : _section == 1
                        ? _buildStallsList()
                        : _buildTourismList(),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _subChip(int index, String label) {
    final active = _section == index;
    return GestureDetector(
      onTap: () => setState(() => _section = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: active ? AppTheme.crimsonPrimary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? AppTheme.crimsonPrimary : AppTheme.borderLight,
          ),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : AppTheme.obsidianHeadings,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSponsorsList() {
    if (_offers.isEmpty && _giveaways.isEmpty) {
      return const [
        StatusCard(
          child: Text('No sponsor offers or giveaways submitted yet.'),
        ),
      ];
    }
    return [
      if (_offers.isNotEmpty) ...[
        const Text(
          'Sponsorship Offers',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ..._offers.map((o) {
          final status = (o['status'] ?? 'PENDING').toString();
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          o['title'] as String? ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      MetricBadge(
                        label: status,
                        variant: status == 'APPROVED'
                            ? BadgeVariant.success
                            : BadgeVariant.warning,
                      ),
                    ],
                  ),
                  Text(
                    '${o['offerCategory'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                  if (status == 'PENDING') ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: () =>
                              _reviewOffer(o['id'].toString(), 'approve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.successGreen,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Approve'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () =>
                              _reviewOffer(o['id'].toString(), 'reject'),
                          child: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
      if (_giveaways.isNotEmpty) ...[
        const SizedBox(height: 8),
        const Text(
          'Sponsor Giveaways',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ..._giveaways.map((g) {
          final status = (g['status'] ?? 'PENDING').toString();
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          g['title'] as String? ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      MetricBadge(
                        label: status,
                        variant: status == 'APPROVED'
                            ? BadgeVariant.success
                            : BadgeVariant.warning,
                      ),
                    ],
                  ),
                  Text(
                    '${g['distributionChannel'] ?? ''} · ${g['quantity'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                  if (status == 'PENDING') ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ElevatedButton(
                          onPressed: () =>
                              _reviewGiveaway(g['id'].toString(), 'approve'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.successGreen,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Approve'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () =>
                              _reviewGiveaway(g['id'].toString(), 'reject'),
                          child: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    ];
  }

  List<Widget> _buildStallsList() {
    if (_stalls.isEmpty) {
      return const [StatusCard(child: Text('No expo stalls created yet.'))];
    }
    return _stalls.map((s) {
      final status = (s['status'] ?? 'AVAILABLE').toString();
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: StatusCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Stall ${s['stallNumber'] ?? s['number'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${s['stallSize'] ?? s['size'] ?? ''} · ₹${s['feeInr'] ?? s['priceInr'] ?? 0}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ],
                ),
              ),
              MetricBadge(
                label: status,
                variant: status == 'ASSIGNED'
                    ? BadgeVariant.success
                    : BadgeVariant.neutral,
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildTourismList() {
    if (_tourismPackages.isEmpty) {
      return const [
        StatusCard(child: Text('No tourism packages submitted yet.')),
      ];
    }
    return _tourismPackages.map((p) {
      final status = (p['status'] ?? 'DRAFT').toString().toUpperCase();
      final featured = p['featured'] as bool? ?? false;
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p['title'] as String? ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  MetricBadge(
                    label: status,
                    variant: status == 'APPROVED'
                        ? BadgeVariant.success
                        : BadgeVariant.warning,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${p['kind'] ?? ''} · ₹${p['priceInr'] ?? 0}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.slateMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (status == 'PENDING_REVIEW' || status == 'SUBMITTED')
                    ElevatedButton(
                      onPressed: () =>
                          _reviewTourism(p['id'].toString(), 'approve'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successGreen,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Approve'),
                    ),
                  if (status == 'PENDING_REVIEW' || status == 'SUBMITTED')
                    OutlinedButton(
                      onPressed: () =>
                          _reviewTourism(p['id'].toString(), 'reject'),
                      child: const Text('Reject'),
                    ),
                  if (status == 'APPROVED')
                    OutlinedButton(
                      onPressed: () async {
                        await _api.featureAdminTourismPackage(
                          p['id'].toString(),
                          !featured,
                        );
                        _load();
                      },
                      child: Text(featured ? 'Unfeature' : 'Feature'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }).toList();
  }
}
