import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../models/community_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/user_profile_menu_button.dart';
import '../auth/login_screen.dart';

class ChatHubScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const ChatHubScreen({super.key, this.onSelectTab});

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

  @override
  void initState() {
    super.initState();
    AuthProvider().addListener(_onAuthChanged);
    _load();
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onAuthChanged() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    if (_isFetching) return;
    _isFetching = true;

    try {
      final token = await SessionStorage.getAccessToken();
      final user =
          AuthProvider().currentUser ?? await SessionStorage.getCachedUser();
      if (token == null || token.isEmpty) {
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
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Failed to load chat channels.');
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
        title: const Text('Chat'),
        actions: [
          if (_signedIn) ...[
            NotificationsBellButton(
              onOpenChatTab: () => widget.onSelectTab?.call(2),
            ),
            UserProfileMenuButton(user: _user, onProfileChanged: _load),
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
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            )
          : null,
      body: _loading
          ? const Center(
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
                      style: const TextStyle(color: AppTheme.errorRed),
                    ),
                    const SizedBox(height: 12),
                    CustomButton(text: 'Retry', onPressed: _load),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: AppTheme.crimsonPrimary,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                children: [
                  // Search Input
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search chats or messages...',
                      prefixIcon: const Icon(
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
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: AppTheme.borderLight,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: AppTheme.borderLight,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Filter Tabs
                  Row(
                    children: [
                      _filterPill(
                        'ALL',
                        'All (${_channels.length + _directs.length})',
                      ),
                      const SizedBox(width: 8),
                      _filterPill('CHANNELS', 'Channels (${_channels.length})'),
                      const SizedBox(width: 8),
                      _filterPill('DIRECT', 'Direct (${_directs.length})'),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (filteredChannels.isNotEmpty) ...[
                    _sectionLabel('CHANNELS'),
                    const SizedBox(height: 8),
                    _buildGroupedList(filteredChannels),
                    const SizedBox(height: 18),
                  ],

                  if (filteredDirects.isNotEmpty) ...[
                    _sectionLabel('DIRECT MESSAGES'),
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
                      child: const Column(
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
                              fontWeight: FontWeight.w700,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tap New Chat to message another participant.',
                            style: TextStyle(
                              fontSize: 12.5,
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
      color: active ? AppTheme.crimsonPrimary : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => setState(() => _filter = key),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? AppTheme.crimsonPrimary : AppTheme.borderLight,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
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
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
        color: AppTheme.slateMuted,
      ),
    );
  }

  Widget _buildGroupedList(List<ChatChannel> items) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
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
                const Divider(
                  height: 1,
                  indent: 68,
                  color: AppTheme.borderLight,
                ),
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
    final subtitle =
        ch.lastMessageBody ??
        ch.description ??
        (isDirect ? 'Tap to start chatting' : 'Marathon channel');
    final timeText = _formatTime(ch.lastMessageAt);

    final parts = title
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : (parts.isNotEmpty ? parts[0][0].toUpperCase() : '?');

    return InkWell(
      onTap: () {
        Navigator.of(context)
            .push(
              MaterialPageRoute(builder: (_) => ChatChannelScreen(channel: ch)),
            )
            .then((_) => _load());
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: isDirect
                  ? AppTheme.crimsonSoft
                  : isCommunity
                  ? AppTheme.stupaGoldLight
                  : const Color(0xFFEFF6FF),
              child: isDirect
                  ? Text(
                      initials,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.crimsonPrimary,
                      ),
                    )
                  : Icon(
                      isCommunity ? Icons.groups_rounded : Icons.tag_rounded,
                      size: 20,
                      color: isCommunity
                          ? AppTheme.stupaGoldDark
                          : const Color(0xFF1D4ED8),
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
                            fontSize: 14.5,
                            fontWeight: ch.unread > 0
                                ? FontWeight.w800
                                : FontWeight.w700,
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
                                ? FontWeight.w700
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
                            fontSize: 12.5,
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
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${ch.unread}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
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
              decoration: const BoxDecoration(
                color: AppTheme.crimsonSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 52,
                color: AppTheme.crimsonPrimary,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Sign In to Join Chat',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Connect with fellow Rajgir Marathon runners, join club communities, and chat in real time.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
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
    final searchCtrl = TextEditingController();
    List<ChatPerson> people = const [];
    bool searching = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Start Direct Chat',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search participant by name (min 2 chars)...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_forward_rounded),
                    onPressed: () async {
                      if (searchCtrl.text.trim().length < 2) return;
                      setSheetState(() => searching = true);
                      try {
                        final res = await ApiClient().searchChatPeople(
                          searchCtrl.text,
                        );
                        setSheetState(() => people = res);
                      } finally {
                        setSheetState(() => searching = false);
                      }
                    },
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (val) async {
                  if (val.trim().length < 2) return;
                  setSheetState(() => searching = true);
                  try {
                    final res = await ApiClient().searchChatPeople(val);
                    setSheetState(() => people = res);
                  } finally {
                    setSheetState(() => searching = false);
                  }
                },
              ),
              const SizedBox(height: 12),
              if (searching)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (people.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Type a name and tap search.',
                    style: TextStyle(color: AppTheme.slateMuted),
                  ),
                )
              else
                ...people.map(
                  (p) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.crimsonSoft,
                      child: Icon(
                        Icons.person_rounded,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    title: Text(
                      p.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: p.role != null ? Text(p.role!) : null,
                    onTap: () async {
                      final channelId = await ApiClient().openDirectChat(p.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        await Navigator.of(this.context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatChannelScreen(
                              channel: ChatChannel(
                                id: channelId,
                                kind: 'DIRECT',
                                name: p.name,
                                canPost: true,
                                unread: 0,
                                peerId: p.id,
                                peerName: p.name,
                              ),
                            ),
                          ),
                        );
                        _load();
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    searchCtrl.dispose();
  }

  Future<void> _openBlockedSheet() async {
    final blocked = await ApiClient().getBlockedChatPeople();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Blocked People',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (blocked.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'You have not blocked anyone.',
                  style: TextStyle(color: AppTheme.slateMuted),
                ),
              )
            else
              ...blocked.map(
                (b) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    b.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      await ApiClient().unblockChatPerson(b.id);
                      if (ctx.mounted) Navigator.pop(ctx);
                      _load();
                    },
                    child: const Text('Unblock'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ChatChannelScreen extends StatefulWidget {
  final ChatChannel channel;
  const ChatChannelScreen({super.key, required this.channel});

  @override
  State<ChatChannelScreen> createState() => _ChatChannelScreenState();
}

class _ChatChannelScreenState extends State<ChatChannelScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<ChatMessage> _messages = [];
  io.Socket? _socket;
  String? _myUserId;
  bool _loading = true;
  bool _socketReady = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = await SessionStorage.getCachedUser();
      _myUserId = user?.id;
      final history = await ApiClient().getChatMessages(widget.channel.id);
      if (mounted) {
        setState(() {
          _messages
            ..clear()
            ..addAll(history.reversed);
        });
      }
      ApiClient().markChatRead(widget.channel.id).catchError((_) {});
      await _connectSocket();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Failed to load messages.');
    } finally {
      if (mounted) setState(() => _loading = false);
      _scrollToBottom();
    }
  }

  Future<void> _connectSocket() async {
    try {
      _socket?.dispose();
      _socket = null;
      final ticket = await ApiClient().getChatTicket();
      final baseUrl = await SessionStorage.getApiBaseUrl();
      final uri = Uri.parse(baseUrl);
      final origin =
          '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';

      final socket = io.io(
        '$origin/chat',
        io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .setAuth({'ticket': ticket})
            .disableAutoConnect()
            .disableReconnection()
            .build(),
      );

      socket.on('ready', (_) {
        if (mounted) setState(() => _socketReady = true);
      });

      socket.on('message:new', (data) {
        if (data is Map) {
          final msg = ChatMessage.fromJson(data.cast<String, dynamic>());
          if (msg.channelId == widget.channel.id && mounted) {
            setState(() {
              if (!_messages.any((m) => m.id == msg.id)) _messages.add(msg);
            });
            _scrollToBottom();
            ApiClient().markChatRead(widget.channel.id).catchError((_) {});
          }
        }
      });

      socket.onDisconnect((_) {
        if (mounted) setState(() => _socketReady = false);
      });

      socket.connect();
      _socket = socket;
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    if (_socket == null || !_socketReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Connecting to live chat... Please try again in a second.',
          ),
        ),
      );
      _connectSocket();
      return;
    }

    setState(() => _sending = true);
    _socket!.emitWithAck(
      'message:send',
      {'channelId': widget.channel.id, 'body': text},
      ack: (resp) {
        if (!mounted) return;
        setState(() => _sending = false);
        if (resp is Map && resp['ok'] == true) {
          _msgCtrl.clear();
          final msgMap = (resp['message'] as Map?)?.cast<String, dynamic>();
          if (msgMap != null) {
            final msg = ChatMessage.fromJson(msgMap);
            setState(() {
              if (!_messages.any((m) => m.id == msg.id)) _messages.add(msg);
            });
            _scrollToBottom();
          }
        } else {
          final err =
              (resp is Map ? resp['error'] as String? : null) ??
              'Could not send message.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err), backgroundColor: AppTheme.errorRed),
          );
        }
      },
    );
  }

  @override
  void dispose() {
    _socket?.dispose();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDirect = widget.channel.kind == 'DIRECT';
    final title = isDirect
        ? (widget.channel.peerName ?? widget.channel.name)
        : widget.channel.name;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              _socketReady ? 'Live' : 'Syncing...',
              style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
            ),
          ],
        ),
        actions: [
          if (isDirect && widget.channel.peerId != null)
            PopupMenuButton<String>(
              onSelected: (val) async {
                if (val == 'clear') {
                  await ApiClient().clearDirectChat(widget.channel.id);
                  if (mounted) setState(() => _messages.clear());
                } else if (val == 'block') {
                  await ApiClient().blockChatPerson(widget.channel.peerId!);
                  if (mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'clear', child: Text('Clear Chat')),
                PopupMenuItem(
                  value: 'block',
                  child: Text(
                    'Block User',
                    style: TextStyle(color: AppTheme.errorRed),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.crimsonPrimary,
                    ),
                  )
                : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppTheme.errorRed),
                    ),
                  )
                : _messages.isEmpty
                ? const Center(
                    child: Text(
                      'No messages yet.',
                      style: TextStyle(color: AppTheme.slateMuted),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(14),
                    itemCount: _messages.length,
                    itemBuilder: (_, idx) {
                      final msg = _messages[idx];
                      final isMine =
                          _myUserId != null && msg.senderId == _myUserId;
                      return Align(
                        alignment: isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.78,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? AppTheme.crimsonPrimary
                                : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: isMine
                                ? null
                                : Border.all(color: AppTheme.borderLight),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMine) ...[
                                Text(
                                  msg.senderName,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.crimsonPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                              ],
                              Text(
                                msg.deleted
                                    ? 'Message removed'
                                    : (msg.body ?? ''),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: isMine
                                      ? Colors.white
                                      : AppTheme.obsidianHeadings,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (widget.channel.canPost)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppTheme.borderLight)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'Write a message...',
                          filled: true,
                          fillColor: AppTheme.inputFill,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor: AppTheme.crimsonPrimary,
                      child: IconButton(
                        icon: _sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                        onPressed: _sending ? null : _send,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
