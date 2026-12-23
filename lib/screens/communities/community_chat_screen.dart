import 'package:flutter/material.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../models/community_model.dart';

class CommunityChatScreen extends StatefulWidget {
  final ClubCommunity community;
  const CommunityChatScreen({super.key, required this.community});

  @override
  State<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends State<CommunityChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<ChatMessage> _messages = [];
  io.Socket? _socket;
  String? _myUserId;
  bool _loading = true;
  bool _socketReady = false;
  bool _sending = false;
  String? _error;

  String get _channelId => widget.community.channelId!;

  @override
  void initState() {
    super.initState();
    _initChat();
  }

  Future<void> _initChat() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = await SessionStorage.getCachedUser();
      _myUserId = user?.id;
      final history = await ApiClient().getChatMessages(_channelId);
      if (mounted) {
        setState(() {
          _messages
            ..clear()
            ..addAll(history.reversed);
        });
      }
      ApiClient().markChatRead(_channelId).catchError((_) {});
      await _connectSocket();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Failed to load community chat.');
    } finally {
      if (mounted) setState(() => _loading = false);
      _scrollToBottom();
    }
  }

  Future<void> _connectSocket() async {
    try {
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
            .build(),
      );

      socket.on('ready', (_) {
        if (mounted) setState(() => _socketReady = true);
      });

      socket.on('message:new', (data) {
        if (data is Map) {
          final msg = ChatMessage.fromJson(data.cast<String, dynamic>());
          if (msg.channelId == _channelId && mounted) {
            setState(() {
              if (!_messages.any((m) => m.id == msg.id)) {
                _messages.add(msg);
              }
            });
            _scrollToBottom();
            ApiClient().markChatRead(_channelId).catchError((_) {});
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

  Future<void> _sendMessage() async {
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
      {'channelId': _channelId, 'body': text},
      ack: (resp) {
        if (!mounted) return;
        setState(() => _sending = false);
        if (resp is Map && resp['ok'] == true) {
          _msgCtrl.clear();
          final msgMap = (resp['message'] as Map?)?.cast<String, dynamic>();
          if (msgMap != null) {
            final msg = ChatMessage.fromJson(msgMap);
            setState(() {
              if (!_messages.any((m) => m.id == msg.id)) {
                _messages.add(msg);
              }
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
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.community.name,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            Text(
              '${widget.community.memberCount} members · ${_socketReady ? "Live" : "Syncing..."}',
              style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Messages',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _initChat,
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
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.errorRed),
                      ),
                    ),
                  )
                : _messages.isEmpty
                ? const Center(
                    child: Text(
                      'No messages yet. Say hello to your club!',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.slateMuted,
                      ),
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
                      return _buildMessageBubble(msg, isMine);
                    },
                  ),
          ),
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
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'Message ${widget.community.name}...',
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
                      onPressed: _sending ? null : _sendMessage,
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

  Widget _buildMessageBubble(ChatMessage msg, bool isMine) {
    final text = msg.deleted ? 'Message removed' : (msg.body ?? '');
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: isMine ? AppTheme.crimsonPrimary : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: isMine ? null : Border.all(color: AppTheme.borderLight),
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
              text,
              style: TextStyle(
                fontSize: 13.5,
                fontStyle: msg.deleted ? FontStyle.italic : FontStyle.normal,
                color: isMine ? Colors.white : AppTheme.obsidianHeadings,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
