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
  State<NotificationsBellButton> createState() =>
      _NotificationsBellButtonState();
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

  VoidCallback? _resolveAction(
    BuildContext ctx,
    String? category,
    String? href,
    ApiUser user,
  ) {
    final cat = (category ?? '').toUpperCase();
    final path = (href ?? '').toLowerCase();
    if (cat == 'CHAT' || path.contains('chat')) {
      return () => widget.onOpenChatTab?.call();
    }
    if (user.role == ApiRole.RUNNER &&
        (cat == 'RACE' || cat == 'PAYMENT' || path.contains('runner'))) {
      return () {
        Navigator.of(ctx).push(
          MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()),
        );
      };
    }
    return null;
  }

  Future<({List<AppNotificationItem> items, int unreadCount})>
  _loadNotifications(BuildContext ctx, {bool navigate = true}) async {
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
                      Navigator.of(ctx).push(
                        MaterialPageRoute(
                          builder: (_) => const RunnerDashboardScreen(),
                        ),
                      );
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
                        Navigator.of(ctx).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                RunnerPaymentScreen(registration: reg),
                          ),
                        );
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
                        Navigator.of(ctx).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                RunnerMedicalScreen(registration: reg),
                          ),
                        );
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

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Notifications',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
            alignment: Alignment.topRight,
            child: child,
          ),
        );
      },
      pageBuilder: (ctx, _, __) {
        bool refreshing = false;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final visible = items
                .where(
                  (i) =>
                      selectedTab == NotificationCategory.all ||
                      i.category == selectedTab,
                )
                .toList();
            final unreadTotal = items.where((i) => !i.isRead).length;
            final hasUnreadServer = items.any(
              (i) => i.serverId != null && !i.isRead,
            );
            final topPad = MediaQuery.of(context).padding.top + 60;

            int countFor(NotificationCategory cat) =>
                cat == NotificationCategory.all
                ? items.length
                : items.where((i) => i.category == cat).length;

            return SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(12, topPad, 12, 24),
                  child: Material(
                    color: Colors.white,
                    elevation: 16,
                    shadowColor: Colors.black26,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 440,
                        maxHeight: MediaQuery.of(context).size.height * 0.72,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Dark Heritage Header
                          Container(
                            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF1A1216), Color(0xFF31141B)],
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.notifications_active_rounded,
                                    color: Color(0xFFFDE68A),
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Notifications',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        unreadTotal > 0
                                            ? '$unreadTotal unread'
                                            : 'All caught up',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFFFDE68A),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (hasUnreadServer)
                                  TextButton.icon(
                                    onPressed: () async {
                                      try {
                                        await ApiClient()
                                            .markAllNotificationsRead();
                                        setSheetState(() {
                                          items = items
                                              .map(
                                                (e) => e.serverId != null
                                                    ? e.copyWith(isRead: true)
                                                    : e,
                                              )
                                              .toList();
                                        });
                                        if (mounted) {
                                          setState(() {
                                            _badgeCount = items
                                                .where(
                                                  (i) => i.serverId == null,
                                                )
                                                .length;
                                          });
                                        }
                                      } catch (_) {}
                                    },
                                    icon: const Icon(
                                      Icons.done_all_rounded,
                                      size: 15,
                                      color: Color(0xFFFDE68A),
                                    ),
                                    label: const Text(
                                      'Read all',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  tooltip: 'Refresh',
                                  onPressed: refreshing
                                      ? null
                                      : () async {
                                          setSheetState(
                                            () => refreshing = true,
                                          );
                                          final fresh =
                                              await _loadNotifications(
                                                ctx,
                                                navigate: true,
                                              );
                                          setSheetState(() {
                                            items =
                                                List<AppNotificationItem>.from(
                                                  fresh.items,
                                                );
                                            refreshing = false;
                                          });
                                          if (mounted) {
                                            setState(
                                              () => _badgeCount =
                                                  fresh.unreadCount,
                                            );
                                          }
                                        },
                                  icon: refreshing
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.refresh_rounded,
                                          color: Colors.white70,
                                          size: 20,
                                        ),
                                ),
                                IconButton(
                                  tooltip: 'Close',
                                  onPressed: () => Navigator.pop(ctx),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white70,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Interactive Category Filter Strip
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            color: AppTheme.baseCanvas,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _tabChip(
                                    'All',
                                    countFor(NotificationCategory.all),
                                    NotificationCategory.all,
                                    selectedTab,
                                    (c) => setSheetState(() => selectedTab = c),
                                  ),
                                  _tabChip(
                                    'Race',
                                    countFor(NotificationCategory.race),
                                    NotificationCategory.race,
                                    selectedTab,
                                    (c) => setSheetState(() => selectedTab = c),
                                  ),
                                  _tabChip(
                                    'Pay',
                                    countFor(NotificationCategory.payments),
                                    NotificationCategory.payments,
                                    selectedTab,
                                    (c) => setSheetState(() => selectedTab = c),
                                  ),
                                  _tabChip(
                                    'Chat',
                                    countFor(NotificationCategory.chat),
                                    NotificationCategory.chat,
                                    selectedTab,
                                    (c) => setSheetState(() => selectedTab = c),
                                  ),
                                  _tabChip(
                                    'System',
                                    countFor(NotificationCategory.system),
                                    NotificationCategory.system,
                                    selectedTab,
                                    (c) => setSheetState(() => selectedTab = c),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 1),

                          // Notifications List or Empty State
                          if (visible.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: 34,
                                horizontal: 20,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 26,
                                    backgroundColor: AppTheme.crimsonSoft,
                                    child: Icon(
                                      Icons.notifications_none_rounded,
                                      size: 28,
                                      color: AppTheme.crimsonPrimary,
                                    ),
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'You are all caught up',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.obsidianHeadings,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Race updates, payment alerts & messages appear here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.slateMuted,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Flexible(
                              child: ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(12),
                                itemCount: visible.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, idx) {
                                  final item = visible[idx];
                                  final unread = !item.isRead;
                                  final catColor =
                                      item.category ==
                                          NotificationCategory.payments
                                      ? AppTheme.stupaGoldDark
                                      : item.category ==
                                            NotificationCategory.chat
                                      ? const Color(0xFF1D4ED8)
                                      : item.category ==
                                            NotificationCategory.system
                                      ? const Color(0xFF0F766E)
                                      : AppTheme.crimsonPrimary;
                                  final catIcon =
                                      item.category ==
                                          NotificationCategory.payments
                                      ? Icons.payment_rounded
                                      : item.category ==
                                            NotificationCategory.chat
                                      ? Icons.chat_bubble_rounded
                                      : item.category ==
                                            NotificationCategory.system
                                      ? Icons.campaign_rounded
                                      : Icons.flag_rounded;

                                  return Material(
                                    color: unread
                                        ? AppTheme.warmHeritage
                                        : AppTheme.baseCanvas,
                                    borderRadius: BorderRadius.circular(14),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () async {
                                        if (item.serverId != null &&
                                            !item.isRead) {
                                          ApiClient()
                                              .markNotificationRead(
                                                item.serverId!,
                                              )
                                              .catchError((_) {});
                                          if (mounted) {
                                            setState(
                                              () => _badgeCount =
                                                  (_badgeCount - 1).clamp(
                                                    0,
                                                    999,
                                                  ),
                                            );
                                          }
                                        }
                                        Navigator.pop(ctx);
                                        item.onTap?.call();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: unread
                                                ? AppTheme.stupaGoldBorder
                                                : AppTheme.borderLight,
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                color: catColor.withValues(
                                                  alpha: 0.12,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Icon(
                                                catIcon,
                                                color: catColor,
                                                size: 18,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          item.title,
                                                          style: TextStyle(
                                                            fontSize: 13.5,
                                                            fontWeight: unread
                                                                ? FontWeight
                                                                      .w800
                                                                : FontWeight
                                                                      .w700,
                                                            color: AppTheme
                                                                .obsidianHeadings,
                                                          ),
                                                        ),
                                                      ),
                                                      if (unread)
                                                        Container(
                                                          width: 8,
                                                          height: 8,
                                                          margin:
                                                              const EdgeInsets.only(
                                                                left: 6,
                                                              ),
                                                          decoration:
                                                              const BoxDecoration(
                                                                color: AppTheme
                                                                    .crimsonPrimary,
                                                                shape: BoxShape
                                                                    .circle,
                                                              ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    item.subtitle,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          AppTheme.slateMuted,
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.chevron_right_rounded,
                                              size: 18,
                                              color: AppTheme.coolGrey,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _tabChip(
    String label,
    int count,
    NotificationCategory cat,
    NotificationCategory current,
    ValueChanged<NotificationCategory> onSelect,
  ) {
    final active = cat == current;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () => onSelect(cat),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: active ? AppTheme.crimsonPrimary : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: active ? AppTheme.crimsonPrimary : AppTheme.borderLight,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : AppTheme.obsidianHeadings,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? Colors.white.withValues(alpha: 0.24)
                        : AppTheme.crimsonSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: active ? Colors.white : AppTheme.crimsonPrimary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.borderLight),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _openSheet,
                  child: const Tooltip(
                    message: 'Notifications',
                    child: Icon(
                      Icons.notifications_outlined,
                      size: 20,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                ),
              ),
            ),
            if (_badgeCount > 0)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  constraints: const BoxConstraints(minWidth: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.crimsonPrimary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    _badgeCount > 99 ? '99+' : '$_badgeCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
