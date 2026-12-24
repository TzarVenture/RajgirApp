import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show dayKey;
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'admin_charts.dart';
import 'admin_widgets.dart';

/// Key figures, queues that need a decision, and what happened recently.
class AdminOverviewTab extends StatefulWidget {
  /// Opens a section of the console by its id.
  final ValueChanged<String> onOpen;
  const AdminOverviewTab({super.key, required this.onOpen});

  @override
  State<AdminOverviewTab> createState() => _AdminOverviewTabState();
}

class _AdminOverviewTabState extends State<AdminOverviewTab> {
  final _api = ApiClient();
  bool _loading = true;
  String? _error;
  Json _overview = const {};
  Json _appeals = const {};
  Json _today = const {};
  List<Json> _feed = const [];
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Today's figures are an extra: the page still works without them.
  Future<Json> _loadToday() async {
    final day = dayKey(indiaTime(DateTime.now().toUtc().toIso8601String())!);
    try {
      return await _api.getAdminPaymentAnalytics({'from': day, 'to': day});
    } catch (_) {
      return const {};
    }
  }

  Future<void> _load() async {
    try {
      final (overview, appeals, feed, today) = await (
        _api.getAdminOverview(),
        _api.getAdminAppealsSummary(),
        _api.getAdminFeed(limit: 25),
        _loadToday(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _appeals = appeals;
        _today = today;
        _feed = feed.items;
        _unread = feed.unreadCount;
        _error = null;
      });
    } on ParallelWaitError<dynamic, dynamic> catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load the overview.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<BarPoint> _breakdown(String key, String label) => [
    for (final r in (_overview[key] as List?) ?? const [])
      (label: '${(r as Map)[label]}', value: asInt(r['count']), note: null),
  ];

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: SkeletonList(count: 4),
      );
    }
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    int n(String key) => asInt(_overview[key]);
    int appeal(String key) => asInt(_appeals[key]);
    final runners = n('totalRunners');
    final kits = runners - n('kitsCollectedCount');
    AdminFigure figure(String label, Object value, String section) =>
        (label: label, value: '$value', onTap: () => widget.onOpen(section));
    final figures = [
      figure('Runners', runners, 'runners'),
      if (_today.isNotEmpty)
        figure(
          'Registered today',
          asInt((_today['registrations'] as Map?)?['count']),
          'runners',
        ),
      figure('Revenue', formatInr(n('totalRevenue')), 'revenue'),
      if (_today.isNotEmpty)
        figure(
          'Received today',
          formatInr(((_today['totals'] as Map?)?['captured'] as num?) ?? 0),
          'revenue',
        ),
      figure('Kits to collect', kits < 0 ? 0 : kits, 'runners'),
      figure('Volunteers', n('totalVolunteers'), 'volunteers'),
      figure('Creators', n('totalInfluencers'), 'creators'),
      figure('Teams and groups', n('totalGroups'), 'applications'),
      figure('Open incidents', n('openIncidentsCount'), 'live'),
      if (n('runnersAwaitingRace') > 0)
        figure('Have not chosen a race', n('runnersAwaitingRace'), 'users'),
    ];
    final queues = [
      ('Applications', n('pendingApprovalsCount'), 'applications'),
      ('Late entry', appeal('lateEntry'), 'applications'),
      ('Runner limits', appeal('runnerLimit'), 'applications'),
      ('Community limits', appeal('communityLimit'), 'applications'),
      ('Member limits', appeal('memberLimit'), 'applications'),
      ('Volunteers asking again', appeal('volunteer'), 'applications'),
      ('Sponsor offers', appeal('sponsorOffers'), 'sponsors'),
    ].where((q) => q.$2 > 0).toList();
    final races = _breakdown('categoryBreakdown', 'distance');
    final shirts = _breakdown('tshirtBreakdown', 'size');
    final text = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AdminFigures(figures),
          const SizedBox(height: 24),
          Text('Waiting for a decision', style: text.titleLarge),
          const SizedBox(height: 8),
          if (queues.isEmpty)
            const StatusCard(child: Text('Nothing is waiting.'))
          else
            StatusCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final q in queues)
                    ListTile(
                      title: Text(q.$1),
                      trailing: Text('${q.$2}', style: text.titleMedium),
                      onTap: () => widget.onOpen(q.$3),
                    ),
                ],
              ),
            ),
          for (final (title, rows) in [
            ('Runners by race', races),
            ('T-shirt sizes', shirts),
          ])
            if (rows.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(title, style: text.titleLarge),
              const SizedBox(height: 8),
              RankedBars(rows: rows, format: (v) => '$v'),
            ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  _unread > 0
                      ? 'Recent activity ($_unread new)'
                      : 'Recent activity',
                  style: text.titleLarge,
                ),
              ),
              if (_unread > 0)
                TextButton(
                  onPressed: () async {
                    if (await runWithSnack(
                      context,
                      _api.markAdminFeedReadAll,
                    )) {
                      await _load();
                    }
                  },
                  child: const Text('Mark all read'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_feed.isEmpty)
            const StatusCard(child: Text('Nothing has happened yet.')),
          for (final item in _feed)
            AdminCard(
              title: '${item['title'] ?? ''}',
              status: item['isRead'] == false ? 'New' : null,
              statusColor: AppTheme.crimsonPrimary,
              facts: adminFacts([
                adminLabel(item['category']),
                formatInstant(item['createdAt']),
              ]),
              body: '${item['message'] ?? ''}',
            ),
        ],
      ),
    );
  }
}
