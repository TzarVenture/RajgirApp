import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/certificate_model.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../media/media_screen.dart';
import '../runner/runner_invoice_screen.dart';
import '../runner/runner_splits_screen.dart';
import 'leaderboard_screen.dart';
import 'public_result.dart';

class ResultsScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const ResultsScreen({super.key, this.onSelectTab});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  RunnerRegistration? _registration;
  List<RaceCategory> _categories = const [];
  List<Map<String, dynamic>> _publishedRaces = [];
  List<Map<String, dynamic>> _searchResults = [];
  final _searchCtrl = TextEditingController();
  bool _searching = false;
  bool _hasSearched = false;
  bool _loading = true;

  /// The published results, or the runner's own registration, could not be read.
  bool _resultsFailed = false;
  Object? _searchError;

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
    var failed = false;

    try {
      final live = await ApiClient().getPublicEvents();
      cats = live;
    } catch (_) {
      if (RaceCategoryCatalog.isLive) cats = RaceCategoryCatalog.current;
    }

    try {
      final highlights = await ApiClient().getPublicResultsHighlights();
      final rawRaces = highlights['races'] as List? ?? const [];
      published = rawRaces
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
    } catch (_) {
      failed = true;
    }

    if (user?.role == ApiRole.RUNNER) {
      try {
        final status = await ApiClient().getRunnerMeStatus();
        reg = status.registration;
      } catch (_) {
        failed = true;
      }
    }

    if (mounted) {
      setState(() {
        _registration = reg;
        _categories = cats;
        _publishedRaces = published;
        _resultsFailed = failed;
        _loading = false;
      });
    }
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) {
      setState(() {
        _searchResults = [];
        _searchError = null;
        _hasSearched = false;
      });
      return;
    }
    // One letter would match nearly everybody; one digit can be a bib.
    if (q.length < 2 && int.tryParse(q) == null) {
      showSnack(context, 'Type at least two letters or your bib number.');
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
      _hasSearched = true;
    });
    try {
      final list = await ApiClient().searchPublicResults(q);
      if (mounted) setState(() => _searchResults = list);
    } catch (e) {
      if (mounted) {
        setState(() {
          _searchResults = [];
          _searchError = e;
        });
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _openLeaderboard(String distance, String title) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LeaderboardScreen(distance: distance, title: title),
        ),
      );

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
        ],
      ),
      body: _loading
          ? const SkeletonList(count: 3, height: 120)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_resultsFailed) ...[
                    ErrorState(
                      message: 'Results could not be loaded right now. Please try again in a moment.',
                      onRetry: _load,
                    ),
                    const SizedBox(height: 16),
                  ],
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
                  if (timed.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _sectionHeader(
                      Icons.sensors_rounded,
                      'RFID Timed Races',
                      '${timed.length} Events',
                    ),
                    const SizedBox(height: 10),
                    ...timed.map(_buildTimedCategoryCard),
                  ],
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
                _openLeaderboard(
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
            assetPath: 'assets/images/icon_3d_leaders.jpg',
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
            assetPath: 'assets/images/icon_3d_certs.jpg',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _hubTile(
            Icons.photo_library_outlined,
            'Photos',
            const Color(0xFF1D4ED8),
            () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MediaScreen(
                  raceDay: true,
                  // Straight to the runner's own photos once they have a result.
                  bib: _registration?.result == null
                      ? null
                      : _registration!.bibNumber,
                ),
              ),
            ),
            assetPath: 'assets/images/icon_3d_media.jpg',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _hubTile(
            Icons.videocam_outlined,
            'Videos',
            const Color(0xFF0F766E),
            () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const MediaScreen(raceDay: true, initialTab: 1),
              ),
            ),
            assetPath: 'assets/images/icon_3d_videos.jpg',
          ),
        ),
      ],
    );
  }

  Widget _hubTile(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap, {
    String? assetPath,
  }) {
    return Material(
      color: AppTheme.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: assetPath != null
                      ? Colors.white
                      : color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: assetPath != null
                      ? Border.all(
                          color: AppTheme.isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : AppTheme.borderLight.withValues(alpha: 0.7),
                        )
                      : null,
                ),
                clipBehavior: Clip.antiAlias,
                child: assetPath != null
                    ? Padding(
                        padding: const EdgeInsets.all(2),
                        child: Image.asset(
                          assetPath,
                          fit: BoxFit.contain,
                          cacheWidth: 160,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) =>
                              Icon(icon, size: 20, color: color),
                        ),
                      )
                    : Icon(icon, size: 20, color: color),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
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
          Icon(Icons.search_rounded, color: AppTheme.crimsonPrimary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _runSearch(),
              decoration: InputDecoration(
                hintText: 'Search results by runner name or bib...',
                border: InputBorder.none,
                isDense: true,
                hintStyle: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
              ),
            ),
          ),
          if (_hasSearched)
            IconButton(
              icon: Icon(
                Icons.clear_rounded,
                size: 18,
                color: AppTheme.coolGrey,
              ),
              onPressed: () {
                _searchCtrl.clear();
                setState(() {
                  _searchResults = [];
                  _searchError = null;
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
                borderRadius: BorderRadius.circular(12),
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
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResultsSection() {
    if (_searching) {
      return const SkeletonList(
        count: 3,
        height: 84,
        padding: EdgeInsets.symmetric(vertical: 8),
      );
    }
    if (_searchError != null) {
      return ErrorState(
        message: errorText(
          _searchError!,
          'Search is not available right now. Please try again in a moment.',
        ),
        onRetry: _runSearch,
      );
    }
    if (_searchResults.isEmpty) {
      return StatusCard(
        child: Text(
          'No published result matches your search. Results appear here once the organisers publish your race.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in _searchResults) ResultRow(row, showRace: true),
        if (_searchResults.length >= 25)
          Text(
            'Showing the first 25 matches. Add more of the name, or search by bib.',
            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
      ],
    );
  }

  Widget _buildPublishedRaceTile(Map<String, dynamic> race) {
    final distance = race['distance'] as String? ?? '';
    final title = race['title'] as String? ?? distance;
    final finishers = (race['finishers'] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        onTap: () => _openLeaderboard(distance, title),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.crimsonPrimary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                distance,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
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
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '$finishers official finishers',
                    style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.leaderboard_rounded,
              size: 18,
              color: AppTheme.crimsonPrimary,
            ),
          ],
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
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Text(
            pill,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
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
        color: AppTheme.darkPanel,
        borderRadius: BorderRadius.circular(16),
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
                  borderRadius: BorderRadius.circular(16),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Race Results',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Live after 21 Nov 2027',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.borderLight,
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
        ],
      ),
    );
  }

  Widget _previewTile(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: AppTheme.borderLight),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPublishedResult(RunnerRegistration reg) {
    final res = reg.result!;
    final finished = res.status == 'FINISHED';
    final tone = finished ? AppTheme.successGreen : AppTheme.stupaGoldDark;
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
                  color: tone.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.military_tech_rounded, color: tone, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  reg.distance,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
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
                  color: tone.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  resultStatusLabel(res.status),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: tone,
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
                  rankLabel(res.overallRank),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _rankCard(
                  Icons.person_rounded,
                  'Gender',
                  rankLabel(res.genderRank),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _rankCard(
                  Icons.groups_rounded,
                  'Category',
                  rankLabel(res.categoryRank),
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
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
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
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(
                        Icons.wb_sunny_outlined,
                        size: 12,
                        color: AppTheme.stupaGoldDark,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        c.formattedStartTime,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(
                        Icons.hourglass_bottom_rounded,
                        size: 12,
                        color: AppTheme.stupaGoldDark,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        c.formattedCutoff,
                        style: TextStyle(
                          fontSize: 12,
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
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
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
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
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
    final brackets = [
      _Bracket(
        'U18',
        'Junior',
        Icons.bolt_rounded,
        Color(0xFF1D4ED8),
        assetPath: 'assets/images/icon_3d_junior.jpg',
      ),
      _Bracket(
        '18–34',
        'Open',
        Icons.directions_run_rounded,
        AppTheme.crimsonPrimary,
        assetPath: 'assets/images/icon_3d_runner.jpg',
      ),
      _Bracket('35–54', 'Veterans', Icons.shield_outlined, Color(0xFF0F766E)),
      _Bracket(
        '55+',
        'Seniors',
        Icons.workspace_premium_outlined,
        AppTheme.stupaGoldDark,
        assetPath: 'assets/images/icon_3d_certs.jpg',
      ),
    ];

    return GridView(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        // Room for one line of age and two of label at any text size.
        mainAxisExtent: 26 + MediaQuery.textScalerOf(context).scale(64),
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: brackets
          .map(
            (b) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                children: [
                  b.assetPath != null
                      ? Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppTheme.isDark
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : AppTheme.borderLight.withValues(alpha: 0.7),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(2),
                            child: Image.asset(
                              b.assetPath!,
                              fit: BoxFit.contain,
                              cacheWidth: 160,
                              excludeFromSemantics: true,
                              errorBuilder: (_, _, _) =>
                                  IconTile(b.icon, color: b.color, size: 44),
                            ),
                          ),
                        )
                      : IconTile(b.icon, color: b.color, size: 44),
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
                            fontWeight: FontWeight.w600,
                            color: b.color,
                          ),
                        ),
                        Text(
                          b.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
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
        borderRadius: BorderRadius.circular(16),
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
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.crimsonPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w600,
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: AppTheme.stupaGoldDark),
          const SizedBox(height: 3),
          Text(
            val,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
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
  final String? assetPath;
  const _Bracket(
    this.age,
    this.label,
    this.icon,
    this.color, {
    this.assetPath,
  });
}
