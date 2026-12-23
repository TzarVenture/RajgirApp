import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/user_profile_menu_button.dart';
import '../media/media_screen.dart';
import '../runner/runner_invoice_screen.dart';
import '../runner/runner_splits_screen.dart';

class ResultsScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const ResultsScreen({super.key, this.onSelectTab});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  ApiUser? _user;
  RunnerRegistration? _registration;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  List<Map<String, dynamic>> _publishedRaces = [];
  List<Map<String, dynamic>> _searchResults = [];
  final _searchCtrl = TextEditingController();
  bool _searching = false;
  bool _hasSearched = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user =
        AuthProvider().currentUser ?? await SessionStorage.getCachedUser();
    RunnerRegistration? reg;
    List<RaceCategory> cats = _categories;
    List<Map<String, dynamic>> published = [];

    try {
      final live = await ApiClient().getPublicEvents();
      if (live.isNotEmpty) cats = live;
    } catch (_) {}

    try {
      final highlights = await ApiClient().getPublicResultsHighlights();
      final rawRaces = highlights['races'] as List? ?? const [];
      published = rawRaces
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
    } catch (_) {}

    if (user?.role == ApiRole.RUNNER) {
      try {
        final status = await ApiClient().getRunnerMeStatus();
        reg = status.registration;
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _user = user;
        _registration = reg;
        _categories = cats;
        _publishedRaces = published;
        _loading = false;
      });
    }
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) {
      setState(() {
        _searchResults = [];
        _hasSearched = false;
      });
      return;
    }
    setState(() {
      _searching = true;
      _hasSearched = true;
    });
    try {
      final list = await ApiClient().searchPublicResults(q);
      if (mounted) setState(() => _searchResults = list);
    } catch (_) {
      if (mounted) setState(() => _searchResults = []);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final timed = _categories.where((c) => c.isTimed).toList();
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Results'),
        actions: [
          NotificationsBellButton(
            onOpenChatTab: () => widget.onSelectTab?.call(2),
          ),
          UserProfileMenuButton(user: _user, onProfileChanged: _load),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_registration?.result != null)
                    _buildPublishedResult(_registration!)
                  else
                    _buildPreRaceResultsCard(),
                  const SizedBox(height: 16),
                  _buildPublicSearchBox(),
                  const SizedBox(height: 12),
                  _buildQuickHubStrip(),
                  if (_hasSearched) ...[
                    const SizedBox(height: 12),
                    _buildSearchResultsSection(),
                  ],
                  if (_publishedRaces.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sectionHeader(
                      Icons.leaderboard_rounded,
                      'Published Leaderboards',
                      '${_publishedRaces.length} Live',
                    ),
                    const SizedBox(height: 10),
                    ..._publishedRaces.map(_buildPublishedRaceTile),
                  ],
                  const SizedBox(height: 20),
                  _sectionHeader(
                    Icons.sensors_rounded,
                    'RFID Timed Races',
                    '${timed.length} Events',
                  ),
                  const SizedBox(height: 10),
                  ...timed.map(_buildTimedCategoryCard),
                  const SizedBox(height: 18),
                  _sectionHeader(
                    Icons.leaderboard_rounded,
                    'Age Brackets',
                    '4 Groups',
                  ),
                  const SizedBox(height: 10),
                  _buildAgeBracketsGrid(),
                ],
              ),
            ),
    );
  }

  Widget _buildQuickHubStrip() {
    return Row(
      children: [
        Expanded(
          child: _hubTile(
            Icons.leaderboard_rounded,
            'Leaders',
            AppTheme.crimsonPrimary,
            () {
              if (_publishedRaces.isNotEmpty) {
                final first = _publishedRaces.first;
                _openLeaderboardSheet(
                  first['distance'] as String? ?? '',
                  first['title'] as String? ?? 'Leaderboard',
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Official leaderboards publish after race day.',
                    ),
                  ),
                );
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _hubTile(
            Icons.workspace_premium_rounded,
            'Certs',
            AppTheme.stupaGoldDark,
            () {
              if (_registration != null) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        RunnerInvoiceScreen(registration: _registration!),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Certificates unlock after race day.'),
                  ),
                );
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _hubTile(
            Icons.photo_library_outlined,
            'Photos',
            const Color(0xFF1D4ED8),
            () {
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const MediaScreen()));
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _hubTile(
            Icons.videocam_outlined,
            'Videos',
            const Color(0xFF0F766E),
            () {
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const MediaScreen()));
            },
          ),
        ),
      ],
    );
  }

  Widget _hubTile(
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
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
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

  Widget _buildPublicSearchBox() {
    return StatusCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            color: AppTheme.crimsonPrimary,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _runSearch(),
              decoration: const InputDecoration(
                hintText: 'Search results by runner name or bib...',
                border: InputBorder.none,
                isDense: true,
                hintStyle: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
              ),
            ),
          ),
          if (_hasSearched)
            IconButton(
              icon: const Icon(
                Icons.clear_rounded,
                size: 18,
                color: AppTheme.coolGrey,
              ),
              onPressed: () {
                _searchCtrl.clear();
                setState(() {
                  _searchResults = [];
                  _hasSearched = false;
                });
              },
            ),
          ElevatedButton(
            onPressed: _searching ? null : _runSearch,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _searching
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    'Find',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResultsSection() {
    if (_searching) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
        ),
      );
    }
    if (_searchResults.isEmpty) {
      return const StatusCard(
        child: Text(
          'No published results matched your search.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
      );
    }
    return Column(
      children: _searchResults.map((row) {
        final name = row['name'] as String? ?? 'Runner';
        final bib = row['bib'] as String? ?? '--';
        final dist = row['distance'] as String? ?? '';
        final net = row['netTime'] as String? ?? '--:--';
        final rank = row['overallRank'];
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          child: StatusCard(
            onTap: () => _openPublicResultSheet(row['id'] as String?),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppTheme.crimsonSoft,
                  child: Text(
                    rank != null ? '#$rank' : '--',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Bib $bib • $dist',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  net,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppTheme.coolGrey,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPublishedRaceTile(Map<String, dynamic> race) {
    final distance = race['distance'] as String? ?? '';
    final title = race['title'] as String? ?? distance;
    final finishers = (race['finishers'] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        onTap: () => _openLeaderboardSheet(distance, title),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.crimsonPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                distance,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '$finishers official finishers',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.leaderboard_rounded,
              size: 18,
              color: AppTheme.crimsonPrimary,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPublicResultSheet(String? id) async {
    if (id == null || id.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => FutureBuilder<Map<String, dynamic>>(
        future: ApiClient().getPublicResultEntry(id),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 220,
              child: Center(
                child: CircularProgressIndicator(
                  color: AppTheme.crimsonPrimary,
                ),
              ),
            );
          }
          final d = snap.data;
          if (d == null || d.isEmpty) {
            return const SizedBox(
              height: 160,
              child: Center(child: Text('Could not load result details.')),
            );
          }
          final splits = (d['splits'] as List?) ?? const [];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d['name'] as String? ?? 'Runner',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Bib ${d['bib'] ?? '--'} • ${d['distance'] ?? ''} (${d['ageCategory'] ?? 'Open'})',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statBadge(
                        'Chip Time',
                        d['netTime'] as String? ?? '--:--',
                      ),
                      _statBadge(
                        'Gun Time',
                        d['gunTime'] as String? ?? '--:--',
                      ),
                      _statBadge(
                        'Overall',
                        d['overallRank'] != null
                            ? '#${d['overallRank']}'
                            : '--',
                      ),
                    ],
                  ),
                  if (splits.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Checkpoint Splits',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...splits.map((s) {
                      final m = (s as Map).cast<String, dynamic>();
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              m['label'] as String? ?? '',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              m['elapsed'] as String? ?? '--:--',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _statBadge(String label, String val) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 2),
        Text(
          val,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppTheme.crimsonPrimary,
          ),
        ),
      ],
    );
  }

  void _openLeaderboardSheet(String distance, String title) {
    String? gender;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          maxChildSize: 0.94,
          builder: (_, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$distance Leaderboard',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('All'),
                      selected: gender == null,
                      onSelected: (_) => setSheetState(() => gender = null),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('M'),
                      selected: gender == 'M',
                      onSelected: (_) => setSheetState(() => gender = 'M'),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: const Text('F'),
                      selected: gender == 'F',
                      onSelected: (_) => setSheetState(() => gender = 'F'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: ApiClient().getPublicLeaderboard(
                    distance,
                    gender: gender,
                  ),
                  builder: (_, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: AppTheme.crimsonPrimary,
                        ),
                      );
                    }
                    final rows = (snap.data?['results'] as List?) ?? const [];
                    if (rows.isEmpty) {
                      return const Center(
                        child: Text(
                          'No results found.',
                          style: TextStyle(color: AppTheme.slateMuted),
                        ),
                      );
                    }
                    return ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(14),
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final r = (rows[i] as Map).cast<String, dynamic>();
                        final rank = r['overallRank'] ?? (i + 1);
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: AppTheme.crimsonSoft,
                            child: Text(
                              '#$rank',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.crimsonPrimary,
                              ),
                            ),
                          ),
                          title: Text(
                            r['name'] as String? ?? 'Runner',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            'Bib ${r['bib'] ?? '--'} • ${r['gender'] ?? ''}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          trailing: Text(
                            r['netTime'] as String? ?? '--:--',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          onTap: () =>
                              _openPublicResultSheet(r['id'] as String?),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(IconData icon, String title, String pill) {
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
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Text(
            pill,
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

  Widget _buildPreRaceResultsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.2),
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
                  color: AppTheme.crimsonPrimary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.crimsonPrimary.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Race Results',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Live after 21 Nov 2027',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFCBD5E1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _previewTile(Icons.timer_rounded, 'Chip Time')),
              const SizedBox(width: 8),
              Expanded(child: _previewTile(Icons.flag_rounded, 'Gun Time')),
              const SizedBox(width: 8),
              Expanded(
                child: _previewTile(Icons.military_tech_rounded, 'Ranks'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _previewTile(Icons.workspace_premium_rounded, 'Cert'),
              ),
            ],
          ),
          if (_registration != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          RunnerSplitsScreen(registration: _registration!),
                    ),
                  );
                },
                icon: const Icon(Icons.timeline_rounded, size: 18),
                label: const Text(
                  'My Splits & Countdown',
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
        ],
      ),
    );
  }

  Widget _previewTile(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: const Color(0xFFCBD5E1)),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPublishedResult(RunnerRegistration reg) {
    final res = reg.result!;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.successGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.military_tech_rounded,
                  color: AppTheme.successGreen,
                  size: 24,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  reg.distance,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.successGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  res.status,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.successGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _timeBox(
                  Icons.timer_rounded,
                  'Net Chip',
                  res.formatSeconds(res.netTimeSeconds),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _timeBox(
                  Icons.flag_rounded,
                  'Gun Time',
                  res.formatSeconds(res.gunTimeSeconds),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _rankCard(
                  Icons.public_rounded,
                  'Overall',
                  '#${res.overallRank ?? '--'}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _rankCard(
                  Icons.person_rounded,
                  'Gender',
                  '#${res.genderRank ?? '--'}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _rankCard(
                  Icons.groups_rounded,
                  'Category',
                  '#${res.categoryRank ?? '--'}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.timeline_rounded, size: 17),
                  label: const Text('Splits'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RunnerSplitsScreen(registration: reg),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.workspace_premium_rounded, size: 17),
                  label: const Text('Certificate'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.crimsonPrimary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => RunnerInvoiceScreen(registration: reg),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimedCategoryCard(RaceCategory c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        child: Row(
          children: [
            Container(
              width: 58,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.crimsonSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: Text(
                  c.distance.replaceAll(' KM', 'K'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.crimsonPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.wb_sunny_outlined,
                        size: 12,
                        color: AppTheme.stupaGoldDark,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        c.formattedStartTime,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.hourglass_bottom_rounded,
                        size: 12,
                        color: AppTheme.stupaGoldDark,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        c.formattedCutoff,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.stupaGoldLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.sensors_rounded,
                    size: 13,
                    color: AppTheme.stupaGoldDark,
                  ),
                  SizedBox(width: 3),
                  Text(
                    'RFID',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.stupaGoldDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAgeBracketsGrid() {
    const brackets = [
      _Bracket('U18', 'Junior', Icons.bolt_rounded, Color(0xFF1D4ED8)),
      _Bracket(
        '18–34',
        'Open',
        Icons.directions_run_rounded,
        AppTheme.crimsonPrimary,
      ),
      _Bracket('35–54', 'Veterans', Icons.shield_outlined, Color(0xFF0F766E)),
      _Bracket(
        '55+',
        'Seniors',
        Icons.workspace_premium_outlined,
        AppTheme.stupaGoldDark,
      ),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.15,
      children: brackets
          .map(
            (b) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: b.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(b.icon, size: 18, color: b.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.age,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: b.color,
                          ),
                        ),
                        Text(
                          b.label,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _timeBox(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.crimsonSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: AppTheme.crimsonPrimary),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.crimsonPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: AppTheme.crimsonPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rankCard(IconData icon, String label, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.baseCanvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: AppTheme.stupaGoldDark),
          const SizedBox(height: 3),
          Text(
            val,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.slateMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Bracket {
  final String age;
  final String label;
  final IconData icon;
  final Color color;
  const _Bracket(this.age, this.label, this.icon, this.color);
}
