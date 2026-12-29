/// Where a community runs (backend CommunityGroundView). One per community.
class CommunityGround {
  final String name;
  final String? area;
  final String? mapUrl;
  final String? schedule;
  final String? meetingNote;

  /// Where members must be to check in to training, and how close (metres).
  final double? latitude;
  final double? longitude;
  final int? radiusM;

  const CommunityGround({
    required this.name,
    this.area,
    this.mapUrl,
    this.schedule,
    this.meetingNote,
    this.latitude,
    this.longitude,
    this.radiusM,
  });

  bool get hasPoint => latitude != null && longitude != null;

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
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      radiusM: (json['radiusM'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    if ((area ?? '').trim().isNotEmpty) 'area': area!.trim(),
    if ((mapUrl ?? '').trim().isNotEmpty) 'mapUrl': mapUrl!.trim(),
    if ((schedule ?? '').trim().isNotEmpty) 'schedule': schedule!.trim(),
    if ((meetingNote ?? '').trim().isNotEmpty)
      'meetingNote': meetingNote!.trim(),
    if (hasPoint) 'latitude': latitude,
    if (hasPoint) 'longitude': longitude,
    if (radiusM != null) 'radiusM': radiusM,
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
  final String? frozenReason; // owner only
  final LimitAppeal? limitAppeal; // owner only
  final String ownerName; // detail only
  final int adminCount; // detail only
  final String createdAt;

  const ClubCommunity({
    this.frozenReason,
    this.limitAppeal,
    this.ownerName = '',
    this.adminCount = 0,
    this.createdAt = '',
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
      frozenReason: json['frozenReason'] as String?,
      limitAppeal: json['limitAppeal'] is Map
          ? LimitAppeal.fromJson(
              (json['limitAppeal'] as Map).cast<String, dynamic>(),
            )
          : null,
      ownerName: json['ownerName'] as String? ?? '',
      adminCount: (json['adminCount'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}

/// A request to the organisers for a higher limit (members of one community, or communities owned).
class LimitAppeal {
  final String status; // NONE | PENDING | APPROVED | REJECTED
  final int? requested;
  final String? reason;
  final String? note;

  const LimitAppeal({
    this.status = 'NONE',
    this.requested,
    this.reason,
    this.note,
  });

  bool get isPending => status == 'PENDING';

  factory LimitAppeal.fromJson(Map<String, dynamic> json) => LimitAppeal(
    status: json['status'] as String? ?? 'NONE',
    requested: (json['requested'] as num?)?.toInt(),
    reason: json['reason'] as String?,
    note: json['note'] as String?,
  );
}

/// How many communities an organiser may own.
class CommunityQuota {
  final int max;
  final int used;
  final int remaining;
  final LimitAppeal appeal;

  const CommunityQuota({
    required this.max,
    required this.used,
    required this.remaining,
    this.appeal = const LimitAppeal(),
  });

  factory CommunityQuota.fromJson(Map<String, dynamic> json) {
    final max = (json['max'] as num?)?.toInt() ?? 0;
    final used = (json['used'] as num?)?.toInt() ?? 0;
    return CommunityQuota(
      max: max,
      used: used,
      remaining:
          (json['remaining'] as num?)?.toInt() ?? (max - used).clamp(0, max),
      appeal: json['appeal'] is Map
          ? LimitAppeal.fromJson(
              (json['appeal'] as Map).cast<String, dynamic>(),
            )
          : const LimitAppeal(),
    );
  }
}

/// One of the organiser's own registered runners, offered in the member picker.
class RosterRunner {
  final String id;
  final String name;
  final String email;
  final String? registrationNumber;
  final String? distance;

  const RosterRunner({
    required this.id,
    required this.name,
    this.email = '',
    this.registrationNumber,
    this.distance,
  });

  factory RosterRunner.fromJson(Map<String, dynamic> json) => RosterRunner(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? 'Runner',
    email: json['email'] as String? ?? '',
    registrationNumber: json['registrationNumber'] as String?,
    distance: json['distance'] as String?,
  );
}

class CommunityJoinRequest {
  final String id;
  final String? note;
  final String createdAt;
  final String personId;
  final String personName;
  final String? personRole;
  final String? personAvatarUrl;

  const CommunityJoinRequest({
    required this.id,
    this.note,
    required this.createdAt,
    required this.personId,
    required this.personName,
    this.personRole,
    this.personAvatarUrl,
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
      personAvatarUrl: person['avatarUrl'] as String?,
    );
  }
}

class CommunityMember {
  final String id;
  final String name;
  final String? role;
  final bool isOwner;
  final String joinedAt;
  final String memberRole; // OWNER | ADMIN | MEMBER
  final String? avatarUrl;

  const CommunityMember({
    this.memberRole = 'MEMBER',
    this.avatarUrl,
    required this.id,
    required this.name,
    this.role,
    required this.isOwner,
    required this.joinedAt,
  });

  bool get isAdmin => memberRole == 'ADMIN';

  factory CommunityMember.fromJson(Map<String, dynamic> json) {
    return CommunityMember(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Participant',
      role: json['role'] as String?,
      isOwner: json['isOwner'] as bool? ?? false,
      memberRole:
          json['memberRole'] as String? ??
          (json['isOwner'] == true ? 'OWNER' : 'MEMBER'),
      joinedAt: json['joinedAt'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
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
  final String? replyAuthor;
  final String? replyBody;
  final String? replyId;
  final String? senderAvatarUrl;

  const ChatMessage({
    this.replyAuthor,
    this.replyBody,
    this.replyId,
    this.senderAvatarUrl,
    required this.id,
    required this.channelId,
    this.body,
    required this.deleted,
    required this.createdAt,
    this.senderId,
    required this.senderName,
    this.senderIsStaff = false,
  });

  ChatMessage asDeleted() => ChatMessage(
    id: id,
    channelId: channelId,
    deleted: true,
    createdAt: createdAt,
    senderId: senderId,
    senderName: senderName,
    senderIsStaff: senderIsStaff,
    senderAvatarUrl: senderAvatarUrl,
  );

  /// The message this one quotes was removed.
  ChatMessage withoutQuote() => ChatMessage(
    id: id,
    channelId: channelId,
    body: body,
    deleted: deleted,
    createdAt: createdAt,
    senderId: senderId,
    senderName: senderName,
    senderIsStaff: senderIsStaff,
    senderAvatarUrl: senderAvatarUrl,
    replyId: replyId,
    replyAuthor: replyAuthor,
    replyBody: 'Message removed',
  );

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final sender = (json['sender'] as Map?)?.cast<String, dynamic>();
    final reply = (json['replyTo'] as Map?)?.cast<String, dynamic>();
    return ChatMessage(
      replyId: reply?['id'] as String?,
      replyAuthor: (reply?['sender'] as Map?)?['name'] as String?,
      replyBody: reply == null
          ? null
          : (reply['deleted'] == true
                ? 'Message removed'
                : reply['body'] as String? ?? ''),
      id: json['id'] as String? ?? '',
      channelId: json['channelId'] as String? ?? '',
      body: json['body'] as String?,
      deleted: json['deleted'] as bool? ?? false,
      createdAt: json['createdAt'] as String? ?? '',
      senderId: sender?['id'] as String?,
      senderName: sender?['name'] as String? ?? 'Former member',
      senderAvatarUrl: sender?['avatarUrl'] as String?,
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
  final bool lastMessageMine;
  final int? memberCount;
  final bool canModerate;
  final bool frozen;
  final bool adminsOnly;
  final String? communityId; // COMMUNITY only
  final String? peerAvatarUrl; // DIRECT only
  final String?
  peerReadAt; // DIRECT only: when the other person last read the chat

  const ChatChannel({
    this.lastMessageMine = false,
    this.memberCount,
    this.canModerate = false,
    this.frozen = false,
    this.adminsOnly = false,
    this.communityId,
    this.peerAvatarUrl,
    this.peerReadAt,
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
      lastMessageAt: last?['at'] as String?,
      lastMessageMine: last?['mine'] as bool? ?? false,
      memberCount: (json['memberCount'] as num?)?.toInt(),
      canModerate: json['canModerate'] as bool? ?? false,
      frozen: json['frozen'] as bool? ?? false,
      adminsOnly: json['adminsOnly'] as bool? ?? false,
      communityId: json['communityId'] as String?,
      peerAvatarUrl: peer?['avatarUrl'] as String?,
      peerReadAt: json['peerReadAt'] as String?,
    );
  }

  ChatChannel _copy({
    int? unread,
    String? peerReadAt,
    ({String? body, String at, bool mine})? last,
  }) => ChatChannel(
    id: id,
    kind: kind,
    name: name,
    description: description,
    canPost: canPost,
    unread: unread ?? this.unread,
    peerId: peerId,
    peerName: peerName,
    peerAvatarUrl: peerAvatarUrl,
    peerReadAt: peerReadAt ?? this.peerReadAt,
    lastMessageBody: last == null ? lastMessageBody : last.body,
    lastMessageAt: last == null ? lastMessageAt : last.at,
    lastMessageMine: last == null ? lastMessageMine : last.mine,
    memberCount: memberCount,
    canModerate: canModerate,
    frozen: frozen,
    adminsOnly: adminsOnly,
    communityId: communityId,
  );

  /// With a message that just arrived; [open] means the person is looking at this chat.
  ChatChannel withMessage(
    ChatMessage m, {
    required bool mine,
    required bool open,
  }) => _copy(
    unread: open ? 0 : (mine ? unread : unread + 1),
    last: (body: m.body, at: m.createdAt, mine: mine),
  );

  ChatChannel readByPeer(String at) => _copy(peerReadAt: at);
}

class ChatPerson {
  final String id;
  final String name;
  final String? role;
  final String? avatarUrl;

  const ChatPerson({
    required this.id,
    required this.name,
    this.role,
    this.avatarUrl,
  });

  factory ChatPerson.fromJson(Map<String, dynamic> json) {
    return ChatPerson(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Participant',
      role: json['role'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
    );
  }
}
