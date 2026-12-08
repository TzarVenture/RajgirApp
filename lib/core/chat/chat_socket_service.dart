import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../api/api_client.dart';
import '../errors/api_exception.dart';
import '../storage/session_storage.dart';
import '../../models/chat_models.dart';

/// Lightweight Socket.IO v4 (Engine.IO v4) client targeting the backend `/chat` namespace.
class ChatSocketService {
  static final ChatSocketService _instance = ChatSocketService._internal();
  factory ChatSocketService() => _instance;
  ChatSocketService._internal();

  WebSocket? _socket;
  StreamSubscription? _sub;
  bool _connected = false;
  bool _connecting = false;
  int _ackSeq = 1;
  final Map<int, Completer<dynamic>> _pendingAcks = {};

  final _messageNewCtrl = StreamController<ChatMessage>.broadcast();
  final _messageDeletedCtrl = StreamController<({String channelId, String messageId})>.broadcast();
  final _channelReadCtrl = StreamController<({String channelId, String userId, DateTime readAt})>.broadcast();
  final _channelNewCtrl = StreamController<String>.broadcast();
  final _presenceCtrl = StreamController<({String userId, bool online})>.broadcast();
  final _typingCtrl = StreamController<({String channelId, String userId, bool typing})>.broadcast();
  final _connectionCtrl = StreamController<bool>.broadcast();

  bool get isConnected => _connected;
  Stream<ChatMessage> get onMessageNew => _messageNewCtrl.stream;
  Stream<({String channelId, String messageId})> get onMessageDeleted => _messageDeletedCtrl.stream;
  Stream<({String channelId, String userId, DateTime readAt})> get onChannelRead => _channelReadCtrl.stream;
  Stream<String> get onChannelNew => _channelNewCtrl.stream;
  Stream<({String userId, bool online})> get onPresenceUpdate => _presenceCtrl.stream;
  Stream<({String channelId, String userId, bool typing})> get onTyping => _typingCtrl.stream;
  Stream<bool> get onConnectionChanged => _connectionCtrl.stream;

  Future<void> connect() async {
    if (_connected || _connecting) return;
    _connecting = true;
    try {
      final ticket = await ApiClient().getChatTicket();
      final baseUrl = await SessionStorage.getApiBaseUrl();
      final parsed = Uri.parse(baseUrl);
      final wsScheme = parsed.scheme == 'https' ? 'wss' : 'ws';
      final wsUri = Uri(
        scheme: wsScheme,
        host: parsed.host,
        port: parsed.hasPort ? parsed.port : null,
        path: '/socket.io/',
        queryParameters: {'EIO': '4', 'transport': 'websocket'},
      );

      final socket = await WebSocket.connect(wsUri.toString()).timeout(const Duration(seconds: 15));
      _socket = socket;

      _sub = socket.listen(
        (raw) => _handleFrame(raw.toString(), ticket),
        onDone: _handleClosed,
        onError: (_) => _handleClosed(),
        cancelOnError: true,
      );
    } catch (_) {
      _handleClosed();
    } finally {
      _connecting = false;
    }
  }

  void _handleFrame(String frame, String ticket) {
    if (frame.isEmpty) return;

    // Engine.IO OPEN packet: "0{...}"
    if (frame.startsWith('0')) {
      _socket?.add('40/chat,${jsonEncode({'ticket': ticket})}');
      return;
    }

    // Engine.IO PING: "2" -> respond with PONG "3"
    if (frame == '2') {
      _socket?.add('3');
      return;
    }

    // Socket.IO CONNECT ACK on /chat: "40/chat,..."
    if (frame.startsWith('40/chat')) {
      _connected = true;
      _connectionCtrl.add(true);
      return;
    }

    // Socket.IO ERROR on /chat: "44/chat,..."
    if (frame.startsWith('44/chat')) {
      _handleClosed();
      return;
    }

    // Socket.IO ACK response: "43/chat,<id>[...]"
    if (frame.startsWith('43/chat,')) {
      final rest = frame.substring('43/chat,'.length);
      final bracketIdx = rest.indexOf('[');
      if (bracketIdx > 0) {
        final id = int.tryParse(rest.substring(0, bracketIdx));
        final completer = id != null ? _pendingAcks.remove(id) : null;
        if (completer != null && !completer.isCompleted) {
          try {
            final decoded = jsonDecode(rest.substring(bracketIdx)) as List<dynamic>;
            completer.complete(decoded.isNotEmpty ? decoded.first : null);
          } catch (e) {
            completer.completeError(e);
          }
        }
      }
      return;
    }

    // Socket.IO EVENT: "42/chat,[\"event\",payload]"
    if (frame.startsWith('42/chat,')) {
      final jsonPart = frame.substring('42/chat,'.length);
      try {
        final decoded = jsonDecode(jsonPart) as List<dynamic>;
        if (decoded.isEmpty) return;
        final event = decoded[0] as String;
        final payload = decoded.length > 1 ? decoded[1] : null;
        _dispatchEvent(event, payload);
      } catch (_) {}
    }
  }

