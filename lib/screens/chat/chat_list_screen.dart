import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/chat/chat_socket_service.dart';
import '../../core/errors/api_exception.dart';
import '../../models/chat_models.dart';
import '../../widgets/status_card.dart';
import 'chat_room_screen.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final _socket = ChatSocketService();
  List<ChatChannel> _channels = [];
  List<ChatChannel> _directs = [];
  final Set<String> _onlineUsers = {};
  bool _loading = true;
  String? _error;
  final List<StreamSubscription> _subs = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _loadChannels();
    await _socket.connect();
    final online = await _socket.queryPresence();
    if (mounted) {
      setState(() {
        _onlineUsers
          ..clear()
          ..addAll(online);
      });
    }

    _subs.addAll([
      _socket.onPresenceUpdate.listen((ev) {
        if (!mounted) return;
        setState(() {
          if (ev.online) {
            _onlineUsers.add(ev.userId);
          } else {
            _onlineUsers.remove(ev.userId);
          }
        });
      }),
      _socket.onMessageNew.listen((_) => _loadChannels(silent: true)),
      _socket.onChannelNew.listen((_) => _loadChannels(silent: true)),
    ]);
  }

  Future<void> _loadChannels({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await ApiClient().getChatChannels();
      if (!mounted) return;
      setState(() {
        _channels = res.channels;
        _directs = res.directs;
      });
    } on ApiException catch (e) {
      if (mounted && !silent) setState(() => _error = e.message);
    } catch (_) {
      if (mounted && !silent) setState(() => _error = 'Could not load chat channels.');
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  Future<void> _openRoom(ChatChannel channel) async {
    final peerId = channel.peer?.id;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatRoomScreen(
          channel: channel,
          peerOnline: peerId != null && _onlineUsers.contains(peerId),
        ),
      ),
    );
    _loadChannels(silent: true);
  }

  void _openBlockedSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.baseCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _BlockedUsersSheet(
        onChanged: () => _loadChannels(silent: true),
      ),
    );
  }

  void _openNewDirectSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.baseCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _PeopleSearchSheet(
        onSelect: (person) async {
          Navigator.pop(ctx);
          try {
            final channelId = await ApiClient().openDirectChat(person.id);
            await _loadChannels(silent: true);
            if (!mounted) return;
            final found = _directs.where((d) => d.id == channelId).firstOrNull ??
                ChatChannel(
                  id: channelId,
                  kind: 'DIRECT',
                  name: person.name,
                  canPost: true,
                  unread: 0,
                  peer: ChatPeer(id: person.id, name: person.name),
                );
            _openRoom(found);
          } on ApiException catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
            }
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Community & Direct Chat'),
        actions: [
          IconButton(
            tooltip: 'Blocked Users',
            icon: const Icon(Icons.block_rounded),
            onPressed: _openBlockedSheet,
          ),
          IconButton(
            tooltip: 'New Direct Message',
            icon: const Icon(Icons.person_add_alt_1_rounded),
            onPressed: _openNewDirectSheet,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewDirectSheet,
        backgroundColor: AppTheme.crimsonPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
        label: const Text('New Chat', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.slateMuted)),
                        const SizedBox(height: 12),
                        ElevatedButton(onPressed: _loadChannels, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _loadChannels,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
                    children: [
                      const Text(
                        'Channels',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.slateMuted),
                      ),
                      const SizedBox(height: 8),
                      if (_channels.isEmpty)
                        const StatusCard(
                          child: Text('No group channels available.', style: TextStyle(color: AppTheme.slateMuted)),
                        )
                      else
                        ..._channels.map((c) => _buildChannelTile(c)),
                      const SizedBox(height: 20),
                      const Text(
                        'Direct Messages',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.slateMuted),
                      ),
                      const SizedBox(height: 8),
                      if (_directs.isEmpty)
                        StatusCard(
                          onTap: _openNewDirectSheet,
                          child: const Row(
                            children: [
                              Icon(Icons.forum_outlined, color: AppTheme.crimsonPrimary),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'No direct chats yet. Tap here to message another runner or volunteer.',
                                  style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ..._directs.map((c) => _buildChannelTile(c)),
                    ],
                  ),
                ),
    );
  }

  String _formatPreviewTime(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year && local.month == now.month && local.day == now.day) {
      return DateFormat('h:mm a').format(local);
    }
    return DateFormat('d MMM').format(local);
  }

  Widget _buildChannelTile(ChatChannel channel) {
    final peerId = channel.peer?.id;
    final online = peerId != null && _onlineUsers.contains(peerId);
    final last = channel.lastMessage;
    String? previewText;
    if (last != null) {
      final msgText = last.body ?? 'Message removed';
      previewText = last.mine ? 'You: $msgText' : msgText;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        onTap: () => _openRoom(channel),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.crimsonSoft,
                  foregroundColor: AppTheme.crimsonPrimary,
                  child: Icon(
                    channel.isDirect
                        ? Icons.person_rounded
                        : (channel.canPost ? Icons.tag_rounded : Icons.campaign_rounded),
                    size: 20,
                  ),
                ),
                if (channel.isDirect && online)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: AppTheme.successGreen,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ],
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
                          channel.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                        ),
                      ),
                      if (last != null)
                        Text(
                          _formatPreviewTime(last.at),
                          style: const TextStyle(fontSize: 10.5, color: AppTheme.coolGrey, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                  if (previewText != null)
                    Text(
                      previewText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: last?.body == null ? FontStyle.italic : FontStyle.normal,
                        color: channel.unread > 0 ? AppTheme.obsidianHeadings : AppTheme.slateMuted,
                        fontWeight: channel.unread > 0 ? FontWeight.w700 : FontWeight.w400,
                      ),
                    )
                  else if (channel.description != null && channel.description!.isNotEmpty)
                    Text(
                      channel.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                    )
                  else if (channel.isDirect)
                    Text(
                      online ? 'Online' : 'No messages yet',
                      style: TextStyle(fontSize: 12, color: online ? AppTheme.successGreen : AppTheme.slateMuted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (channel.unread > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.crimsonPrimary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${channel.unread}',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                ),
              )
            else
              const Icon(Icons.chevron_right_rounded, color: AppTheme.coolGrey),
          ],
        ),
      ),
    );
  }
}

