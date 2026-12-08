import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/chat/chat_socket_service.dart';
import '../../core/errors/api_exception.dart';
import '../../models/chat_models.dart';
import '../../providers/auth_provider.dart';

class ChatRoomScreen extends StatefulWidget {
  final ChatChannel channel;
  final bool peerOnline;

  const ChatRoomScreen({
    super.key,
    required this.channel,
    this.peerOnline = false,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _socket = ChatSocketService();
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  List<ChatMessage> _messages = [];
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingOlder = false;
  bool _sending = false;
  late bool _peerOnline;
  bool _peerTyping = false;
  DateTime? _peerReadAt;
  ChatMessage? _replyTo;
  Timer? _typingClearTimer;
  DateTime? _lastTypingSent;

  final List<StreamSubscription> _subs = [];

  String get _myUserId => AuthProvider().currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    _peerOnline = widget.peerOnline;
    _peerReadAt = widget.channel.peerReadAt;
    _init();
  }

  Future<void> _init() async {
    await _socket.connect();
    _subs.addAll([
      _socket.onMessageNew.listen((msg) {
        if (msg.channelId != widget.channel.id || !mounted) return;
        setState(() {
          if (!_messages.any((m) => m.id == msg.id)) {
            _messages.add(msg);
          }
          _peerTyping = false;
        });
        _scrollToBottom();
        if (msg.sender?.id != _myUserId) {
          ApiClient().markChatRead(widget.channel.id).catchError((_) {});
        }
      }),
      _socket.onMessageDeleted.listen((ev) {
        if (ev.channelId != widget.channel.id || !mounted) return;
        setState(() {
          _messages = _messages
              .map((m) => m.id == ev.messageId ? m.copyWith(deleted: true) : m)
              .toList();
        });
      }),
      _socket.onChannelRead.listen((ev) {
        if (ev.channelId != widget.channel.id || ev.userId == _myUserId || !mounted) return;
        setState(() => _peerReadAt = ev.readAt);
      }),
      _socket.onPresenceUpdate.listen((ev) {
        if (widget.channel.peer?.id == ev.userId && mounted) {
          setState(() => _peerOnline = ev.online);
        }
      }),
      _socket.onTyping.listen((ev) {
        if (ev.channelId != widget.channel.id || ev.userId == _myUserId || !mounted) return;
        setState(() => _peerTyping = ev.typing);
        _typingClearTimer?.cancel();
        if (ev.typing) {
          _typingClearTimer = Timer(const Duration(seconds: 4), () {
            if (mounted) setState(() => _peerTyping = false);
          });
        }
      }),
    ]);

    await _loadMessages();
  }

  Future<void> _loadMessages() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient().getChatMessages(widget.channel.id);
      if (!mounted) return;
      setState(() {
        _messages = res.messages;
        _hasMore = res.hasMore;
      });
      await ApiClient().markChatRead(widget.channel.id).catchError((_) {});
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(jump: true));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is ApiException ? e.message : 'Could not load messages.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || !_hasMore || _messages.isEmpty) return;
    setState(() => _loadingOlder = true);
    try {
      final res = await ApiClient().getChatMessages(widget.channel.id, before: _messages.first.id);
      if (!mounted) return;
      setState(() {
        _messages = [...res.messages, ..._messages];
        _hasMore = res.hasMore;
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final max = _scrollCtrl.position.maxScrollExtent;
      if (jump) {
        _scrollCtrl.jumpTo(max);
      } else {
        _scrollCtrl.animateTo(max, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final replyId = _replyTo?.id;
    try {
      final sent = await _socket.sendMessage(
        channelId: widget.channel.id,
        body: text,
        replyToId: replyId,
      );
      if (!mounted) return;
      _msgCtrl.clear();
      _socket.sendTyping(widget.channel.id, false);
      setState(() {
        _replyTo = null;
        if (!_messages.any((m) => m.id == sent.id)) {
          _messages.add(sent);
        }
      });
      _scrollToBottom();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _onChanged(String val) {
    final now = DateTime.now();
    if (val.trim().isNotEmpty && (_lastTypingSent == null || now.difference(_lastTypingSent!).inSeconds >= 2)) {
      _lastTypingSent = now;
      _socket.sendTyping(widget.channel.id, true);
    }
  }

  Future<void> _deleteMessage(ChatMessage msg) async {
    try {
      await ApiClient().deleteChatMessage(msg.id);
      if (!mounted) return;
      setState(() {
        _messages = _messages.map((m) => m.id == msg.id ? m.copyWith(deleted: true) : m).toList();
      });
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _clearChat() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear chat?'),
        content: const Text('This hides existing messages for you only. The other person keeps their copy.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Clear')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiClient().clearDirectChat(widget.channel.id);
      if (mounted) setState(() => _messages.clear());
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _blockPeer() async {
    final peer = widget.channel.peer;
    if (peer == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Block ${peer.name}?'),
        content: const Text('They will no longer be able to send you direct messages.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Block', style: TextStyle(color: AppTheme.crimsonPrimary)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiClient().blockChatUser(peer.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${peer.name} has been blocked.')));
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _reportPeer() async {
    String selectedReason = kChatReportReasons.first;
    final descCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Report Conversation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select a reason:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: selectedReason,
                isExpanded: true,
                items: kChatReportReasons.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                onChanged: (v) {
                  if (v != null) setDlgState(() => selectedReason = v);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Details (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.crimsonPrimary),
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );
    if (submitted != true) {
      descCtrl.dispose();
      return;
    }
    try {
      await ApiClient().reportDirectChat(
        widget.channel.id,
        reason: selectedReason,
        description: descCtrl.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted to organizers for review.'), backgroundColor: AppTheme.successGreen),
        );
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      descCtrl.dispose();
    }
  }

  @override
  void dispose() {
    _typingClearTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDirect = widget.channel.isDirect;
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.channel.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            if (_peerTyping)
              const Text('typing...', style: TextStyle(fontSize: 11, color: AppTheme.successGreen, fontWeight: FontWeight.w600))
            else if (isDirect)
              Text(
                _peerOnline ? 'Online' : 'Offline',
                style: TextStyle(fontSize: 11, color: _peerOnline ? AppTheme.successGreen : AppTheme.slateMuted),
              )
            else if (widget.channel.description != null)
              Text(
                widget.channel.description!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
              ),
          ],
        ),
        actions: [
          if (isDirect)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'clear') _clearChat();
                if (value == 'block') _blockPeer();
                if (value == 'report') _reportPeer();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'clear', child: Text('Clear chat')),
                PopupMenuItem(value: 'report', child: Text('Report user')),
                PopupMenuItem(value: 'block', child: Text('Block user', style: TextStyle(color: AppTheme.crimsonPrimary))),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          if (_hasMore && !_loading)
            TextButton(
              onPressed: _loadingOlder ? null : _loadOlder,
              child: _loadingOlder
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Load older messages'),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
                : _messages.isEmpty
                    ? const Center(
                        child: Text('No messages yet. Say hello!', style: TextStyle(color: AppTheme.slateMuted)),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) => _buildBubble(_messages[index]),
                      ),
          ),
          if (_replyTo != null) _buildReplyBar(_replyTo!),
          if (widget.channel.canPost)
            _buildComposer()
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              color: AppTheme.surfaceElevated,
              child: const Text(
                'Only event organizers can post in this announcement channel.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBubble(ChatMessage msg) {
    final isMine = msg.sender?.id == _myUserId;
    final isReadByPeer = widget.channel.isDirect &&
        isMine &&
        _peerReadAt != null &&
        !msg.createdAt.isAfter(_peerReadAt!);

    return GestureDetector(
      onLongPress: msg.deleted
          ? null
          : () {
              showModalBottomSheet(
                context: context,
                builder: (ctx) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.reply_rounded),
                        title: const Text('Reply'),
                        onTap: () {
                          Navigator.pop(ctx);
                          setState(() => _replyTo = msg);
                        },
                      ),
                      if (isMine)
                        ListTile(
                          leading: const Icon(Icons.delete_outline_rounded, color: AppTheme.crimsonPrimary),
                          title: const Text('Delete message', style: TextStyle(color: AppTheme.crimsonPrimary)),
                          onTap: () {
                            Navigator.pop(ctx);
                            _deleteMessage(msg);
                          },
                        ),
                    ],
                  ),
                ),
              );
            },
      child: Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isMine ? AppTheme.crimsonPrimary : AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: isMine ? null : Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMine && msg.sender != null) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      msg.sender!.name,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary),
                    ),
                    if (msg.sender!.staff) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppTheme.crimsonSoft,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('STAFF', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
              ],
              if (msg.replyTo != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: isMine ? Colors.white.withValues(alpha: 0.16) : AppTheme.inputFill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        msg.replyTo!.sender?.name ?? 'Member',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: isMine ? Colors.white : AppTheme.obsidianHeadings,
                        ),
                      ),
                      Text(
                        msg.replyTo!.deleted ? 'Message removed' : (msg.replyTo!.body ?? ''),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: isMine ? Colors.white70 : AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Text(
                msg.deleted ? 'Message removed' : (msg.body ?? ''),
                style: TextStyle(
                  fontSize: 14,
                  fontStyle: msg.deleted ? FontStyle.italic : FontStyle.normal,
                  color: isMine
                      ? (msg.deleted ? Colors.white70 : Colors.white)
                      : (msg.deleted ? AppTheme.slateMuted : AppTheme.obsidianHeadings),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    DateFormat('h:mm a').format(msg.createdAt.toLocal()),
                    style: TextStyle(fontSize: 10, color: isMine ? Colors.white70 : AppTheme.coolGrey),
                  ),
                  if (isMine && widget.channel.isDirect) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.done_all_rounded,
                      size: 13,
                      color: isReadByPeer ? const Color(0xFF93C5FD) : Colors.white60,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReplyBar(ChatMessage reply) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: AppTheme.surfaceElevated,
        border: Border(top: BorderSide(color: AppTheme.borderLight)),
      ),
      child: Row(
        children: [
          const Icon(Icons.reply_rounded, size: 18, color: AppTheme.crimsonPrimary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Replying to ${reply.sender?.name ?? 'Member'}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                ),
                Text(
                  reply.body ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            onPressed: () => setState(() => _replyTo = null),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: const BoxDecoration(
          color: AppTheme.surfaceElevated,
          border: Border(top: BorderSide(color: AppTheme.borderLight)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _msgCtrl,
                onChanged: _onChanged,
                maxLines: 4,
                minLines: 1,
                maxLength: 1000,
                decoration: InputDecoration(
                  hintText: 'Write a message...',
                  counterText: '',
                  filled: true,
                  fillColor: AppTheme.inputFill,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                onPressed: _sending ? null : _send,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
