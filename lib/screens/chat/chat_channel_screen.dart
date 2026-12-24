import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/community_model.dart';
import '../../models/user_model.dart';
import '../../widgets/ui.dart';
import '../communities/community_detail_screen.dart';
import 'chat_live.dart';
import 'person_avatar.dart';

/// Same list as the website and the backend (chat.rules.ts).
const chatReportReasons = [
  'Harassment or abuse',
  'Spam or scam',
  'Inappropriate content',
  'Impersonation',
  'Other',
];

/// One conversation: a channel, a community group chat or a direct chat.
class ChatChannelScreen extends StatefulWidget {
  final ChatChannel channel;
  const ChatChannelScreen({super.key, required this.channel});

  @override
  State<ChatChannelScreen> createState() => _ChatChannelScreenState();
}

class _ChatChannelScreenState extends State<ChatChannelScreen> {
  static const _maxLength = 1000;

  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  /// Oldest first, as the server sends them.
  final List<ChatMessage> _messages = [];
  final _live = ChatLive.instance;
  StreamSubscription<ChatEvent>? _events;

  /// One key per message on screen, to scroll to a quoted message.
  final Map<String, GlobalKey> _keys = {};
  String? _highlighted;
  late ChatChannel _channel = widget.channel;
  String? _myUserId;
  bool _staff = false;
  bool _peerOnline = false;
  bool _peerTyping = false;
  Timer? _peerTypingEnds;
  Timer? _iTypedLast;
  DateTime? _typingSentAt;
  ChatMessage? _replyTo;
  bool _loading = true;
  bool _hasMore = false;
  bool _loadingOlder = false;
  bool _sending = false;
  String? _error;

