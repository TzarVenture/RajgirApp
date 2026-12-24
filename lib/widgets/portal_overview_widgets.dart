import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../models/user_model.dart';

/// Overview widgets added to the website portals on 21 Dec 2026 (OverviewWidgets.tsx):
/// quota utilization + breakdown for groups, readiness / pipelines for partners, and quick actions.

Widget _card(Widget child) => Container(
  width: double.infinity,
  margin: const EdgeInsets.only(bottom: 14),
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    color: AppTheme.surfaceElevated,
    borderRadius: BorderRadius.circular(AppTheme.rLg),
    border: Border.all(color: AppTheme.borderLight),
  ),
  child: child,
);

Widget _title(String t, [String? sub]) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        t,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppTheme.obsidianHeadings,
        ),
      ),
      if (sub != null) ...[
        const SizedBox(height: 2),
        Text(sub, style: TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
      ],
    ],
  ),
);

/// "Squad / Employee / Student Quota Utilization" + "Quota Breakdown" (registered vs remaining).
class QuotaUtilizationCard extends StatelessWidget {
  final int used;
  final int max;
  final String memberLabel; // Club Runner | Employee | Student
  final Object? planned;
  const QuotaUtilizationCard({
    super.key,
    required this.used,
    required this.max,
    required this.memberLabel,
    this.planned,
  });

