import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../models/community_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/ui.dart';
import '../auth/login_screen.dart';
import 'chat_channel_screen.dart';
import 'chat_live.dart';
import 'person_avatar.dart';

class ChatHubScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  final Widget? titleOverride;
  const ChatHubScreen({super.key, this.onSelectTab, this.titleOverride});

  @override
  State<ChatHubScreen> createState() => _ChatHubScreenState();
}

class _ChatHubScreenState extends State<ChatHubScreen> {
  List<ChatChannel> _channels = const [];
  List<ChatChannel> _directs = const [];
  ApiUser? _user;
  String _filter = 'ALL'; // ALL | CHANNELS | DIRECT
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  bool _isFetching = false;
  bool _signedIn = false;
  String? _error;

  final _live = ChatLive.instance;
  StreamSubscription<ChatEvent>? _events;
  Timer? _reload;

  /// The conversation on screen above this list: its messages are read as they arrive.
  String? _openId;
  Set<String> _online = {};
  final Map<String, Timer> _typing = {};

  @override
  void initState() {
    super.initState();
    AuthProvider().addListener(_onAuthChanged);
    _load();
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    _unlisten();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) _load();
  }

  void _unlisten() {
    _events?.cancel();
    _events = null;
    _reload?.cancel();
    for (final t in _typing.values) {
      t.cancel();
    }
    _typing.clear();
    _online = {};
  }

  void _onEvent(ChatEvent e) {
    if (!mounted) return;
    final data = e.data;
    final channelId = data['channelId'];
    switch (e.name) {
      case 'message:new':
        _onMessage(ChatMessage.fromJson(data));
      case 'typing':
        if (channelId is! String) return;
        _typing.remove(channelId)?.cancel();
        if (data['typing'] == true) {
          _typing[channelId] = Timer(const Duration(seconds: 5), () {
            _typing.remove(channelId);
            if (mounted) setState(() {});
          });
        }
        setState(() {});
      case 'presence:update':
        final id = data['userId'];
        if (id is! String) return;
        setState(
          () => data['online'] == true ? _online.add(id) : _online.remove(id),
        );
      case 'down':
        setState(() => _online = {});
      case 'channel:read':
        break;
      default:
        // Joined, left, removed or reconnected. Several of these can come together.
        if (e.name == 'ready') _askWhoIsOnline();
        _reload?.cancel();
        _reload = Timer(const Duration(milliseconds: 250), () => _load(true));
    }
  }

  Future<void> _askWhoIsOnline() async {
    final online = (await _live.request('presence:query', const {}))?['online'];
    if (mounted && online is List) {
      setState(() => _online = online.whereType<String>().toSet());
    }
  }

  void _onMessage(ChatMessage m) {
    final mine = m.senderId != null && m.senderId == _user?.id;
    _typing.remove(m.channelId)?.cancel();
    List<ChatChannel> moved(List<ChatChannel> list) {
      final i = list.indexWhere((c) => c.id == m.channelId);
      if (i < 0) return list;
      final open = _openId == m.channelId;
      return [
        list[i].withMessage(m, mine: mine, open: open),
        ...list.take(i),
        ...list.skip(i + 1),
      ];
    }

    setState(() {
      _channels = moved(_channels);
      _directs = moved(_directs);
    });
  }

  Future<void> _openChat(ChatChannel ch) async {
    _openId = ch.id;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ChatChannelScreen(channel: ch)),
    );
    _openId = null;
    if (mounted) await _load();
  }

  /// [quiet] reloads keep the list on screen when they fail.
  Future<void> _load([bool quiet = false]) async {
    if (_isFetching) return;
    _isFetching = true;

    try {
      final token = await SessionStorage.getAccessToken();
      final user =
          AuthProvider().currentUser ?? await SessionStorage.getCachedUser();
      if (token == null || token.isEmpty) {
        _unlisten();
        if (mounted) {
          setState(() {
            _user = null;
            _signedIn = false;
            _loading = false;
            _error = null;
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _user = user;
          _signedIn = true;
          if (_channels.isEmpty && _directs.isEmpty) {
            _loading = true;
          }
          _error = null;
        });
      }

      final res = await ApiClient().getChatChannels();
      if (mounted) {
        setState(() {
          _channels = res.channels;
          _directs = res.directs;
        });
        if (_events == null) {
          _events = _live.events.listen(_onEvent);
          if (_live.isLive) unawaited(_askWhoIsOnline());
        }
      }
    } on ApiException catch (e) {
      if (mounted && !quiet) setState(() => _error = e.message);
    } catch (_) {
      if (mounted && !quiet) {
        setState(() => _error = 'Failed to load chat channels.');
      }
    } finally {
      _isFetching = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredChannels = _channels.where((c) {
      if (_filter == 'DIRECT') return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          (c.lastMessageBody ?? '').toLowerCase().contains(q);
    }).toList();

    final filteredDirects = _directs.where((c) {
      if (_filter == 'CHANNELS') return false;
      if (q.isEmpty) return true;
      final name = (c.peerName ?? c.name).toLowerCase();
      return name.contains(q) ||
          (c.lastMessageBody ?? '').toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: widget.titleOverride ?? const Text('Chat'),
        actions: [
          if (_signedIn) ...[
            NotificationsBellButton(
              onOpenChatTab: () => widget.onSelectTab?.call(2),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) {
                if (v == 'blocked') _openBlockedSheet();
                if (v == 'refresh') _load();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'blocked', child: Text('Blocked people')),
                PopupMenuItem(value: 'refresh', child: Text('Refresh chats')),
              ],
            ),
          ],
        ],
      ),
      floatingActionButton: _signedIn
          ? FloatingActionButton.extended(
              onPressed: _openFindPeopleSheet,
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.edit_outlined, size: 19),
              label: const Text(
                'New Chat',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            )
          : null,
      body: _loading
          ? Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : !_signedIn
          ? _buildSignInPrompt()
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.errorRed),
                    ),
                    const SizedBox(height: 12),
                    CustomButton(text: 'Retry', onPressed: _load),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: AppTheme.crimsonPrimary,
              onRefresh: () => _load(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                children: [
                  // Search Input
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search chats or messages...',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppTheme.slateMuted,
                      ),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () =>
                                  setState(() => _searchCtrl.clear()),
                            )
                          : null,
                      filled: true,
                      fillColor: AppTheme.surfaceElevated,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: AppTheme.borderLight),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: AppTheme.borderLight),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Filter Tabs
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _filterPill(
                        'ALL',
                        'All (${_channels.length + _directs.length})',
                      ),
                      _filterPill('CHANNELS', 'Channels (${_channels.length})'),
                      _filterPill('DIRECT', 'Direct (${_directs.length})'),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (filteredChannels.isNotEmpty) ...[
                    _sectionLabel('Channels'),
                    const SizedBox(height: 8),
                    _buildGroupedList(filteredChannels),
                    const SizedBox(height: 18),
                  ],

                  if (filteredDirects.isNotEmpty) ...[
                    _sectionLabel('Direct messages'),
                    const SizedBox(height: 8),
                    _buildGroupedList(filteredDirects),
                  ],

                  if (filteredChannels.isEmpty && filteredDirects.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 42,
                        horizontal: 20,
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 42,
                            color: AppTheme.coolGrey,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'No conversations found',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tap New Chat to message another participant.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.slateMuted,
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

  Widget _filterPill(String key, String label) {
    final active = _filter == key;
    return Material(
      color: active ? AppTheme.inkSurface : AppTheme.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => setState(() => _filter = key),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? AppTheme.obsidianHeadings : AppTheme.borderLight,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : AppTheme.charcoalBody,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppTheme.slateMuted,
      ),
    );
  }

  Widget _buildGroupedList(List<ChatChannel> items) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List.generate(items.length, (i) {
          return Column(
            children: [
              _buildChannelRow(items[i]),
              if (i < items.length - 1)
                Divider(height: 1, indent: 68, color: AppTheme.borderLight),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildChannelRow(ChatChannel ch) {
    final isDirect = ch.kind == 'DIRECT';
    final isCommunity = ch.kind == 'COMMUNITY';
    final title = isDirect ? (ch.peerName ?? ch.name) : ch.name;
    final subtitle = isDirect && _typing.containsKey(ch.id)
        ? 'typing...'
        : ch.lastMessageAt != null
        ? '${ch.lastMessageMine ? 'You: ' : ''}${ch.lastMessageBody ?? 'Message removed'}'
        : ch.description ??
              (isDirect ? 'Tap to start chatting' : 'Marathon channel');
    final timeText = _formatTime(ch.lastMessageAt);

    return InkWell(
      onTap: () => _openChat(ch),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            if (isDirect)
              PersonAvatar(
                name: title,
                url: ch.peerAvatarUrl,
                radius: 22,
                online: _online.contains(ch.peerId),
              )
            else
              CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.inputFill,
                child: Icon(
                  isCommunity ? Icons.groups_rounded : Icons.tag_rounded,
                  size: 20,
                  color: AppTheme.charcoalBody,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: ch.unread > 0
                                ? FontWeight.w600
                                : FontWeight.w600,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                      ),
                      if (timeText.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          timeText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: ch.unread > 0
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: ch.unread > 0
                                ? AppTheme.crimsonPrimary
                                : AppTheme.coolGrey,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: ch.unread > 0
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: ch.unread > 0
                                ? AppTheme.obsidianHeadings
                                : AppTheme.slateMuted,
                          ),
                        ),
                      ),
                      if (ch.unread > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.crimsonPrimary,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '${ch.unread}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final m = dt.minute.toString().padLeft(2, '0');
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      return '$h:$m $ampm';
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }

  Widget _buildSignInPrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.crimsonSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chat_bubble_outline_rounded,
                size: 52,
                color: AppTheme.crimsonPrimary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Sign In to Join Chat',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Connect with fellow Rajgir Marathon runners, join club communities, and chat in real time.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.slateMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            CustomButton(
              text: 'Sign In',
              width: double.infinity,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LoginScreen(
                      onLoginSuccess: () {
                        Navigator.of(context).pop();
                        _load();
                      },
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFindPeopleSheet() async {
    final person = await showAppSheet<ChatPerson>(
      context,
      title: 'New chat',
      builder: (_) => const _FindPeople(),
    );
    if (person == null || !mounted) return;
    try {
      final channelId = await ApiClient().openDirectChat(person.id);
      if (!mounted) return;
      await _openChat(
        ChatChannel(
          id: channelId,
          kind: 'DIRECT',
          name: person.name,
          canPost: true,
          unread: 0,
          peerId: person.id,
          peerName: person.name,
          peerAvatarUrl: person.avatarUrl,
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _openBlockedSheet() async {
    final List<ChatPerson> blocked;
    try {
      blocked = await ApiClient().getBlockedChatPeople();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
      return;
    }
    if (!mounted) return;
    final person = await showAppSheet<ChatPerson>(
      context,
      title: 'Blocked people',
      builder: (ctx) => blocked.isEmpty
          ? const EmptyState(
              icon: Icons.block_rounded,
              title: 'You have not blocked anyone',
            )
          : Column(
              children: [
                for (final b in blocked)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: PersonAvatar(name: b.name, url: b.avatarUrl),
                    title: Text(b.name),
                    trailing: TextButton(
                      onPressed: () => Navigator.pop(ctx, b),
                      child: const Text('Unblock'),
                    ),
                  ),
              ],
            ),
    );
    if (person == null || !mounted) return;
    await runWithSnack(
      context,
      () => ApiClient().unblockChatPerson(person.id),
      success: '${person.name} is unblocked.',
    );
    _load();
  }
}

/// Search for a participant by name; pops the person tapped.
class _FindPeople extends StatefulWidget {
  const _FindPeople();

  @override
  State<_FindPeople> createState() => _FindPeopleState();
}

class _FindPeopleState extends State<_FindPeople> {
  Timer? _debounce;
  int _searchId = 0;
  List<ChatPerson>? _people;
  bool _searching = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    final id = ++_searchId;
    final q = text.trim();
    if (q.length < 2) {
      setState(() {
        _people = null;
        _searching = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      setState(() => _searching = true);
      try {
        final people = await ApiClient().searchChatPeople(q);
        if (!mounted || id != _searchId) return;
        setState(() {
          _people = people;
          _error = null;
        });
      } catch (e) {
        if (mounted && id == _searchId) setState(() => _error = errorText(e));
      } finally {
        if (mounted && id == _searchId) setState(() => _searching = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final people = _people;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          autofocus: true,
          maxLength: 60,
          onChanged: _onChanged,
          decoration: const InputDecoration(
            hintText: 'Search by name',
            counterText: '',
            prefixIcon: Icon(Icons.search_rounded, size: 20),
          ),
        ),
        const SizedBox(height: 8),
        if (_searching) const LinearProgressIndicator(minHeight: 2),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(_error!, style: TextStyle(color: AppTheme.errorRed)),
          )
        else if (people == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Type at least two letters.'),
          )
        else if (people.isEmpty)
          const EmptyState(
            icon: Icons.person_search_rounded,
            title: 'Nobody found',
            message: 'Check the spelling or try another name.',
          )
        else
          for (final p in people)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: PersonAvatar(name: p.name, url: p.avatarUrl),
              title: Text(p.name),
              subtitle: p.role == null
                  ? null
                  : Text(p.role!.replaceAll('_', ' ').toLowerCase()),
              onTap: () => Navigator.pop(context, p),
            ),
      ],
    );
  }
}