  bool get _isDirect => _channel.kind == 'DIRECT';
  bool get _isCommunity => _channel.kind == 'COMMUNITY';

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _msgCtrl.addListener(_onTyping);
    _load();
  }

  @override
  void dispose() {
    _stopTyping();
    _events?.cancel();
    _peerTypingEnds?.cancel();
    _iTypedLast?.cancel();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    // The list is reversed, so the far end is the oldest message.
    if (_scrollCtrl.position.extentAfter < 300) _loadOlder();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = await SessionStorage.getCachedUser();
      _myUserId = me?.id;
      _staff = me?.role == ApiRole.SUPER_ADMIN;
      final page = await ApiClient().getChatMessages(_channel.id);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(page.messages);
        _hasMore = page.hasMore;
      });
      _markRead();
      _events ??= _live.events.listen(_onEvent);
      if (_live.isLive) _onReady();
    } catch (e) {
      if (mounted) {
        setState(() => _error = errorText(e, 'Could not load the messages.'));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || !_hasMore || _messages.isEmpty) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await ApiClient().getChatMessages(
        _channel.id,
        before: _messages.first.id,
      );
      if (!mounted) return;
      final known = _messages.map((m) => m.id).toSet();
      setState(() {
        _messages.insertAll(
          0,
          page.messages.where((m) => !known.contains(m.id)),
        );
        _hasMore = page.hasMore;
      });
    } catch (_) {
      // Scrolling up again retries.
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  void _markRead() =>
      unawaited(ApiClient().markChatRead(_channel.id).catchError((_) {}));

  // ------------------------------------------------------------------ live connection

  void _onEvent(ChatEvent e) {
    if (!mounted) return;
    final data = e.data;
    switch (e.name) {
      case 'ready':
        setState(() {});
        _onReady();
        return;
      case 'down':
        setState(() {
          _peerOnline = false;
          _peerTyping = false;
        });
        return;
      case 'presence:update':
        if (_isDirect && data['userId'] == _channel.peerId) {
          setState(() => _peerOnline = data['online'] == true);
        }
        return;
      case 'community:update':
        // Who may post, the member count or a freeze can have changed.
        if (_isCommunity) _refreshChannel();
        return;
    }
    if (data['channelId'] != _channel.id) return;
    switch (e.name) {
      case 'message:new':
        final message = ChatMessage.fromJson(data);
        if (message.senderId != _myUserId) _setPeerTyping(false);
        _add(message);
      case 'message:deleted':
        _markDeleted(data['messageId'] as String?);
      case 'channel:read':
        if (data['userId'] == _channel.peerId && data['readAt'] is String) {
          setState(
            () => _channel = _channel.readByPeer(data['readAt'] as String),
          );
        }
      case 'typing':
        if (_isDirect && data['userId'] != _myUserId) {
          _setPeerTyping(data['typing'] == true);
        }
      case 'channel:removed':
        _leaveRemovedChat();
    }
  }

  /// The connection is up (again): read what may have been missed.
  void _onReady() {
    unawaited(_catchUp());
    if (_isDirect || _isCommunity) unawaited(_refreshChannel());
    if (_isDirect) {
      _live.request('presence:query', const {}).then((resp) {
        final online = resp?['online'];
        if (mounted && online is List) {
          setState(() => _peerOnline = online.contains(_channel.peerId));
        }
      });
    }
  }

  Future<void> _refreshChannel() async {
    try {
      final all = await ApiClient().getChatChannels();
      final fresh = [
        ...all.channels,
        ...all.directs,
      ].where((c) => c.id == _channel.id);
      if (mounted && fresh.isNotEmpty) setState(() => _channel = fresh.first);
    } catch (_) {
      // The chat still works with what the screen already knows.
    }
  }

  void _leaveRemovedChat() {
    final route = ModalRoute.of(context);
    if (route == null) return;
    showSnack(context, 'You are no longer in ${_channel.name}.');
    route.isCurrent
        ? Navigator.of(context).pop()
        : Navigator.of(context).removeRoute(route);
  }

  void _setPeerTyping(bool on) {
    _peerTypingEnds?.cancel();
    if (on) {
      // The "stopped" signal can get lost.
      _peerTypingEnds = Timer(
        const Duration(seconds: 5),
        () => _setPeerTyping(false),
      );
    }
    if (mounted && _peerTyping != on) setState(() => _peerTyping = on);
  }

  /// Tells the other person that I am writing: at most every 2.5 seconds, until 3 seconds without a key.
  void _onTyping() {
    if (!_isDirect) return;
    if (_msgCtrl.text.trim().isEmpty) return _stopTyping();
    final now = DateTime.now();
    final last = _typingSentAt;
    if (last == null || now.difference(last).inMilliseconds >= 2500) {
      _typingSentAt = now;
      _live.emit('typing', {'channelId': _channel.id, 'typing': true});
    }
    _iTypedLast?.cancel();
    _iTypedLast = Timer(const Duration(seconds: 3), _stopTyping);
  }

  void _stopTyping() {
    _iTypedLast?.cancel();
    if (_typingSentAt == null) return;
    _typingSentAt = null;
    _live.emit('typing', {'channelId': _channel.id, 'typing': false});
  }

  /// Puts the newest page in place of what is shown for that period.
  Future<void> _catchUp() async {
    try {
      final page = await ApiClient().getChatMessages(_channel.id);
      if (!mounted || page.messages.isEmpty) return;
      final fresh = page.messages.map((m) => m.id).toSet();
      final start = _messages.indexWhere((m) => m.id == page.messages.first.id);
      final newest = page.messages.last.createdAt;
      final before = _messages.map((m) => m.id).toSet();
      final merged = [
        // Without an overlap a whole page was missed: start again so there is no hidden gap.
        if (start > 0) ..._messages.sublist(0, start),
        ...page.messages,
        // Arrived while the page was on its way.
        ..._messages.where(
          (m) => !fresh.contains(m.id) && m.createdAt.compareTo(newest) > 0,
        ),
      ];
      setState(() {
        if (start < 0) _hasMore = page.hasMore;
        _messages
          ..clear()
          ..addAll(merged);
      });
      if (!before.containsAll(fresh)) _markRead();
    } catch (_) {
      // The next reconnect tries again.
    }
  }

  void _add(ChatMessage message) {
    if (!mounted || _messages.any((m) => m.id == message.id)) return;
    setState(() => _messages.add(message));
    _markRead();
  }

  /// Removes the text of a message and of every quote of it.
  void _markDeleted(String? id) {
    if (id == null || !mounted) return;
    setState(() {
      for (var i = 0; i < _messages.length; i++) {
        final m = _messages[i];
        if (m.id == id) {
          _messages[i] = m.asDeleted();
        } else if (m.replyId == id) {
          _messages[i] = m.withoutQuote();
        }
      }
    });
  }

  /// Scrolls to a quoted message. The list builds rows as they come into view, so it moves up step
  /// by step until the message is there.
  Future<void> _jumpTo(String id) async {
    if (!_messages.any((m) => m.id == id)) {
      showSnack(context, 'That message is further back. Scroll up to load it.');
      return;
    }
    for (var i = 0; i < 80; i++) {
      if (!mounted) return;
      final target = _keys[id]?.currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(
          target,
          alignment: 0.5,
          duration: const Duration(milliseconds: 250),
        );
        if (!mounted) return;
        setState(() => _highlighted = id);
        await Future<void>.delayed(const Duration(milliseconds: 1600));
        if (mounted && _highlighted == id) setState(() => _highlighted = null);
        return;
      }
      final p = _scrollCtrl.position;
      if (p.pixels >= p.maxScrollExtent) return;
      _scrollCtrl.jumpTo(
        (p.pixels + p.viewportDimension * 0.8).clamp(0, p.maxScrollExtent),
      );
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  // ------------------------------------------------------------------ actions

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    if (!_live.isLive) {
      showSnack(context, 'Reconnecting. Try again in a moment.', error: true);
      _live.retryNow();
      return;
    }
    setState(() => _sending = true);
    final resp = await _live.request('message:send', {
      'channelId': _channel.id,
      'body': text,
      if (_replyTo != null) 'replyToId': _replyTo!.id,
    });
    if (!mounted) return;
    setState(() => _sending = false);
    if (resp?['ok'] == true) {
      _msgCtrl.clear();
      setState(() => _replyTo = null);
      final saved = resp?['message'];
      if (saved is Map) {
        _add(ChatMessage.fromJson(saved.cast<String, dynamic>()));
      }
      if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
    } else {
      showSnack(
        context,
        resp?['error'] as String? ?? 'Not sent. Try again.',
        error: true,
      );
    }
  }

  void _openMessageMenu(ChatMessage m) {
    if (m.deleted) return;
    final mine = m.senderId == _myUserId;
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) {
        Widget item(IconData icon, String label, VoidCallback onTap) =>
            ListTile(
              leading: Icon(icon, size: 20),
              title: Text(label),
              onTap: () {
                Navigator.pop(ctx);
                onTap();
              },
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_channel.canPost)
                item(
                  Icons.reply_rounded,
                  'Reply',
                  () => setState(() => _replyTo = m),
                ),
              item(Icons.copy_rounded, 'Copy text', () {
                Clipboard.setData(ClipboardData(text: m.body ?? ''));
                showSnack(context, 'Copied.');
              }),
              if (mine || _channel.canModerate || _staff)
                item(
                  Icons.delete_outline_rounded,
                  'Remove message',
                  () => _delete(m),
                ),
              if (!mine && (_isDirect || _isCommunity) && m.senderId != null)
                item(
                  Icons.flag_outlined,
                  'Report ${m.senderName}',
                  () => _report(m.senderId!, m.senderName),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _delete(ChatMessage m) async {
    final yes = await confirmDialog(
      context,
      title: 'Remove this message?',
      message: 'It is removed for everyone in this chat.',
      confirm: 'Remove',
    );
    if (!yes || !mounted) return;
    if (await runWithSnack(
      context,
      () => ApiClient().deleteChatMessage(m.id),
    )) {
      _markDeleted(m.id);
    }
  }

  Future<void> _report(String userId, String name) async {
    final result = await showAppSheet<({String reason, String details})>(
      context,
      title: 'Report $name',
      builder: (_) => const _ReportForm(),
    );
    if (result == null || !mounted) return;
    await runWithSnack(
      context,
      () => ApiClient().reportChat(
        _channel.id,
        reason: result.reason,
        description: result.details,
        reportedUserId: _isCommunity ? userId : null,
      ),
      success: 'Report sent. The organisers will review it.',
    );
  }

  Future<void> _onMenu(String value) async {
    final peer = _channel.peerId;
    final name = _channel.peerName ?? _channel.name;
    if (value == 'community') {
      _stopTyping();
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CommunityDetailScreen(
            community: ClubCommunity.fromJson({
              'id': _channel.communityId,
              'name': _channel.name,
            }),
          ),
        ),
      );
    } else if (value == 'clear') {
      final yes = await confirmDialog(
        context,
        title: 'Clear this chat?',
        message:
            'The messages are cleared for you only. $name still sees them.',
        confirm: 'Clear',
      );
      if (!yes || !mounted) return;
      if (await runWithSnack(
        context,
        () => ApiClient().clearDirectChat(_channel.id),
      )) {
        if (mounted) {
          setState(() {
            _messages.clear();
            _hasMore = false;
          });
        }
      }
    } else if (value == 'report' && peer != null) {
      await _report(peer, name);
    } else if (value == 'block' && peer != null) {
      final yes = await confirmDialog(
        context,
        title: 'Block $name?',
        message: 'You will no longer be able to message each other.',
        confirm: 'Block',
      );
      if (!yes || !mounted) return;
      if (await runWithSnack(
        context,
        () => ApiClient().blockChatPerson(peer),
        success: '$name is blocked.',
      )) {
        if (mounted) Navigator.pop(context);
      }
    }
  }

  // ------------------------------------------------------------------ view

  @override
  Widget build(BuildContext context) {
    final title = _isDirect
        ? (_channel.peerName ?? _channel.name)
        : _channel.name;
    final count = _channel.memberCount;
    final status = !_live.isLive
        ? (_loading ? 'Loading' : 'Connecting')
        : !_isDirect
        ? 'Live'
        : _peerTyping
        ? 'typing...'
        : _peerOnline
        ? 'Online'
        : '';
    final subtitle = [
      if (count != null) '$count member${count == 1 ? '' : 's'}',
      if (status.isNotEmpty) status,
    ].join(' · ');
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            if (_isDirect) ...[
              PersonAvatar(
                name: title,
                url: _channel.peerAvatarUrl,
                online: _live.isLive && _peerOnline,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_isCommunity && _channel.communityId != null)
            IconButton(
              tooltip: 'Community info',
              onPressed: () => _onMenu('community'),
              icon: const Icon(Icons.info_outline_rounded, size: 22),
            ),
          if (_isDirect && _channel.peerId != null)
            PopupMenuButton<String>(
              tooltip: 'Chat options',
              onSelected: _onMenu,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'clear', child: Text('Clear chat')),
                PopupMenuItem(value: 'report', child: Text('Report')),
                PopupMenuItem(value: 'block', child: Text('Block')),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          _channel.canPost ? _buildComposer() : _buildReadOnlyNote(),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const SkeletonList(count: 5, height: 72);
    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          child: ErrorState(message: _error!, onRetry: _load),
        ),
      );
    }
    if (_messages.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'No messages yet',
            message: _channel.canPost ? 'Write the first one below.' : null,
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _scrollCtrl,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      itemCount: _messages.length + (_loadingOlder ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _messages.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final at = _messages.length - 1 - i;
        final message = _messages[at];
        final before = at > 0 ? _messages[at - 1] : null;
        final newDay = before == null || _day(before) != _day(message);
        return Column(
          key: _keys.putIfAbsent(message.id, GlobalKey.new),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newDay) _dayLabel(message),
            _bubble(
              message,
              showName: newDay || _sender(before) != message.senderId,
            ),
          ],
        );
      },
    );
  }

  String? _sender(ChatMessage? m) => m?.senderId;

  DateTime? _time(ChatMessage m) => DateTime.tryParse(m.createdAt)?.toLocal();

  String _day(ChatMessage m) {
    final t = _time(m);
    return t == null ? '' : DateFormat('yyyy-MM-dd').format(t);
  }

  Widget _dayLabel(ChatMessage m) {
    final t = _time(m);
    if (t == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(t.year, t.month, t.day)).inDays;
    final label = days == 0
        ? 'Today'
        : days == 1
        ? 'Yesterday'
        : DateFormat(t.year == now.year ? 'd MMM' : 'd MMM yyyy').format(t);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
      ),
    );
  }

  Widget _bubble(ChatMessage m, {required bool showName}) {
    final mine = _myUserId != null && m.senderId == _myUserId;
    final time = _time(m);
    final ink = mine ? Colors.white : AppTheme.obsidianHeadings;
    final quiet = mine
        ? Colors.white.withValues(alpha: 0.7)
        : AppTheme.slateMuted;
    final readAt = DateTime.tryParse(_channel.peerReadAt ?? '');
    final sentAt = DateTime.tryParse(m.createdAt);
    final read = readAt != null && sentAt != null && !readAt.isBefore(sentAt);
    final photo = !mine && !_isDirect;
    final bubble = Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * (photo ? 0.72 : 0.8),
        ),
        child: Padding(
          padding: EdgeInsets.only(top: showName ? 8 : 2, bottom: 2),
          child: Material(
            color: mine ? AppTheme.inkSurface : AppTheme.surfaceElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: _highlighted == m.id
                  ? BorderSide(color: AppTheme.stupaGold, width: 2)
                  : mine
                  ? BorderSide.none
                  : BorderSide(color: AppTheme.borderLight),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onLongPress: m.deleted ? null : () => _openMessageMenu(m),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!mine && !_isDirect && showName)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          m.senderIsStaff
                              ? '${m.senderName} · Organiser'
                              : m.senderName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: m.senderIsStaff
                                ? AppTheme.crimsonPrimary
                                : AppTheme.slateMuted,
                          ),
                        ),
                      ),
                    if (m.replyBody != null && !m.deleted)
                      InkWell(
                        onTap: m.replyId == null
                            ? null
                            : () => _jumpTo(m.replyId!),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: quiet, width: 2),
                            ),
                          ),
                          child: Text(
                            '${m.replyAuthor ?? 'Member'}: ${m.replyBody}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: quiet),
                          ),
                        ),
                      ),
                    Text(
                      m.deleted ? 'Message removed' : (m.body ?? ''),
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.4,
                        color: m.deleted ? quiet : ink,
                      ),
                    ),
                    if (time != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          [
                            DateFormat('h:mm a').format(time),
                            if (mine && _isDirect && !m.deleted)
                              read ? 'Read' : 'Sent',
                          ].join(' · '),
                          style: TextStyle(fontSize: 11, color: quiet),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!photo) return bubble;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, right: 8),
          child: showName
              ? PersonAvatar(
                  name: m.senderName,
                  url: m.senderAvatarUrl,
                  radius: 14,
                )
              : const SizedBox(width: 28),
        ),
        Expanded(child: bubble),
      ],
    );
  }

  Widget _buildReadOnlyNote() => _bar(
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        _channel.frozen
            ? 'The organisers have frozen this chat. You can still read it.'
            : _channel.adminsOnly
            ? 'Only the owner and admins can send messages here.'
            : 'You can read this channel but not post in it.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
      ),
    ),
  );

  Widget _bar(Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppTheme.surfaceElevated,
      border: Border(top: BorderSide(color: AppTheme.borderLight)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: child,
      ),
    ),
  );

  Widget _buildComposer() => _bar(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_replyTo != null)
          Row(
            children: [
              Icon(Icons.reply_rounded, size: 16, color: AppTheme.slateMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${_replyTo!.senderName}: ${_replyTo!.body ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
                ),
              ),
              IconButton(
                tooltip: 'Cancel reply',
                onPressed: () => setState(() => _replyTo = null),
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _msgCtrl,
                minLines: 1,
                maxLines: 5,
                maxLength: _maxLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Write a message',
                  counterText: '',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Send',
              onPressed: _sending ? null : _send,
              color: AppTheme.crimsonPrimary,
              icon: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ReportForm extends StatefulWidget {
  const _ReportForm();

  @override
  State<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<_ReportForm> {
  final _details = TextEditingController();
  String? _reason;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('The latest messages are sent to the organisers with it.'),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: [
          for (final r in chatReportReasons)
            ChoiceChip(
              label: Text(r),
              selected: _reason == r,
              onSelected: (_) => setState(() => _reason = r),
            ),
        ],
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _details,
        minLines: 3,
        maxLines: 5,
        maxLength: 1000,
        decoration: const InputDecoration(
          labelText: 'What happened? (optional)',
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 12),
      ElevatedButton(
        onPressed: _reason == null
            ? null
            : () => Navigator.pop(context, (
                reason: _reason!,
                details: _details.text,
              )),
        child: const Text('Send report'),
      ),
    ],
  );
}