class _PeopleSearchSheet extends StatefulWidget {
  final ValueChanged<ChatPerson> onSelect;
  const _PeopleSearchSheet({required this.onSelect});

  @override
  State<_PeopleSearchSheet> createState() => _PeopleSearchSheetState();
}

class _PeopleSearchSheetState extends State<_PeopleSearchSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<ChatPerson> _results = [];
  bool _searching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String q) {
    _debounce?.cancel();
    if (q.trim().length < 2) {
      setState(() => _results = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => _searching = true);
      try {
        final people = await ApiClient().searchChatPeople(q);
        if (mounted) setState(() => _results = people);
      } catch (_) {
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Start a Direct Chat', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              hintText: 'Search by name (min 2 characters)...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          if (_searching)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          else if (_results.isEmpty && _ctrl.text.trim().length >= 2)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No matching participants found.', style: TextStyle(color: AppTheme.slateMuted)),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (ctx, i) {
                  final p = _results[i];
                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.crimsonSoft,
                      child: Icon(Icons.person_rounded, color: AppTheme.crimsonPrimary),
                    ),
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: p.role != null ? Text(p.role!, style: const TextStyle(fontSize: 11)) : null,
                    onTap: () => widget.onSelect(p),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _BlockedUsersSheet extends StatefulWidget {
  final VoidCallback onChanged;
  const _BlockedUsersSheet({required this.onChanged});

  @override
  State<_BlockedUsersSheet> createState() => _BlockedUsersSheetState();
}

class _BlockedUsersSheetState extends State<_BlockedUsersSheet> {
  List<ChatPeer> _blocked = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await ApiClient().getBlockedChatUsers();
      if (mounted) setState(() => _blocked = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _unblock(ChatPeer person) async {
    try {
      await ApiClient().unblockChatUser(person.id);
      if (!mounted) return;
      setState(() => _blocked.removeWhere((p) => p.id == person.id));
      widget.onChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${person.name} unblocked.')),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Blocked Participants', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          else if (_blocked.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('You have not blocked anyone.', style: TextStyle(color: AppTheme.slateMuted)),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _blocked.length,
                itemBuilder: (ctx, i) {
                  final p = _blocked[i];
                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.crimsonSoft,
                      child: Icon(Icons.person_off_rounded, color: AppTheme.crimsonPrimary),
                    ),
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: TextButton(
                      onPressed: () => _unblock(p),
                      child: const Text('Unblock', style: TextStyle(color: AppTheme.crimsonPrimary, fontWeight: FontWeight.w700)),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
