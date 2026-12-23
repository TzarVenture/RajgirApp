/// Where a community runs (backend CommunityGroundView). One per community.
class CommunityGround {
  final String name;
  final String? area;
  final String? mapUrl;
  final String? schedule;
  final String? meetingNote;

  const CommunityGround({
    required this.name,
    this.area,
    this.mapUrl,
    this.schedule,
    this.meetingNote,
  });

  static CommunityGround? fromJson(dynamic json) {
    if (json is! Map) return null;
    final name = json['name'] as String? ?? '';
    if (name.isEmpty) return null;
    return CommunityGround(
      name: name,
      area: json['area'] as String?,
      mapUrl: json['mapUrl'] as String?,
      schedule: json['schedule'] as String?,
      meetingNote: json['meetingNote'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    if ((area ?? '').trim().isNotEmpty) 'area': area!.trim(),
    if ((mapUrl ?? '').trim().isNotEmpty) 'mapUrl': mapUrl!.trim(),
    if ((schedule ?? '').trim().isNotEmpty) 'schedule': schedule!.trim(),
    if ((meetingNote ?? '').trim().isNotEmpty)
      'meetingNote': meetingNote!.trim(),
  };
}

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
  final CommunityGround? ground;
  final String? groundName;
  final String visibility; // PUBLIC | PRIVATE
  final int maxMembers;
  final bool isFull;
  final bool frozen;
  final String? myRole; // OWNER | ADMIN | MEMBER
  final bool adminsOnlyPost;

  const ClubCommunity({
    this.ground,
    this.groundName,
    this.visibility = 'PUBLIC',
    this.maxMembers = 0,
    this.isFull = false,
    this.frozen = false,
    this.myRole,
    this.adminsOnlyPost = false,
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
  bool get canManage => isOwner || myRole == 'ADMIN';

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
      ground: CommunityGround.fromJson(json['ground']),
      groundName:
          json['groundName'] as String? ??
          (json['ground'] is Map ? json['ground']['name'] as String? : null),
      visibility: json['visibility'] as String? ?? 'PUBLIC',
      maxMembers: (json['maxMembers'] as num?)?.toInt() ?? 0,
      isFull: json['isFull'] as bool? ?? false,
      frozen: json['frozen'] as bool? ?? false,
      myRole: json['myRole'] as String?,
      adminsOnlyPost: json['adminsOnlyPost'] as bool? ?? false,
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
    final person =
        (json['person'] as Map?)?.cast<String, dynamic>() ?? const {};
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

  const ChatPerson({required this.id, required this.name, this.role});

  factory ChatPerson.fromJson(Map<String, dynamic> json) {
    return ChatPerson(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Participant',
      role: json['role'] as String?,
    );
  }
}