  void _dispatchEvent(String event, dynamic payload) {
    if (payload is! Map<String, dynamic>) return;
    switch (event) {
      case 'message:new':
        _messageNewCtrl.add(ChatMessage.fromJson(payload));
        break;
      case 'message:deleted':
        final chId = payload['channelId'] as String? ?? '';
        final msgId = payload['messageId'] as String? ?? '';
        if (chId.isNotEmpty && msgId.isNotEmpty) {
          _messageDeletedCtrl.add((channelId: chId, messageId: msgId));
        }
        break;
      case 'channel:read':
        final chId = payload['channelId'] as String? ?? '';
        final uId = payload['userId'] as String? ?? '';
        final readAt = DateTime.tryParse(payload['readAt'] as String? ?? '') ?? DateTime.now();
        if (chId.isNotEmpty && uId.isNotEmpty) {
          _channelReadCtrl.add((channelId: chId, userId: uId, readAt: readAt));
        }
        break;
      case 'channel:new':
        final chId = payload['channelId'] as String? ?? '';
        if (chId.isNotEmpty) _channelNewCtrl.add(chId);
        break;
      case 'presence:update':
        final uId = payload['userId'] as String? ?? '';
        final online = payload['online'] as bool? ?? false;
        if (uId.isNotEmpty) _presenceCtrl.add((userId: uId, online: online));
        break;
      case 'typing':
        final chId = payload['channelId'] as String? ?? '';
        final uId = payload['userId'] as String? ?? '';
        final typing = payload['typing'] as bool? ?? false;
        if (chId.isNotEmpty && uId.isNotEmpty) {
          _typingCtrl.add((channelId: chId, userId: uId, typing: typing));
        }
        break;
    }
  }

  Future<dynamic> _emitWithAck(String event, [dynamic data]) async {
    if (!_connected || _socket == null) {
      await connect();
    }
    if (!_connected || _socket == null) {
      throw ApiException(message: 'Chat connection unavailable. Please try again.');
    }
    final id = _ackSeq++;
    final completer = Completer<dynamic>();
    _pendingAcks[id] = completer;

    final body = data != null ? [event, data] : [event];
    _socket!.add('42/chat,$id${jsonEncode(body)}');

    return completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        _pendingAcks.remove(id);
        throw ApiException(message: 'Message timed out. Please try again.');
      },
    );
  }

  Future<ChatMessage> sendMessage({
    required String channelId,
    required String body,
    String? replyToId,
  }) async {
    final res = await _emitWithAck('message:send', {
      'channelId': channelId,
      'body': body,
      if (replyToId != null) 'replyToId': replyToId,
    });
    if (res is Map<String, dynamic>) {
      if (res['ok'] == true && res['message'] is Map<String, dynamic>) {
        return ChatMessage.fromJson(res['message'] as Map<String, dynamic>);
      }
      throw ApiException(message: res['error'] as String? ?? 'Could not send message.');
    }
    throw ApiException(message: 'Unexpected chat response.');
  }

  Future<List<String>> queryPresence() async {
    if (!_connected || _socket == null) return [];
    try {
      final res = await _emitWithAck('presence:query');
      if (res is Map<String, dynamic> && res['online'] is List) {
        return (res['online'] as List).map((e) => e.toString()).toList();
      }
    } catch (_) {}
    return [];
  }

  void sendTyping(String channelId, bool typing) {
    if (!_connected || _socket == null) return;
    _socket!.add('42/chat,${jsonEncode(['typing', {'channelId': channelId, 'typing': typing}])}');
  }

  void _handleClosed() {
    _connected = false;
    _sub?.cancel();
    _sub = null;
    _socket = null;
    for (final c in _pendingAcks.values) {
      if (!c.isCompleted) {
        c.completeError(ApiException(message: 'Chat disconnected.'));
      }
    }
    _pendingAcks.clear();
    _connectionCtrl.add(false);
  }

  Future<void> disconnect() async {
    try {
      await _socket?.close();
    } catch (_) {}
    _handleClosed();
  }
}
