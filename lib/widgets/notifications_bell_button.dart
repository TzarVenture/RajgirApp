import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../providers/unread_provider.dart';
import '../screens/profile/notifications_screen.dart';

/// The bell in the app bar: how many notifications are unread, and the way to all of them.
class NotificationsBellButton extends StatelessWidget {
  final VoidCallback? onOpenChatTab;
  const NotificationsBellButton({super.key, this.onOpenChatTab});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: UnreadCounts(),
    builder: (context, _) => IconButton(
      tooltip: 'Notifications',
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => NotificationsScreen(onOpenChatTab: onOpenChatTab),
        ),
      ),
      icon: CountBadge(
        count: UnreadCounts().notifications,
        child: Icon(
          Icons.notifications_outlined,
          size: 22,
          color: AppTheme.obsidianHeadings,
        ),
      ),
    ),
  );
}
