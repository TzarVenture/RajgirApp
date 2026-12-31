import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../widgets/ui.dart';
import '../chat/person_avatar.dart';

typedef _Json = Map<String, dynamic>;

const Map<String, Color> _statusColors = {
  'red': Color(0xFFE31B23),
  'gold': Color(0xFFC78A12),
  'green': Color(0xFF15803D),
  'blue': Color(0xFF1D4ED8),
  'purple': Color(0xFF7C3AED),
  'ink': Color(0xFF0F172A),
};

/// Runner connections & 24-hour statuses (website `/dashboard/runner/connect` & `/status`).
/// Available only to `RUNNER` accounts.
class RunnerConnectScreen extends StatefulWidget {
  const RunnerConnectScreen({super.key});

  @override
  State<RunnerConnectScreen> createState() => _RunnerConnectScreenState();
}

class _RunnerConnectScreenState extends State<RunnerConnectScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  late final TabController _tabs;
  final _searchCtrl = TextEditingController();

  _Json _summary = const {};
  List<_Json> _connected = [];
  List<_Json> _requests = [];
  List<_Json> _sent = [];
  List<_Json> _suggestions = [];
  List<_Json> _searchResults = [];
  List<_Json> _myStatuses = [];
  List<_Json> _statusPeople = [];
  bool _loading = true;
  bool _searching = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<_Json> _people(Object? raw) => (raw as List? ?? const [])
      .whereType<Map>()
      .map((e) => e.cast<String, dynamic>())
      .toList();

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([
        _api.getConnectionsSummary(),
        _api.getConnectionsList('connections'),
        _api.getConnectionsList('requests'),
        _api.getConnectionsList('sent'),
        _api.getConnectionSuggestions(),
        _api.getStatuses(),
      ]);
      if (!mounted) return;
      final st = res[5];
      setState(() {
        _summary = res[0];
        _connected = _people(res[1]['people']);
        _requests = _people(res[2]['people']);
        _sent = _people(res[3]['people']);
        _suggestions = _people(res[4]['people']);
        _myStatuses = _people(st['mine']);
        _statusPeople = _people(st['people']);
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = errorText(e, 'Could not load connections.'));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _search(String q) async {
    final trimmed = q.trim();
    if (trimmed.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    setState(() => _searching = true);
    try {
      final res = await _api.searchRunners(trimmed);
      if (mounted) setState(() => _searchResults = _people(res['people']));
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(e, 'Search failed.'), error: true);
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _run(Future<void> Function() action, String okMsg) async {
    final ok = await runWithSnack(context, action, success: okMsg);
    if (ok && mounted) await _loadAll();
  }

  Future<void> _showBlocked() async {
    try {
      final res = await _api.getBlockedRunners();
      final blocked = _people(res['people']);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppTheme.surfaceElevated,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Blocked runners',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (blocked.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(child: Text('No blocked runners.')),
                  )
                else
                  for (final p in blocked)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: PersonAvatar(
                        name: '${p['name'] ?? 'Runner'}',
                        url: p['avatarUrl'] as String?,
                        radius: 18,
                      ),
                      title: Text('${p['name'] ?? 'Runner'}'),
                      trailing: TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _run(
                            () => _api.unblockRunner('${p['id']}'),
                            'Unblocked.',
                          );
                        },
                        child: const Text('Unblock'),
                      ),
                    ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not load blocked list.'),
          error: true,
        );
      }
    }
  }

  Future<void> _openStatusComposer() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _StatusComposerSheet(),
    );
    if (created == true && mounted) {
      showSnack(context, 'Status shared for 24 hours.');
      await _loadAll();
    }
  }

  Future<void> _openStatusViewer({
    required String ownerName,
    String? avatarUrl,
    required List<_Json> statuses,
    required bool isMine,
  }) async {
    if (statuses.isEmpty) return;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _StatusViewerDialog(
        ownerName: ownerName,
        avatarUrl: avatarUrl,
        statuses: statuses,
        isMine: isMine,
      ),
    );
    if (changed == true && mounted) await _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final reqCount =
        (_summary['requests'] as num?)?.toInt() ?? _requests.length;
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Connect & Status'),
        actions: [
          IconButton(
            tooltip: 'Blocked runners',
            icon: const Icon(Icons.block_outlined),
            onPressed: _showBlocked,
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'Connected (${_connected.length})'),
            Tab(text: reqCount > 0 ? 'Requests ($reqCount)' : 'Requests'),
            const Tab(text: 'Suggestions'),
            const Tab(text: 'Search'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openStatusComposer,
        backgroundColor: AppTheme.crimsonPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_circle_outline_rounded),
        label: const Text('Add status'),
      ),
      body: Column(
        children: [
          _statusStrip(),
          Divider(height: 1, color: AppTheme.borderLight),
          Expanded(
            child: _loading
                ? const SkeletonList(count: 4, height: 76)
                : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [ErrorState(message: _error!, onRetry: _loadAll)],
                  )
                : TabBarView(
                    controller: _tabs,
                    children: [
                      _connectedTab(),
                      _requestsTab(),
                      _suggestionsTab(),
                      _searchTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _statusStrip() {
    return Container(
      color: AppTheme.surfaceElevated,
      height: 104,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        children: [
          // My status circle
          _statusAvatar(
            label: _myStatuses.isEmpty ? 'Add status' : 'My status',
            name: 'Me',
            hasRing: _myStatuses.isNotEmpty,
            ringColor: AppTheme.crimsonPrimary,
            badgeAdd: _myStatuses.isEmpty,
            onTap: _myStatuses.isEmpty
                ? _openStatusComposer
                : () => _openStatusViewer(
                    ownerName: 'My status',
                    statuses: _myStatuses,
                    isMine: true,
                  ),
          ),
          for (final g in _statusPeople) ...[
            Builder(
              builder: (_) {
                final person =
                    (g['person'] as Map?)?.cast<String, dynamic>() ?? const {};
                final statuses = _people(g['statuses']);
                final hasUnseen = g['hasUnseen'] == true;
                return _statusAvatar(
                  label: '${person['name'] ?? 'Runner'}',
                  name: '${person['name'] ?? 'Runner'}',
                  url: person['avatarUrl'] as String?,
                  hasRing: true,
                  ringColor: hasUnseen
                      ? AppTheme.crimsonPrimary
                      : AppTheme.coolGrey,
                  onTap: () => _openStatusViewer(
                    ownerName: '${person['name'] ?? 'Runner'}',
                    avatarUrl: person['avatarUrl'] as String?,
                    statuses: statuses,
                    isMine: false,
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusAvatar({
    required String label,
    required String name,
    String? url,
    required bool hasRing,
    required Color ringColor,
    bool badgeAdd = false,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        width: 66,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: hasRing ? ringColor : AppTheme.borderLight,
                      width: hasRing ? 2.2 : 1,
                    ),
                  ),
                  child: PersonAvatar(name: name, url: url, radius: 22),
                ),
                if (badgeAdd)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppTheme.crimsonPrimary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _connectedTab() => RefreshIndicator(
    onRefresh: _loadAll,
    child: _connected.isEmpty
        ? ListView(
            padding: const EdgeInsets.all(24),
            children: const [
              EmptyState(
                icon: Icons.people_outline_rounded,
                title: 'No connections yet',
                message: 'Check Suggestions or Search to connect with fellow runners.',
              ),
            ],
          )
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
            itemCount: _connected.length,
            itemBuilder: (_, i) => _personCard(_connected[i], 'CONNECTED'),
          ),
  );

  Widget _requestsTab() => RefreshIndicator(
    onRefresh: _loadAll,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
      children: [
        if (_requests.isEmpty && _sent.isEmpty)
          const EmptyState(
            icon: Icons.mark_email_read_outlined,
            title: 'No waiting requests',
            message: 'New connection requests will appear here.',
          ),
        if (_requests.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Waiting for your answer',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          for (final p in _requests) _personCard(p, 'INCOMING'),
        ],
        if (_sent.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              'Requests you sent',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
          for (final p in _sent) _personCard(p, 'SENT'),
        ],
      ],
    ),
  );

  Widget _suggestionsTab() => RefreshIndicator(
    onRefresh: _loadAll,
    child: _suggestions.isEmpty
        ? ListView(
            padding: const EdgeInsets.all(24),
            children: const [
              EmptyState(
                icon: Icons.explore_outlined,
                title: 'No suggestions right now',
                message: 'Join a community to meet runners training for the same race.',
              ),
            ],
          )
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
            itemCount: _suggestions.length,
            itemBuilder: (_, i) => _personCard(_suggestions[i], 'SUGGESTION'),
          ),
  );

  Widget _searchTab() => ListView(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
    children: [
      TextField(
        controller: _searchCtrl,
        textInputAction: TextInputAction.search,
        onSubmitted: _search,
        decoration: InputDecoration(
          hintText: 'Search runners by name…',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(
            onPressed: () => _search(_searchCtrl.text),
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (_searching)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        )
      else if (_searchResults.isEmpty && _searchCtrl.text.trim().isNotEmpty)
        const EmptyState(
          icon: Icons.person_search_outlined,
          title: 'No runners found',
          message: 'Try a different name.',
        )
      else
        for (final p in _searchResults)
          _personCard(p, '${p['connection'] ?? 'NONE'}'),
    ],
  );

  Widget _personCard(_Json p, String state) {
    final id = '${p['id']}';
    final name = '${p['name'] ?? 'Runner'}';
    final shared = (p['sharedCommunities'] as List? ?? const [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .join(', ');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          PersonAvatar(name: name, url: p['avatarUrl'] as String?, radius: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (shared.isNotEmpty)
                  Text(
                    'In $shared',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (state == 'INCOMING') ...[
            FilledButton(
              onPressed: () => _run(
                () => _api.acceptConnectionRequest(id),
                'Connected with $name.',
              ),
              child: const Text('Accept'),
            ),
            IconButton(
              tooltip: 'Decline',
              onPressed: () => _run(
                () => _api.declineConnectionRequest(id),
                'Request declined.',
              ),
              icon: const Icon(Icons.close_rounded),
            ),
          ] else if (state == 'SENT') ...[
            OutlinedButton(
              onPressed: () =>
                  _run(() => _api.disconnectRunner(id), 'Request cancelled.'),
              child: const Text('Cancel'),
            ),
          ] else if (state == 'CONNECTED') ...[
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'remove') {
                  _run(() => _api.disconnectRunner(id), 'Disconnected.');
                } else if (v == 'block') {
                  _run(() => _api.blockRunner(id), '$name blocked.');
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'remove', child: Text('Disconnect')),
                PopupMenuItem(value: 'block', child: Text('Block')),
              ],
            ),
          ] else ...[
            FilledButton(
              onPressed: () => _run(
                () => _api.sendConnectionRequest(id),
                'Request sent to $name.',
              ),
              child: const Text('Connect'),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusComposerSheet extends StatefulWidget {
  const _StatusComposerSheet();

  @override
  State<_StatusComposerSheet> createState() => _StatusComposerSheetState();
}

class _StatusComposerSheetState extends State<_StatusComposerSheet> {
  final _ctrl = TextEditingController();
  String _bg = 'red';
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _shareText() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await ApiClient().createTextStatus(body: text, background: _bg);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(
          context,
          errorText(e, 'Could not share status.'),
          error: true,
        );
      }
    }
  }

  Future<void> _sharePhoto() async {
    if (_busy) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1400,
      maxHeight: 1400,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await picked.readAsBytes();
      await ApiClient().createMediaStatus(
        bytes: bytes,
        filename: picked.name,
        body: _ctrl.text.trim(),
        background: _bg,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, errorText(e, 'Could not share photo.'), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _statusColors[_bg] ?? AppTheme.crimsonPrimary;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Share a 24-hour status',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: TextField(
              controller: _ctrl,
              maxLength: 500,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 16),
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'Share a training update…',
                hintStyle: TextStyle(color: Colors.white70),
                counterStyle: TextStyle(color: Colors.white70),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final entry in _statusColors.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    onTap: () => setState(() => _bg = entry.key),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: entry.value,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _bg == entry.key
                              ? Colors.white
                              : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _sharePhoto,
                icon: const Icon(Icons.photo_outlined, size: 18),
                label: const Text('Photo'),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _busy ? null : _shareText,
                child: Text(_busy ? 'Sharing…' : 'Share text'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusViewerDialog extends StatefulWidget {
  final String ownerName;
  final String? avatarUrl;
  final List<_Json> statuses;
  final bool isMine;

  const _StatusViewerDialog({
    required this.ownerName,
    this.avatarUrl,
    required this.statuses,
    required this.isMine,
  });

  @override
  State<_StatusViewerDialog> createState() => _StatusViewerDialogState();
}

class _StatusViewerDialogState extends State<_StatusViewerDialog> {
  int _idx = 0;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _markSeen();
  }

  Future<void> _markSeen() async {
    if (widget.isMine) return;
    final id = '${widget.statuses[_idx]['id'] ?? ''}';
    if (id.isEmpty) return;
    try {
      await ApiClient().markStatusSeen(id);
      _changed = true;
    } catch (_) {}
  }

  Future<void> _deleteCurrent() async {
    final id = '${widget.statuses[_idx]['id'] ?? ''}';
    try {
      await ApiClient().deleteStatus(id);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          errorText(e, 'Could not delete status.'),
          error: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.statuses[_idx];
    final bg =
        _statusColors['${s['background'] ?? 'ink'}'] ?? const Color(0xFF0F172A);
    final mediaUrl = '${s['mediaUrl'] ?? ''}';
    final body = '${s['body'] ?? ''}';
    final views = (s['viewCount'] as num?)?.toInt() ?? 0;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PersonAvatar(
                  name: widget.ownerName,
                  url: widget.avatarUrl,
                  radius: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.ownerName} (${_idx + 1}/${widget.statuses.length})',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (widget.isMine)
                  IconButton(
                    tooltip: 'Delete status',
                    onPressed: _deleteCurrent,
                    icon: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                IconButton(
                  onPressed: () => Navigator.pop(context, _changed),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (mediaUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  mediaUrl,
                  height: 260,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 120,
                    child: Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ),
              ),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: _idx > 0
                      ? () {
                          setState(() => _idx--);
                          _markSeen();
                        }
                      : null,
                  child: const Text(
                    'Prev',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                if (widget.isMine)
                  Text(
                    '$views ${views == 1 ? 'view' : 'views'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                TextButton(
                  onPressed: _idx < widget.statuses.length - 1
                      ? () {
                          setState(() => _idx++);
                          _markSeen();
                        }
                      : () => Navigator.pop(context, _changed),
                  child: Text(
                    _idx < widget.statuses.length - 1 ? 'Next' : 'Done',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