  @override
  Widget build(BuildContext context) {
    final pct = max == 0 ? 0.0 : (used / max).clamp(0.0, 1.0);
    final remaining = (max - used).clamp(0, max);
    final noun = switch (memberLabel) {
      'Employee' => 'Employee',
      'Student' => 'Student',
      _ => 'Squad',
    };
    final plural = switch (memberLabel) {
      'Employee' => 'employees',
      'Student' => 'students',
      _ => 'runners',
    };
    Widget legend(Color c, String l, int v) => Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(l, style: const TextStyle(fontSize: 12.5))),
        Text(
          '$v (${max == 0 ? 0 : (v * 100 / max).round()}%)',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      ],
    );
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(
            '$noun Quota Utilization',
            'Track registered $plural against your approved quota',
          ),
          Row(
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: pct,
                        strokeWidth: 10,
                        backgroundColor: AppTheme.borderLight,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$used/$max',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${(pct * 100).round()}%',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Quota Breakdown',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    legend(AppTheme.crimsonPrimary, 'Registered $plural', used),
                    const SizedBox(height: 6),
                    legend(AppTheme.borderLight, 'Remaining slots', remaining),
                    if (planned != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Target size: $planned',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Grid of quick-action shortcuts (website "Quick actions").
class QuickActionsCard extends StatelessWidget {
  final List<(IconData, String, String, VoidCallback)> actions;
  const QuickActionsCard({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Quick actions'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              for (final (icon, title, sub, onTap) in actions)
                InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.inputFill,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 20, color: AppTheme.crimsonPrimary),
                        const Spacer(),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          sub,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.slateMuted,
                            height: 1.3,
                          ),
                        ),
                      ],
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

/// Status count chips (Package Status, Booking Pipeline, Submissions Review Status).
class StatusCountsCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<(String, int, Color)> counts;
  const StatusCountsCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.counts,
  });

  @override
  Widget build(BuildContext context) {
    final total = counts.fold<int>(0, (s, e) => s + e.$2);
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(title, subtitle),
          if (total > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Row(
                children: [
                  for (final (_, n, c) in counts)
                    if (n > 0)
                      Expanded(
                        flex: n,
                        child: Container(height: 10, color: c),
                      ),
                ],
              ),
            )
          else
            Container(
              height: 10,
              decoration: BoxDecoration(
                color: AppTheme.borderLight,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              for (final (l, n, c) in counts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: c,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('$l  ', style: const TextStyle(fontSize: 12)),
                    Text(
                      '$n',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Readiness checklist with a progress bar (vendor "Expo Readiness").
class ReadinessCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<(String, bool)> steps;
  const ReadinessCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.steps,
  });

  @override
  Widget build(BuildContext context) {
    final done = steps.where((s) => s.$2).length;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _title(title, subtitle)),
              Text(
                '$done/${steps.length}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: steps.isEmpty ? 0 : done / steps.length,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 10),
          for (final (l, ok) in steps)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    ok
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: ok ? AppTheme.successGreen : AppTheme.coolGrey,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(l, style: const TextStyle(fontSize: 12.5)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Loads the role-specific partner overview (sponsor / vendor / tourism) from the portal APIs.
class PartnerOverview extends StatefulWidget {
  final ApiRole role;
  final Map<String, dynamic> profile;
  final String accountStatus;
  const PartnerOverview({
    super.key,
    required this.role,
    required this.profile,
    required this.accountStatus,
  });

  @override
  State<PartnerOverview> createState() => _PartnerOverviewState();
}

class _PartnerOverviewState extends State<PartnerOverview> {
  final _api = ApiClient();
  Map<String, dynamic>? _sponsor;
  List<Map<String, dynamic>> _packages = [];
  List<Map<String, dynamic>> _bookings = [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      switch (widget.role) {
        case ApiRole.SPONSOR:
          _sponsor = await _api.getSponsorSubmissions();
        case ApiRole.VENDOR:
          break;
        case ApiRole.TOURISM_PARTNER:
          _packages = await _api.getTourismPartnerPackages();
          _bookings = await _api.getTourismPartnerBookings();
        default:
          break;
      }
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() {});
  }

  int _count(List<Map<String, dynamic>> l, Set<String> statuses) =>
      l.where((e) => statuses.contains('${e['status']}'.toUpperCase())).length;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    if (_failed) {
      children.add(
        Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'Some live features are unavailable right now. Pull to refresh.',
            style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
        ),
      );
    }
    switch (widget.role) {
      case ApiRole.SPONSOR:
        final items = [
          ...(((_sponsor?['offers'] as List?) ?? const []).map(
            (e) => {...(e as Map).cast<String, dynamic>(), '_kind': 'Offer'},
          )),
          ...(((_sponsor?['giveaways'] as List?) ?? const []).map(
            (e) => {...(e as Map).cast<String, dynamic>(), '_kind': 'Giveaway'},
          )),
        ];
        children.add(
          StatusCountsCard(
            title: 'Submissions Review Status',
            subtitle: '${items.length} offers & giveaways submitted',
            counts: [
              ('Approved', _count(items, {'APPROVED'}), AppTheme.successGreen),
              ('Pending', _count(items, {'PENDING'}), AppTheme.stupaGold),
              (
                'Rejected',
                _count(items, {'REJECTED'}),
                AppTheme.crimsonPrimary,
              ),
              (
                'Other / draft',
                items.length -
                    _count(items, {'APPROVED', 'PENDING', 'REJECTED'}),
                AppTheme.coolGrey,
              ),
            ],
          ),
        );
      case ApiRole.VENDOR:
        // Readiness steps are shown by the vendor section itself.
        break;
      case ApiRole.TOURISM_PARTNER:
        children.add(
          StatusCountsCard(
            title: 'Package Status',
            subtitle: '${_packages.length} stays, tours & transfers',
            counts: [
              ('Live', _count(_packages, {'APPROVED'}), AppTheme.successGreen),
              ('Pending', _count(_packages, {'PENDING'}), AppTheme.stupaGold),
              ('Draft', _count(_packages, {'DRAFT'}), AppTheme.coolGrey),
              (
                'Rejected / hidden',
                _count(_packages, {'REJECTED', 'HIDDEN'}),
                AppTheme.crimsonPrimary,
              ),
            ],
          ),
        );
        children.add(
          StatusCountsCard(
            title: 'Booking Pipeline',
            subtitle: '${_bookings.length} booking requests',
            counts: [
              (
                'Awaiting reply',
                _count(_bookings, {'REQUESTED'}),
                AppTheme.stupaGold,
              ),
              (
                'Awaiting payment',
                _count(_bookings, {'AWAITING_PAYMENT'}),
                const Color(0xFF1D4ED8),
              ),
              (
                'Confirmed',
                _count(_bookings, {'CONFIRMED', 'CHECKED_IN'}),
                AppTheme.successGreen,
              ),
              (
                'Closed',
                _count(_bookings, {
                  'NO_SHOW',
                  'DECLINED',
                  'CANCELLED',
                  'EXPIRED',
                }),
                AppTheme.coolGrey,
              ),
            ],
          ),
        );
      default:
        break;
    }
    return Column(children: children);
  }
}
