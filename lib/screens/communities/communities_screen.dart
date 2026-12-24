import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/community_model.dart';
import '../../models/user_model.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../chat/chat_live.dart';
import 'community_detail_screen.dart';
import 'community_forms.dart';

class CommunitiesScreen extends StatefulWidget {
  final Widget? titleOverride;
  const CommunitiesScreen({super.key, this.titleOverride});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  late final TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  StreamSubscription<ChatEvent>? _events;
  Timer? _refresh;

  List<ClubCommunity> _mine = const [];
  List<ClubCommunity> _explore = const [];
  CommunityQuota? _quota;
  int _page = 1;
  int _searchId = 0;
  bool _hasMore = false;
  bool _loadingMore = false;
  bool _searching = false;
  bool _loading = true;
  bool _organiser = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _load();
    // Answers, new requests and removals arrive live.
    _events = ChatLive.instance.events.listen((e) {
      if (!ChatLive.listChanges.contains(e.name)) return;
      _refresh?.cancel();
      _refresh = Timer(const Duration(milliseconds: 250), _refreshMine);
    });
  }

  @override
  void dispose() {
    _events?.cancel();
    _refresh?.cancel();
    _debounce?.cancel();
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Reads my communities and limit again without touching the search results.
  Future<void> _refreshMine() async {
    if (_loading) return;
    try {
      final mine = await _api.getMyCommunities();
      final quota = _organiser ? await _api.getCommunityQuota() : null;
      if (mounted) {
        setState(() {
          _mine = mine;
          _quota = quota;
        });
      }
    } catch (_) {
      // The page keeps what it has; pulling down tries again.
    }
  }

  Future<void> _load() async {
    try {
      final role = (await SessionStorage.getCachedUser())?.role;
      final organiser =
          role == ApiRole.TEAM_CAPTAIN ||
          role == ApiRole.SCHOOL_COORDINATOR ||
          role == ApiRole.CORPORATE_MANAGER;
      final results = await Future.wait<Object?>([
        _api.getMyCommunities(),
        _api.listCommunities(query: _searchCtrl.text),
        // Not needed to show the page, so a failure here only hides the limit.
        if (organiser)
          _api.getCommunityQuota().then<CommunityQuota?>(
            (q) => q,
            onError: (_) => null,
          ),
      ]);
      if (!mounted) return;
      final explore =
          results[1] as ({List<ClubCommunity> communities, bool hasMore});
      setState(() {
        _organiser = organiser;
        _mine = results[0] as List<ClubCommunity>;
        _explore = explore.communities;
        _hasMore = explore.hasMore;
        _page = 1;
        _quota = organiser ? results[2] as CommunityQuota? : null;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final message = errorText(e, 'Could not load the communities.');
      // Keep what is already on the page when only a refresh failed.
      if (_mine.isEmpty && _explore.isEmpty) {
        setState(() => _error = message);
      } else {
        showSnack(context, message, error: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    _debounce?.cancel();
    final id = ++_searchId;
    setState(() => _searching = true);
    try {
      final res = await _api.listCommunities(query: _searchCtrl.text);
      if (!mounted || id != _searchId) return;
      setState(() {
        _explore = res.communities;
        _hasMore = res.hasMore;
        _page = 1;
      });
    } catch (e) {
      if (mounted && id == _searchId) {
        showSnack(context, errorText(e), error: true);
      }
    } finally {
      if (mounted && id == _searchId) setState(() => _searching = false);
    }
  }

  Future<void> _more() async {
    if (_loadingMore) return;
    final id = _searchId;
    setState(() => _loadingMore = true);
    try {
      final res = await _api.listCommunities(
        query: _searchCtrl.text,
        page: _page + 1,
      );
      if (!mounted || id != _searchId) return;
      final known = _explore.map((c) => c.id).toSet();
      setState(() {
        _page++;
        _hasMore = res.hasMore;
        _explore = [
          ..._explore,
          ...res.communities.where((c) => !known.contains(c.id)),
        ];
      });
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _open(ClubCommunity c) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CommunityDetailScreen(community: c)),
    );
    if (mounted) await _load();
  }

  Future<void> _create() async {
    final quota = _quota;
    if (quota != null && quota.remaining <= 0) {
      if (quota.max < _mostCommunities) return _askForMore(quota);
      showSnack(
        context,
        'You already have the highest limit ($_mostCommunities). Delete a community to start another.',
      );
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CommunityFormScreen()),
    );
    if (saved == true && mounted) {
      showSnack(context, 'Community created.');
      _tabCtrl.animateTo(0);
      await _load();
    }
  }

  Future<void> _askForMore(CommunityQuota quota) async {
    final open = quota.appeal.isPending;
    final result = await askForLimit(
      context,
      title: open ? 'Edit your request' : 'Ask to own more communities',
      numberLabel: 'Communities you need',
      above: quota.max,
      max: _mostCommunities,
      initialNumber: open ? quota.appeal.requested : null,
      initialReason: open ? quota.appeal.reason ?? '' : '',
    );
    if (result == null || !mounted) return;
    if (await runWithSnack(
      context,
      () => _api.saveCommunityQuotaAppeal(
        requested: result.number,
        reason: result.reason,
        edit: open,
      ),
      success: 'Request sent to the organisers.',
    )) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    appBar: AppBar(
      title: widget.titleOverride ?? const Text('Communities'),
      bottom: TabBar(
        controller: _tabCtrl,
        tabs: [
          Tab(text: _mine.isEmpty ? 'Mine' : 'Mine (${_mine.length})'),
          const Tab(text: 'Explore'),
        ],
      ),
    ),
    floatingActionButton: _organiser && !_loading && _error == null
        ? FloatingActionButton.extended(
            heroTag: 'create-community',
            onPressed: _create,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create'),
          )
        : null,
    body: _loading
        ? const SkeletonList()
        : _error != null
        ? Center(
            child: SingleChildScrollView(
              child: ErrorState(
                message: _error!,
                onRetry: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _load();
                },
              ),
            ),
          )
        : TabBarView(
            controller: _tabCtrl,
            children: [_mineTab(), _exploreTab()],
          ),
  );

  Widget _mineTab() {
    final waiting = _mine.fold(0, (n, c) => n + c.pendingRequests);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          if (_quota != null) _quotaNote(_quota!),
          if (waiting > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '$waiting join request${waiting == 1 ? ' is' : 's are'} waiting for your answer.',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.warningOrange,
                ),
              ),
            ),
          if (_mine.isEmpty)
            EmptyState(
              icon: Icons.groups_outlined,
              title: 'You are not in a community yet',
              message: _organiser
                  ? 'Create one for your runners, or ask to join a club.'
                  : 'Ask to join a club to train and chat with its runners.',
              actionLabel: 'Explore communities',
              onAction: () => _tabCtrl.animateTo(1),
            ),
          for (final c in _mine) _card(c),
        ],
      ),
    );
  }

  /// The most communities an organiser can be given (same as the backend).
  static const _mostCommunities = 50;

  Widget _quotaNote(CommunityQuota q) {
    final small = Theme.of(context).textTheme.bodySmall;
    final appeal = q.appeal;
    final answer = switch (appeal.status) {
      'PENDING' =>
        'You asked to run ${appeal.requested} communities. The organisers will reply soon.',
      'APPROVED' => 'Your request was approved. Your limit is now ${q.max}.',
      'REJECTED' =>
        'Your request for ${appeal.requested} communities was declined. You can ask again with more detail.',
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You own ${q.used} of ${q.max} communities.', style: small),
          if (answer.isNotEmpty) Text(answer, style: small),
          if ((appeal.note ?? '').isNotEmpty)
            Text('Note from the organisers: ${appeal.note}', style: small),
          if (appeal.isPending)
            Wrap(
              children: [
                TextButton(
                  onPressed: () => _askForMore(q),
                  child: const Text('Edit request'),
                ),
                TextButton(
                  onPressed: () async {
                    if (await runWithSnack(
                      context,
                      _api.withdrawCommunityQuotaAppeal,
                      success: 'Request withdrawn.',
                    )) {
                      await _load();
                    }
                  },
                  child: const Text('Withdraw'),
                ),
              ],
            )
          else if (q.max >= _mostCommunities)
            Text(
              'You already have the highest limit ($_mostCommunities).',
              style: small,
            )
          else
            TextButton(
              onPressed: () => _askForMore(q),
              child: const Text('Ask for more'),
            ),
        ],
      ),
    );
  }

  Widget _exploreTab() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: TextField(
          controller: _searchCtrl,
          textInputAction: TextInputAction.search,
          maxLength: 60,
          onChanged: _onSearchChanged,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            hintText: 'Search by club or city',
            counterText: '',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _searchCtrl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      _search();
                    },
                  ),
          ),
        ),
      ),
      SizedBox(
        height: 2,
        child: _searching ? const LinearProgressIndicator(minHeight: 2) : null,
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            children: [
              if (_explore.isEmpty)
                EmptyState(
                  icon: Icons.search_off_rounded,
                  title: _searchCtrl.text.trim().isEmpty
                      ? 'No communities yet'
                      : 'Nothing found',
                  message: _searchCtrl.text.trim().isEmpty
                      ? 'New clubs appear here as they join.'
                      : 'Try another club name or city.',
                ),
              for (final c in _explore) _card(c),
              if (_hasMore)
                OutlinedButton(
                  onPressed: _loadingMore ? null : _more,
                  child: Text(_loadingMore ? 'Loading...' : 'Show more'),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _card(ClubCommunity c) {
    final label = switch (c.myStatus) {
      'OWNER' => 'Owner',
      'MEMBER' => c.myRole == 'ADMIN' ? 'Admin' : 'Member',
      'PENDING' => 'Requested',
      'REJECTED' => 'Declined',
      _ => null,
    };
    Widget chip(IconData icon, String text, [Color? color]) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color ?? AppTheme.slateMuted),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color ?? AppTheme.charcoalBody,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        onTap: () => _open(c),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: AppTheme.heroGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    c.name.isEmpty ? '?' : c.name.trim()[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          c.clubName,
                          c.city,
                          c.focus ?? '',
                        ].where((s) => s.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (label != null)
                  Flexible(
                    child: StatusPill(
                      label,
                      color: c.isMember
                          ? AppTheme.successGreen
                          : AppTheme.slateMuted,
                    ),
                  ),
              ],
            ),
            if (c.description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                c.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppTheme.charcoalBody,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                chip(
                  Icons.group_outlined,
                  '${c.memberCount} member${c.memberCount == 1 ? '' : 's'}',
                ),
                if ((c.groundName ?? '').isNotEmpty)
                  chip(Icons.place_outlined, c.groundName!),
                if (c.visibility == 'PRIVATE')
                  chip(Icons.lock_outline_rounded, 'Private'),
                if (c.adminsOnlyPost)
                  chip(Icons.campaign_outlined, 'Announcements'),
                if (c.isFull)
                  chip(Icons.block_rounded, 'Full', AppTheme.errorRed),
                if (c.frozen)
                  chip(
                    Icons.ac_unit_rounded,
                    'Frozen',
                    const Color(0xFF1D4ED8),
                  ),
                if (c.pendingRequests > 0)
                  chip(
                    Icons.person_add_alt_rounded,
                    '${c.pendingRequests} request${c.pendingRequests == 1 ? '' : 's'}',
                    AppTheme.warningOrange,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
