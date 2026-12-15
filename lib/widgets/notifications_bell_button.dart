import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/storage/session_storage.dart';
import '../models/user_model.dart';
import '../screens/runner/runner_dashboard_screen.dart';
import '../screens/runner/runner_medical_screen.dart';
import '../screens/runner/runner_payment_screen.dart';

enum NotificationCategory { all, race, payments, chat, system }

class AppNotificationItem {
  final String id;
  final String? serverId;
  final String title;
  final String subtitle;
  final NotificationCategory category;
  final bool isRead;
  final VoidCallback? onTap;

  const AppNotificationItem({
    required this.id,
    this.serverId,
    required this.title,
    required this.subtitle,
    required this.category,
    this.isRead = false,
    this.onTap,
  });

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      serverId: serverId,
      title: title,
      subtitle: subtitle,
      category: category,
      isRead: isRead ?? this.isRead,
      onTap: onTap,
    );
  }
}

class NotificationsBellButton extends StatefulWidget {
  final VoidCallback? onOpenChatTab;
  const NotificationsBellButton({super.key, this.onOpenChatTab});

  @override
  State<NotificationsBellButton> createState() => _NotificationsBellButtonState();
}

class _NotificationsBellButtonState extends State<NotificationsBellButton> {
  int _badgeCount = 0;

  @override
  void initState() {
    super.initState();
    _refreshBadge();
  }

  Future<void> _refreshBadge() async {
    final res = await _loadNotifications(context, navigate: false);
    if (mounted) setState(() => _badgeCount = res.unreadCount);
  }

  NotificationCategory _mapBackendCategory(String? raw) {
    switch ((raw ?? '').toUpperCase()) {
      case 'RACE':
        return NotificationCategory.race;
      case 'PAYMENT':
        return NotificationCategory.payments;
      case 'CHAT':
        return NotificationCategory.chat;
      default:
        return NotificationCategory.system;
    }
  }

