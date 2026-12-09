/// Live Chat Models matching backend `ChatService` & `ChatGateway` responses.

class ChatPeer {
  final String id;
  final String name;

  const ChatPeer({required this.id, required this.name});

  factory ChatPeer.fromJson(Map<String, dynamic> json) {
    return ChatPeer(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Runner',
    );
  }
}

class ChatLastMessage {
  final String? body;
  final DateTime at;
  final bool mine;

  const ChatLastMessage({
    this.body,
    required this.at,
    required this.mine,
  });

  factory ChatLastMessage.fromJson(Map<String, dynamic> json) {
    return ChatLastMessage(
      body: json['body'] as String?,
      at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
      mine: json['mine'] as bool? ?? false,
    );
  }
}

class ChatChannel {
  final String id;
  final String kind; // 'PUBLIC' | 'ROLE' | 'DIRECT'
  final String name;
  final String? description;
  final bool canPost;
  final int unread;
  final ChatPeer? peer;
  final DateTime? peerReadAt;
  final ChatLastMessage? lastMessage;

  const ChatChannel({
    required this.id,
    required this.kind,
    required this.name,
    this.description,
    required this.canPost,
    required this.unread,
    this.peer,
    this.peerReadAt,
    this.lastMessage,
  });

  bool get isDirect => kind == 'DIRECT';

  factory ChatChannel.fromJson(Map<String, dynamic> json) {
    final readAtRaw = json['peerReadAt'] as String?;
    return ChatChannel(
      id: json['id'] as String? ?? '',
      kind: json['kind'] as String? ?? 'PUBLIC',
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      canPost: json['canPost'] as bool? ?? true,
      unread: (json['unread'] as num?)?.toInt() ?? 0,
      peer: json['peer'] is Map<String, dynamic>
          ? ChatPeer.fromJson(json['peer'] as Map<String, dynamic>)
          : null,
      peerReadAt: readAtRaw != null ? DateTime.tryParse(readAtRaw) : null,
      lastMessage: json['lastMessage'] is Map<String, dynamic>
          ? ChatLastMessage.fromJson(json['lastMessage'] as Map<String, dynamic>)
          : null,
    );
  }

  ChatChannel copyWith({
    int? unread,
    DateTime? peerReadAt,
    ChatLastMessage? lastMessage,
  }) {
    return ChatChannel(
      id: id,
      kind: kind,
      name: name,
      description: description,
      canPost: canPost,
      unread: unread ?? this.unread,
      peer: peer,
      peerReadAt: peerReadAt ?? this.peerReadAt,
      lastMessage: lastMessage ?? this.lastMessage,
    );
  }
}

class ChatSender {
  final String id;
  final String name;
  final bool staff;

  const ChatSender({required this.id, required this.name, this.staff = false});

  factory ChatSender.fromJson(Map<String, dynamic> json) {
    return ChatSender(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Member',
      staff: json['staff'] as bool? ?? false,
    );
  }
}

class ChatReply {
  final String id;
  final String? body;
  final bool deleted;
  final ChatPeer? sender;

  const ChatReply({
    required this.id,
    this.body,
    required this.deleted,
    this.sender,
  });

  factory ChatReply.fromJson(Map<String, dynamic> json) {
    return ChatReply(
      id: json['id'] as String? ?? '',
      body: json['body'] as String?,
      deleted: json['deleted'] as bool? ?? false,
      sender: json['sender'] is Map<String, dynamic>
          ? ChatPeer.fromJson(json['sender'] as Map<String, dynamic>)
          : null,
    );
  }
}

class ChatMessage {
  final String id;
  final String channelId;
  final String? body;
  final bool deleted;
  final DateTime createdAt;
  final ChatSender? sender;
  final ChatReply? replyTo;

  const ChatMessage({
    required this.id,
    required this.channelId,
    this.body,
    required this.deleted,
    required this.createdAt,
    this.sender,
    this.replyTo,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String? ?? '',
      channelId: json['channelId'] as String? ?? '',
      body: json['body'] as String?,
      deleted: json['deleted'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      sender: json['sender'] is Map<String, dynamic>
          ? ChatSender.fromJson(json['sender'] as Map<String, dynamic>)
          : null,
      replyTo: json['replyTo'] is Map<String, dynamic>
          ? ChatReply.fromJson(json['replyTo'] as Map<String, dynamic>)
          : null,
    );
  }

  ChatMessage copyWith({bool? deleted, String? body}) {
    return ChatMessage(
      id: id,
      channelId: channelId,
      body: deleted == true ? null : (body ?? this.body),
      deleted: deleted ?? this.deleted,
      createdAt: createdAt,
      sender: sender,
      replyTo: replyTo,
    );
  }
}

class ChatPerson {
  final String id;
  final String name;
  final String? role;

  const ChatPerson({required this.id, required this.name, this.role});

  factory ChatPerson.fromJson(Map<String, dynamic> json) {
    return ChatPerson(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      role: json['role'] as String?,
    );
  }
}

const List<String> kChatReportReasons = [
  'Harassment or abuse',
  'Spam or scam',
  'Inappropriate content',
  'Impersonation',
  'Other',
];
