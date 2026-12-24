import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/race_entry_rules.dart' show istDay;
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'public_result.dart';

/// One race's official results, filtered by gender or age group, with a name or bib search
/// (website /results/leaderboards/[distance]).
class LeaderboardScreen extends StatefulWidget {
  final String distance;
  final String title;
  const LeaderboardScreen({
    super.key,
    required this.distance,
    required this.title,
  });

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final _search = TextEditingController();
  String? _gender;
  String? _ageGroup;
  String _q = '';

  List<Map<String, dynamic>>? _rows;
  Map<String, dynamic> _race = const {};
  List<String> _ageGroups = const [];
  int _total = 0;
  int _page = 1;
  Object? _error;
  bool _loadingMore = false;

  /// Answers to an earlier filter are thrown away.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _fetch(int page) =>
      ApiClient().getPublicLeaderboard(
        widget.distance,
        page: page,
        q: _q,
        gender: _gender,
        ageCategory: _ageGroup,
      );

  List<Map<String, dynamic>> _list(Map<String, dynamic> d) => [
    for (final r in (d['results'] as List?) ?? const [])
      (r as Map).cast<String, dynamic>(),
  ];

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _error = null;
      _rows = null;
      _loadingMore = false;
    });
    try {
      final d = await _fetch(1);
      if (!mounted || request != _request) return;
      setState(() {
        _rows = _list(d);
        _page = 1;
        _total = (d['total'] as num?)?.toInt() ?? _rows!.length;
        _race = ((d['race'] as Map?) ?? const {}).cast<String, dynamic>();
        _ageGroups = [
          for (final g in (d['ageCategories'] as List?) ?? const []) '$g',
        ];
      });
    } catch (e) {
      if (mounted && request == _request) setState(() => _error = e);
    }
  }

  Future<void> _more() async {
    final request = _request;
    setState(() => _loadingMore = true);
    await runWithSnack(context, () async {
      final rows = _list(await _fetch(_page + 1));
      if (request != _request) return;
      _page++;
      _rows = [...?_rows, ...rows];
      if (rows.isEmpty) _total = _rows!.length;
    });
    if (mounted && request == _request) setState(() => _loadingMore = false);
  }

  void _filter({String? gender, String? ageGroup}) {
    _gender = gender;
    _ageGroup = ageGroup;
    _load();
  }

  void _find() {
    final q = _search.text.trim();
    if (q == _q) return;
    _q = q;
    _load();
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
  );

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final note = '${_race['note'] ?? ''}'.trim();
    final published = istDay('${_race['publishedAt'] ?? ''}');
    final group =
        _ageGroup ??
        switch (_gender) {
          'M' => 'men',
          'F' => 'women',
          _ => null,
        };
    final small = TextStyle(fontSize: 13, color: AppTheme.slateMuted);
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: Text('${widget.distance} results')),
      body: RefreshIndicator(
        color: AppTheme.crimsonPrimary,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      [
                        widget.title,
                        if (published != null) 'published $published',
                      ].join(', '),
                      style: small,
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      StatusCard(
                        padding: const EdgeInsets.all(12),
                        backgroundColor: AppTheme.stupaGoldLight,
                        border: Border.all(color: AppTheme.stupaGoldBorder),
                        child: Text(
                          note,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.charcoalBody,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        _chip(
                          'Overall',
                          _gender == null && _ageGroup == null,
                          _filter,
                        ),
                        _chip(
                          'Men',
                          _gender == 'M',
                          () => _filter(gender: 'M'),
                        ),
                        _chip(
                          'Women',
                          _gender == 'F',
                          () => _filter(gender: 'F'),
                        ),
                        for (final g in _ageGroups)
                          _chip(g, _ageGroup == g, () => _filter(ageGroup: g)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _search,
                            maxLength: 60,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _find(),
                            decoration: const InputDecoration(
                              hintText: 'Name or bib',
                              counterText: '',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _find,
                          child: const Text('Find'),
                        ),
                      ],
                    ),
                    if (rows != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        '$_total ${_q.isEmpty ? '' : 'matching '}${_total == 1 ? 'runner' : 'runners'}${group == null ? '' : ' in $group'}. Positions use chip (net) time.',
                        style: small,
                      ),
                    ],
                    if (_error != null)
                      _error is ApiException &&
                              (_error as ApiException).statusCode == 404
                          ? const EmptyState(
                              icon: Icons.leaderboard_outlined,
                              title: 'Not published yet',
                              message: 'Results for this race appear here once the organisers publish them.',
                            )
                          : ErrorState(
                              message: errorText(
                                _error!,
                                'Please try again in a moment.',
                              ),
                              onRetry: _load,
                            )
                    else if (rows == null) ...[
                      const SizedBox(height: 16),
                      const SkeletonList(count: 6, height: 72),
                    ] else if (rows.isEmpty)
                      const EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No runners match',
                        message: 'Try another name, bib number or group.',
                      ),
                  ],
                ),
              ),
            ),
            if (rows != null && rows.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (_, i) => ResultRow(
                    rows[i],
                    rankField: _ageGroup != null
                        ? 'categoryRank'
                        : _gender != null
                        ? 'genderRank'
                        : 'overallRank',
                  ),
                ),
              ),
            if (rows != null && rows.isNotEmpty && rows.length < _total)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverToBoxAdapter(
                  child: CustomButton(
                    text: 'Show more (${rows.length} of $_total)',
                    variant: ButtonVariant.outline,
                    width: double.infinity,
                    isLoading: _loadingMore,
                    onPressed: _more,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