  VoidCallback? _resolveAction(BuildContext ctx, String? category, String? href, ApiUser user) {
    final cat = (category ?? '').toUpperCase();
    final path = (href ?? '').toLowerCase();
    if (cat == 'CHAT' || path.contains('chat')) {
      return () => widget.onOpenChatTab?.call();
    }
    if (user.role == ApiRole.RUNNER && (cat == 'RACE' || cat == 'PAYMENT' || path.contains('runner'))) {
      return () {
        Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()));
      };
    }
    return null;
  }

  Future<({List<AppNotificationItem> items, int unreadCount})> _loadNotifications(
    BuildContext ctx, {
    bool navigate = true,
  }) async {
    final token = await SessionStorage.getAccessToken();
    final user = await SessionStorage.getCachedUser();
    if (token == null || token.isEmpty || user == null) {
      return (items: <AppNotificationItem>[], unreadCount: 0);
    }

    final items = <AppNotificationItem>[];
    int serverUnread = 0;

    // 1. Live backend notifications (/notifications/me)
    try {
      final server = await ApiClient().getMyNotifications(limit: 40);
      serverUnread = server.unreadCount;
      for (final raw in server.items) {
        final id = raw['id'] as String? ?? '';
        final catStr = raw['category'] as String?;
        final href = raw['href'] as String?;
        items.add(
          AppNotificationItem(
            id: 'srv-$id',
            serverId: id,
            title: raw['title'] as String? ?? 'Notification',
            subtitle: raw['message'] as String? ?? '',
            category: _mapBackendCategory(catStr),
            isRead: raw['isRead'] as bool? ?? false,
            onTap: navigate ? _resolveAction(ctx, catStr, href, user) : null,
          ),
        );
      }
    } catch (_) {}

    // 2. Actionable runner & chat reminders if not already covered
    if (user.role == ApiRole.RUNNER) {
      try {
        final status = await ApiClient().getRunnerMeStatus();
        final reg = status.registration;
        if (status.raceNotChosen) {
          items.add(
            AppNotificationItem(
              id: 'choose-race',
              title: 'Pick your race category',
              subtitle: 'Your athlete profile is saved. Choose a race to confirm entry.',
              category: NotificationCategory.race,
              onTap: navigate
                  ? () {
                      Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()));
                    }
                  : null,
            ),
          );
        } else if (reg != null) {
          if (reg.paymentStatus != 'CONFIRMED') {
            items.add(
              AppNotificationItem(
                id: 'pay-pending',
                title: 'Payment pending (₹${reg.netAmount})',
                subtitle: 'Complete payment to confirm entry and unlock your Expo QR Pass.',
                category: NotificationCategory.payments,
                onTap: navigate
                    ? () {
                        Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => RunnerPaymentScreen(registration: reg)));
                      }
                    : null,
              ),
            );
          }
          if (reg.medicalUpdatedAt == null) {
            items.add(
              AppNotificationItem(
                id: 'medical-review',
                title: 'Review medical & emergency details',
                subtitle: 'Confirm your blood group and emergency contact before race day.',
                category: NotificationCategory.race,
                onTap: navigate
                    ? () {
                        Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => RunnerMedicalScreen(registration: reg)));
                      }
                    : null,
              ),
            );
          }
        }
      } catch (_) {}
    }

    try {
      final unread = await ApiClient().getChatUnreadCount();
      if (unread > 0) {
        items.add(
          AppNotificationItem(
            id: 'chat-unread',
            title: '$unread unread chat message${unread == 1 ? "" : "s"}',
            subtitle: 'Tap to open Chat & Community.',
            category: NotificationCategory.chat,
            onTap: navigate ? () => widget.onOpenChatTab?.call() : null,
          ),
        );
      }
    } catch (_) {}

    final clientUnread = items.where((i) => i.serverId == null).length;
    return (items: items, unreadCount: serverUnread + clientUnread);
  }

  Future<void> _openSheet() async {
    NotificationCategory selectedTab = NotificationCategory.all;
    final loaded = await _loadNotifications(context, navigate: true);
    var items = List<AppNotificationItem>.from(loaded.items);
    if (mounted) setState(() => _badgeCount = loaded.unreadCount);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final visible = items.where((i) => selectedTab == NotificationCategory.all || i.category == selectedTab).toList();
          final hasUnreadServer = items.any((i) => i.serverId != null && !i.isRead);

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Notifications', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      Row(
                        children: [
                          if (hasUnreadServer)
                            TextButton(
                              onPressed: () async {
                                try {
                                  await ApiClient().markAllNotificationsRead();
                                  setSheetState(() {
                                    items = items.map((e) => e.serverId != null ? e.copyWith(isRead: true) : e).toList();
                                  });
                                  if (mounted) {
                                    setState(() {
                                      _badgeCount = items.where((i) => i.serverId == null).length;
                                    });
                                  }
                                } catch (_) {}
                              },
                              child: const Text(
                                'Mark all read',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                              ),
                            ),
                          IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _tabChip('All', NotificationCategory.all, selectedTab, (c) => setSheetState(() => selectedTab = c)),
                        _tabChip('Race', NotificationCategory.race, selectedTab, (c) => setSheetState(() => selectedTab = c)),
                        _tabChip('Payments', NotificationCategory.payments, selectedTab, (c) => setSheetState(() => selectedTab = c)),
                        _tabChip('Chat', NotificationCategory.chat, selectedTab, (c) => setSheetState(() => selectedTab = c)),
                        _tabChip('System', NotificationCategory.system, selectedTab, (c) => setSheetState(() => selectedTab = c)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (visible.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.notifications_none_rounded, size: 42, color: AppTheme.coolGrey),
                            SizedBox(height: 10),
                            Text('You are all caught up', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            SizedBox(height: 4),
                            Text(
                              'Race updates, payment reminders, and chat alerts will appear here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: visible.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final item = visible[idx];
                          final unread = !item.isRead;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(vertical: 4),
                            leading: CircleAvatar(
                              backgroundColor: unread ? AppTheme.crimsonSoft : AppTheme.inputFill,
                              child: Icon(
                                item.category == NotificationCategory.payments
                                    ? Icons.payment_rounded
                                    : item.category == NotificationCategory.chat
                                        ? Icons.chat_bubble_outline_rounded
                                        : item.category == NotificationCategory.system
                                            ? Icons.campaign_outlined
                                            : Icons.flag_outlined,
                                color: unread ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
                                size: 18,
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (unread)
                                  Container(
                                    width: 7,
                                    height: 7,
                                    margin: const EdgeInsets.only(left: 6),
                                    decoration: const BoxDecoration(
                                      color: AppTheme.crimsonPrimary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Text(item.subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                            trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.coolGrey),
                            onTap: () async {
                              if (item.serverId != null && !item.isRead) {
                                ApiClient().markNotificationRead(item.serverId!).catchError((_) {});
                                if (mounted) {
                                  setState(() => _badgeCount = (_badgeCount - 1).clamp(0, 999));
                                }
                              }
                              Navigator.pop(ctx);
                              item.onTap?.call();
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tabChip(
    String label,
    NotificationCategory cat,
    NotificationCategory current,
    ValueChanged<NotificationCategory> onSelect,
  ) {
    final active = cat == current;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        selectedColor: AppTheme.crimsonSoft,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: active ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
        ),
        onSelected: (_) => onSelect(cat),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        IconButton(
          tooltip: 'Notifications',
          icon: const Icon(Icons.notifications_outlined),
          onPressed: _openSheet,
        ),
        if (_badgeCount > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              constraints: const BoxConstraints(minWidth: 16),
              decoration: BoxDecoration(
                color: AppTheme.crimsonPrimary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                _badgeCount > 99 ? '99+' : '$_badgeCount',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }
}
