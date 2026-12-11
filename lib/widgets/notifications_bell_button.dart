import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/storage/session_storage.dart';
import '../models/user_model.dart';
import '../screens/runner/runner_dashboard_screen.dart';
import '../screens/runner/runner_medical_screen.dart';
import '../screens/runner/runner_payment_screen.dart';

enum NotificationCategory { all, race, payments, system }

class AppNotificationItem {
  final String id;
  final String title;
  final String subtitle;
  final NotificationCategory category;
  final VoidCallback? onTap;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.onTap,
  });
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
    final items = await _loadNotifications(context, navigate: false);
    if (mounted) setState(() => _badgeCount = items.length);
  }

  Future<List<AppNotificationItem>> _loadNotifications(BuildContext ctx, {bool navigate = true}) async {
    final token = await SessionStorage.getAccessToken();
    final user = await SessionStorage.getCachedUser();
    if (token == null || token.isEmpty || user == null) return const [];

    final items = <AppNotificationItem>[];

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
          if (reg.bibNumber != null) {
            items.add(
              AppNotificationItem(
                id: 'bib-allotted',
                title: 'Bib #${reg.bibNumber} allotted',
                subtitle: 'Your official bib is assigned. View your Digital Bib Pass.',
                category: NotificationCategory.race,
                onTap: navigate
                    ? () {
                        Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()));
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
            category: NotificationCategory.system,
            onTap: navigate
                ? () {
                    widget.onOpenChatTab?.call();
                  }
                : null,
          ),
        );
      }
    } catch (_) {}

    return items;
  }

  Future<void> _openSheet() async {
    NotificationCategory selectedTab = NotificationCategory.all;
    final items = await _loadNotifications(context, navigate: true);
    if (mounted) setState(() => _badgeCount = items.length);
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final visible = items.where((i) => selectedTab == NotificationCategory.all || i.category == selectedTab).toList();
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
                      IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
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
                      constraints: const BoxConstraints(maxHeight: 340),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: visible.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final item = visible[idx];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(vertical: 4),
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.crimsonSoft,
                              child: Icon(
                                item.category == NotificationCategory.payments
                                    ? Icons.payment_rounded
                                    : item.category == NotificationCategory.system
                                        ? Icons.chat_bubble_outline_rounded
                                        : Icons.flag_outlined,
                                color: AppTheme.crimsonPrimary,
                                size: 18,
                              ),
                            ),
                            title: Text(item.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            subtitle: Text(item.subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                            trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.coolGrey),
                            onTap: () {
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
            right: 10,
            top: 10,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: AppTheme.crimsonPrimary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}
