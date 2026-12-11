class ClubCommunity {
  final String id;
  final String name;
  final String description;
  final String city;
  final String? focus;
  final String clubName;
  final int memberCount;
  final String myStatus; // OWNER | MEMBER | PENDING | REJECTED | NONE
  final String? channelId;
  final int pendingRequests;

  const ClubCommunity({
    required this.id,
    required this.name,
    required this.description,
    required this.city,
    this.focus,
    required this.clubName,
    required this.memberCount,
    required this.myStatus,
    this.channelId,
    this.pendingRequests = 0,
  });

  bool get isOwner => myStatus == 'OWNER';
  bool get isMember => myStatus == 'MEMBER' || myStatus == 'OWNER';
  bool get isPending => myStatus == 'PENDING';

  factory ClubCommunity.fromJson(Map<String, dynamic> json) {
    return ClubCommunity(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      city: json['city'] as String? ?? '',
      focus: json['focus'] as String?,
      clubName: json['clubName'] as String? ?? '',
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
      myStatus: json['myStatus'] as String? ?? 'NONE',
      channelId: json['channelId'] as String?,
      pendingRequests: (json['pendingRequests'] as num?)?.toInt() ?? 0,
    );
  }
}

class CommunityJoinRequest {
  final String id;
  final String? note;
  final String createdAt;
  final String personId;
  final String personName;
  final String? personRole;

  const CommunityJoinRequest({
    required this.id,
    this.note,
    required this.createdAt,
    required this.personId,
    required this.personName,
    this.personRole,
  });

  factory CommunityJoinRequest.fromJson(Map<String, dynamic> json) {
    final person = (json['person'] as Map?)?.cast<String, dynamic>() ?? const {};
    return CommunityJoinRequest(
      id: json['id'] as String? ?? '',
      note: json['note'] as String?,
      createdAt: json['createdAt'] as String? ?? '',
      personId: person['id'] as String? ?? '',
      personName: person['name'] as String? ?? 'Participant',
      personRole: person['role'] as String?,
    );
  }
}

class CommunityMember {
  final String id;
  final String name;
  final String? role;
  final bool isOwner;
  final String joinedAt;

  const CommunityMember({
    required this.id,
    required this.name,
    this.role,
    required this.isOwner,
    required this.joinedAt,
  });

  factory CommunityMember.fromJson(Map<String, dynamic> json) {
    return CommunityMember(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Participant',
      role: json['role'] as String?,
      isOwner: json['isOwner'] as bool? ?? false,
      joinedAt: json['joinedAt'] as String? ?? '',
    );
  }
}

class ChatMessage {
  final String id;
  final String channelId;
  final String? body;
  final bool deleted;
  final String createdAt;
  final String? senderId;
  final String senderName;
  final bool senderIsStaff;

  const ChatMessage({
    required this.id,
    required this.channelId,
    this.body,
    required this.deleted,
    required this.createdAt,
    this.senderId,
    required this.senderName,
    this.senderIsStaff = false,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final sender = (json['sender'] as Map?)?.cast<String, dynamic>();
    return ChatMessage(
      id: json['id'] as String? ?? '',
      channelId: json['channelId'] as String? ?? '',
      body: json['body'] as String?,
      deleted: json['deleted'] as bool? ?? false,
      createdAt: json['createdAt'] as String? ?? '',
      senderId: sender?['id'] as String?,
      senderName: sender?['name'] as String? ?? 'Member',
      senderIsStaff: sender?['staff'] as bool? ?? false,
    );
  }
}

class ChatChannel {
  final String id;
  final String kind; // PUBLIC | ROLE | DIRECT | COMMUNITY
  final String name;
  final String? description;
  final bool canPost;
  final int unread;
  final String? peerId;
  final String? peerName;
  final String? lastMessageBody;
  final String? lastMessageAt;

  const ChatChannel({
    required this.id,
    required this.kind,
    required this.name,
    this.description,
    required this.canPost,
    required this.unread,
    this.peerId,
    this.peerName,
    this.lastMessageBody,
    this.lastMessageAt,
  });

  factory ChatChannel.fromJson(Map<String, dynamic> json) {
    final peer = (json['peer'] as Map?)?.cast<String, dynamic>();
    final last = (json['lastMessage'] as Map?)?.cast<String, dynamic>();
    return ChatChannel(
      id: json['id'] as String? ?? '',
      kind: json['kind'] as String? ?? 'PUBLIC',
      name: json['name'] as String? ?? 'Channel',
      description: json['description'] as String?,
      canPost: json['canPost'] as bool? ?? true,
      unread: (json['unread'] as num?)?.toInt() ?? 0,
      peerId: peer?['id'] as String?,
      peerName: peer?['name'] as String?,
      lastMessageBody: last?['body'] as String?,
      lastMessageAt: last?['createdAt'] as String?,
    );
  }
}

class ChatPerson {
  final String id;
  final String name;
  final String? role;

  const ChatPerson({
    required this.id,
    required this.name,
    this.role,
  });

  factory ChatPerson.fromJson(Map<String, dynamic> json) {
    return ChatPerson(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Participant',
      role: json['role'] as String?,
    );
  }
}
