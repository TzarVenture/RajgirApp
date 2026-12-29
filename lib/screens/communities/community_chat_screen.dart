import 'package:flutter/material.dart';

import '../../models/community_model.dart';
import '../chat/chat_channel_screen.dart';

/// The group chat of a community I belong to.
class CommunityChatScreen extends StatelessWidget {
  final ClubCommunity community;
  const CommunityChatScreen({super.key, required this.community});

  @override
  Widget build(BuildContext context) {
    final channelId = community.channelId;
    if (channelId == null || channelId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(community.name)),
        body: const Center(
          child: Text('Group chat is not available for this community yet.'),
        ),
      );
    }
    return ChatChannelScreen(
      channel: ChatChannel(
        id: channelId,
        communityId: community.id,
        kind: 'COMMUNITY',
        name: community.name,
        canPost:
            !community.frozen &&
            (!community.adminsOnlyPost || community.canManage),
        unread: 0,
        memberCount: community.memberCount,
        canModerate: community.canManage,
        frozen: community.frozen,
        adminsOnly: community.adminsOnlyPost,
      ),
    );
  }
}
