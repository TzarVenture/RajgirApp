import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

/// Appeals & Partner Applications tab for [AdminDashboardScreen].
class AdminAppealsTab extends StatefulWidget {
  const AdminAppealsTab({super.key});

  @override
  State<AdminAppealsTab> createState() => _AdminAppealsTabState();
}

class _AdminAppealsTabState extends State<AdminAppealsTab> {
  int _sub = 0; // 0 = Runner Late, 1 = Quota Appeals, 2 = Partner Apps
  bool _loading = true;
  List<Map<String, dynamic>> _runnerAppeals = const [];
  List<Map<String, dynamic>> _quotaAppeals = const [];
  List<Map<String, dynamic>> _applications = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        ApiClient().getAdminRunnerAppeals(),
        ApiClient().getAdminQuotaAppeals(),
        ApiClient().getAdminApplications(),
      ]);
      if (!mounted) return;
      setState(() {
        _runnerAppeals = res[0];
        _quotaAppeals = res[1];
        _applications = res[2];
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reviewRunnerAppeal(String id, String decision) async {
    try {
      await ApiClient().reviewAdminRunnerAppeal(
        id,
        decision: decision,
        hoursValid: decision == 'APPROVE' ? 24 : null,
      );
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _reviewQuota(
    String type,
    String id,
    String decision,
    int? requested,
  ) async {
    try {
      await ApiClient().reviewAdminQuotaAppeal(
        type,
        id,
        decision: decision,
        approvedQuota: decision == 'APPROVE' ? (requested ?? 100) : null,
      );
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _reviewApp(String type, String id, String decision) async {
    try {
      await ApiClient().reviewAdminApplication(type, id, decision: decision);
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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              _subChip(0, 'Late (${_runnerAppeals.length})'),
              const SizedBox(width: 8),
              _subChip(1, 'Quota (${_quotaAppeals.length})'),
              const SizedBox(width: 8),
              _subChip(2, 'Apps (${_applications.length})'),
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
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _load,
                  child: _buildList(),
                ),
        ),
      ],
    );
  }

  Widget _subChip(int idx, String label) {
    final active = _sub == idx;
    return Expanded(
      child: ChoiceChip(
        label: Text(label, overflow: TextOverflow.ellipsis),
        selected: active,
        selectedColor: AppTheme.crimsonSoft,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: active ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
        ),
        onSelected: (_) => setState(() => _sub = idx),
      ),
    );
  }

  Widget _buildList() {
    if (_sub == 0) {
      if (_runnerAppeals.isEmpty) {
        return ListView(
          children: const [
            Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No runner late appeals.')),
            ),
          ],
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _runnerAppeals.length,
        itemBuilder: (_, i) {
          final a = _runnerAppeals[i];
          final status = a['status'] as String? ?? 'PENDING';
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: StatusCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          a['applicantName'] as String? ??
                              a['email'] as String? ??
                              'Runner',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      MetricBadge(
                        label: status,
                        variant: status == 'PENDING'
                            ? BadgeVariant.warning
                            : BadgeVariant.neutral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Category: ${a['distance'] ?? a['categoryDistance'] ?? '--'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.crimsonPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (a['reason'] != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      a['reason'] as String,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ],
                  if (status == 'PENDING') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _reviewRunnerAppeal(
                              a['id'] as String,
                              'REJECT',
                            ),
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => _reviewRunnerAppeal(
                              a['id'] as String,
                              'APPROVE',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.successGreen,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Approve (24h)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    }

    if (_sub == 1) {
      if (_quotaAppeals.isEmpty) {
        return ListView(
          children: const [
            Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No 50+ quota appeals.')),
            ),
          ],
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _quotaAppeals.length,
        itemBuilder: (_, i) {
          final q = _quotaAppeals[i];
          final status = q['status'] as String? ?? 'PENDING';
          final type = q['type'] as String? ?? 'team';
          final req = (q['requestedQuota'] as num?)?.toInt();
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: StatusCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          q['orgName'] as String? ??
                              q['name'] as String? ??
                              'Group',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      MetricBadge(
                        label: status,
                        variant: status == 'PENDING'
                            ? BadgeVariant.warning
                            : BadgeVariant.neutral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${type.toUpperCase()} • Requested: ${req ?? '--'} runners',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                  if (q['reason'] != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      q['reason'] as String,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ],
                  if (status == 'PENDING') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _reviewQuota(
                              type,
                              q['id'] as String,
                              'REJECT',
                              req,
                            ),
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => _reviewQuota(
                              type,
                              q['id'] as String,
                              'APPROVE',
                              req,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.successGreen,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Approve'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    }

    if (_applications.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No group/partner applications.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _applications.length,
      itemBuilder: (_, i) {
        final app = _applications[i];
        final status = app['status'] as String? ?? 'PENDING';
        final type = app['type'] as String? ?? 'team';
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        app['name'] as String? ??
                            app['orgName'] as String? ??
                            'Applicant',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    MetricBadge(
                      label: status,
                      variant: status == 'PENDING'
                          ? BadgeVariant.warning
                          : BadgeVariant.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${type.toUpperCase()} • ${app['email'] ?? ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slateMuted,
                  ),
                ),
                if (status == 'PENDING' || status == 'PENDING_APPROVAL') ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              _reviewApp(type, app['id'] as String, 'REJECT'),
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _reviewApp(type, app['id'] as String, 'APPROVE'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.successGreen,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Communities Oversight & Chat Reports Moderation tab for [AdminDashboardScreen].
class AdminModerationTab extends StatefulWidget {
  const AdminModerationTab({super.key});

  @override
  State<AdminModerationTab> createState() => _AdminModerationTabState();
}

class _AdminModerationTabState extends State<AdminModerationTab> {
  int _sub = 0; // 0 = Communities, 1 = Chat Reports
  bool _loading = true;
  List<Map<String, dynamic>> _communities = const [];
  List<Map<String, dynamic>> _reports = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        ApiClient().getAdminCommunities(),
        ApiClient().getAdminChatReports(),
      ]);
      if (!mounted) return;
      setState(() {
        _communities = res[0];
        _reports = res[1];
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFreeze(Map<String, dynamic> comm) async {
    final id = comm['id'] as String? ?? '';
    final frozen = comm['isFrozen'] as bool? ?? false;
    try {
      await ApiClient().setAdminCommunityFrozen(id, !frozen);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _deleteComm(Map<String, dynamic> comm) async {
    final id = comm['id'] as String? ?? '';
    try {
      await ApiClient().deleteAdminCommunity(id);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _resolveReport(
    Map<String, dynamic> rep,
    String status, {
    String? actionTaken,
  }) async {
    try {
      await ApiClient().resolveAdminChatReport(
        rep['id'] as String,
        status: status,
        actionTaken: actionTaken,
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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: Text('Communities (${_communities.length})'),
                  selected: _sub == 0,
                  selectedColor: AppTheme.crimsonSoft,
                  onSelected: (_) => setState(() => _sub = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: Text('Chat Reports (${_reports.length})'),
                  selected: _sub == 1,
                  selectedColor: AppTheme.crimsonSoft,
                  onSelected: (_) => setState(() => _sub = 1),
                ),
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
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _load,
                  child: _sub == 0 ? _buildCommunities() : _buildReports(),
                ),
        ),
      ],
    );
  }

  Widget _buildCommunities() {
    if (_communities.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No communities found.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _communities.length,
      itemBuilder: (_, i) {
        final c = _communities[i];
        final frozen = c['isFrozen'] as bool? ?? false;
        final deleted = c['deletedAt'] != null;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c['name'] as String? ?? 'Community',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    MetricBadge(
                      label: deleted
                          ? 'DELETED'
                          : (frozen ? 'FROZEN' : 'ACTIVE'),
                      variant: deleted || frozen
                          ? BadgeVariant.warning
                          : BadgeVariant.success,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${c['memberCount'] ?? 0} / ${c['memberLimit'] ?? '--'} members • ${c['visibility'] ?? 'PUBLIC'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slateMuted,
                  ),
                ),
                if (!deleted) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _toggleFreeze(c),
                          child: Text(frozen ? 'Unfreeze' : 'Freeze'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _deleteComm(c),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.crimsonPrimary,
                          ),
                          child: const Text('Delete'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReports() {
    if (_reports.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No chat reports.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _reports.length,
      itemBuilder: (_, i) {
        final r = _reports[i];
        final status = r['status'] as String? ?? 'PENDING';
        final reason = r['reason'] as String? ?? 'Report';
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        reason,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    MetricBadge(
                      label: status,
                      variant: status == 'PENDING'
                          ? BadgeVariant.warning
                          : BadgeVariant.neutral,
                    ),
                  ],
                ),
                if (r['description'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    r['description'] as String,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
                if (status == 'PENDING' || status == 'UNDER_REVIEW') ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _resolveReport(
                            r,
                            'DISMISSED',
                            actionTaken: 'NONE',
                          ),
                          child: const Text('Dismiss'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _resolveReport(
                            r,
                            'RESOLVED',
                            actionTaken: 'WARN',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.crimsonPrimary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Resolve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
