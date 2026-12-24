import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../providers/auth_provider.dart';

typedef ChatEvent = ({String name, Map<String, dynamic> data});

/// The one live connection of the app, shared by the chat and community screens (the server allows
/// five per person). It is open while a screen listens and reconnects by itself.
///
/// Besides the server's events it sends `ready` after every (re)connect, when a screen should read
/// again what it may have missed, and `down` when the connection is lost.
class ChatLive with WidgetsBindingObserver {
  ChatLive._();
  static final instance = ChatLive._();

  /// Events that mean the communities or chats of this person changed.
  static const listChanges = {
    'ready',
    'community:update',
    'channel:new',
    'channel:removed',
  };

  static const _serverEvents = [
    'message:new',
    'message:deleted',
    'channel:new',
    'channel:removed',
    'channel:read',
    'community:update',
    'typing',
    'presence:update',
  ];

  late final _events = StreamController<ChatEvent>.broadcast(
    sync: true,
    onListen: _start,
    onCancel: _stop,
  );
  io.Socket? _socket;
  Timer? _retry;
  int _attempts = 0;
  bool _live = false;
  String? _userId;

  /// Goes up whenever a connection is dropped on purpose, so late answers for it are ignored.
  int _run = 0;
  bool _connecting = false;

  bool get isLive => _live;
  Stream<ChatEvent> get events => _events.stream;

  /// Lets a test act as the server.
  @visibleForTesting
  void debugReceive(ChatEvent event) => _events.add(event);

  void _start() {
    WidgetsBinding.instance.addObserver(this);
    AuthProvider().addListener(_onAuth);
    _userId = AuthProvider().currentUser?.id;
    _connect();
  }

  void _stop() {
    WidgetsBinding.instance.removeObserver(this);
    AuthProvider().removeListener(_onAuth);
    _close();
  }

  void _close() {
    _run++;
    _connecting = false;
    _attempts = 0;
    _retry?.cancel();
    _socket?.dispose();
    _socket = null;
    _live = false;
  }

  /// Another person signed in: their messages must never arrive over the old connection.
  void _onAuth() {
    final id = AuthProvider().currentUser?.id;
    if (id == _userId) return;
    _userId = id;
    _close();
    if (id != null) _connect();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) retryNow();
  }

  /// Connects at once instead of waiting for the next try.
  void retryNow() {
    if (_live || !_events.hasListener) return;
    _attempts = 0;
    _connect();
  }

  Future<void> _connect() async {
    if (_connecting || _live) return;
    _connecting = true;
    _retry?.cancel();
    final run = _run;
    try {
      // Each ticket works for one connection, so a reconnect always asks for a new one.
      final ticket = await ApiClient().getChatTicket();
      final base = Uri.parse(await SessionStorage.getApiBaseUrl());
      if (run != _run) return;
      final old = _socket;
      _socket = null;
      old?.dispose();
      final socket = _socket = io.io(
        '${base.origin}/chat',
        io.OptionBuilder()
            .setTransports(['websocket', 'polling'])
            .setAuth({'ticket': ticket})
            .disableAutoConnect()
            .disableReconnection()
            .enableForceNew()
            .build(),
      );
      void down(Object? _) {
        if (run != _run || socket != _socket) return;
        final was = _live;
        _live = false;
        if (was) _events.add((name: 'down', data: const {}));
        _retryLater();
      }

      socket.on('ready', (_) {
        if (run != _run) return;
        _attempts = 0;
        _live = true;
        _events.add((name: 'ready', data: const {}));
      });
      for (final name in _serverEvents) {
        socket.on(name, (data) {
          if (run == _run && data is Map) {
            _events.add((name: name, data: data.cast<String, dynamic>()));
          }
        });
      }
      socket
        ..onConnectError(down)
        ..onDisconnect(down)
        ..connect();
    } catch (_) {
      if (run == _run) _retryLater();
    } finally {
      if (run == _run) _connecting = false;
    }
  }

  void _retryLater() {
    if (_retry?.isActive ?? false) return;
    final seconds = (2 << _attempts.clamp(0, 4)).clamp(2, 30);
    _attempts++;
    _retry = Timer(Duration(seconds: seconds), _connect);
  }

  void emit(String event, Map<String, dynamic> data) {
    if (_live) _socket?.emit(event, data);
  }

  /// Sends [event] and waits for the server's answer; null when none came in time.
  Future<Map<String, dynamic>?> request(
    String event,
    Map<String, dynamic> data,
  ) async {
    final socket = _socket;
    if (socket == null || !_live) return null;
    final done = Completer<dynamic>();
    socket.emitWithAck(
      event,
      data,
      ack: (resp) {
        if (!done.isCompleted) done.complete(resp);
      },
    );
    final resp = await done.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => null,
    );
    return resp is Map ? resp.cast<String, dynamic>() : null;
  }
}
