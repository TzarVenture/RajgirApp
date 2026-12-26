import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/notification_link.dart';
import '../../models/user_model.dart';
import '../../providers/unread_provider.dart';
import '../../widgets/ui.dart';
import '../main_shell.dart';
import '../runner/runner_dashboard_screen.dart';
import '../runner/runner_medical_screen.dart';
import '../runner/runner_payment_screen.dart';

/// "Just now", "5m ago", "2h ago", "3d ago".
String timeAgo(String? iso, [DateTime? now]) {
  final then = DateTime.tryParse(iso ?? '');
  if (then == null) return '';
  final d = (now ?? DateTime.now()).difference(then);
  if (d.inMinutes < 1) return 'Just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

/// Every notification of the signed-in person, with what a runner still has to do on top.
class NotificationsScreen extends StatefulWidget {
  /// Shows the Chat tab when this page was opened from the main tabs.
  final VoidCallback? onOpenChatTab;
  const NotificationsScreen({super.key, this.onOpenChatTab});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

typedef _Todo = ({String title, String message, Widget page});

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _filters = {
    '': 'All',
    'RACE': 'Race',
    'PAYMENT': 'Payments',
    'CHAT': 'Chat',
    'APPROVAL': 'Approvals',
    'SYSTEM': 'System',
  };
  static const _icons = {
    'RACE': Icons.flag_outlined,
    'PAYMENT': Icons.payments_outlined,
    'CHAT': Icons.chat_bubble_outline_rounded,
    'APPROVAL': Icons.verified_outlined,
  };

  final _api = ApiClient();
  List<Map<String, dynamic>>? _items;
  List<_Todo> _todos = [];
  Object? _error;
  String _filter = '';
  ApiRole? _role;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _role = (await SessionStorage.getCachedUser())?.role;
    if (_role == ApiRole.RUNNER) _loadTodos();
    try {
      final feed = await _api.getMyNotifications(limit: 100);
      UnreadCounts().setNotifications(feed.unreadCount);
      if (!mounted) return;
      setState(() {
        _items = feed.items;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_items == null) {
        setState(() => _error = e);
      } else {
        showSnack(context, errorText(e), error: true);
      }
    }
  }

  Future<void> _loadTodos() async {
    try {
      final status = await _api.getRunnerMeStatus();
      final reg = status.registration;
      if (!mounted) return;
      setState(
        () => _todos = [
          if (status.raceNotChosen)
            (
              title: 'Pick your race category',
              message: 'Your athlete profile is saved. Choose a race to confirm entry.',
              page: const RunnerDashboardScreen(),
            )
          else if (reg != null) ...[
            if (reg.paymentStatus != 'CONFIRMED')
              (
                title: 'Payment pending (₹${reg.netAmount})',
                message: 'Complete payment to confirm entry and unlock your expo QR pass.',
                page: RunnerPaymentScreen(registration: reg),
              ),
            if (reg.medicalUpdatedAt == null)
              (
                title: 'Review medical and emergency details',
                message: 'Confirm your blood group and emergency contact before race day.',
                page: RunnerMedicalScreen(registration: reg),
              ),
          ],
        ],
      );
    } catch (_) {
      // The list below still works without these reminders.
    }
  }

  String _category(Map<String, dynamic> n) {
    final c = '${n['category'] ?? ''}'.toUpperCase();
    return _filters.containsKey(c) ? c : 'SYSTEM';
  }

  int get _unread => _items?.where((n) => n['isRead'] != true).length ?? 0;

  void _open(Map<String, dynamic> n) {
    if (n['isRead'] != true) {
      setState(() => n['isRead'] = true);
      final unread = UnreadCounts();
      unread.setNotifications(
        (unread.notifications - 1).clamp(0, 1 << 30).toInt(),
      );
      _api.markNotificationRead('${n['id']}').catchError((_) {});
    }
    final page = notificationTarget(
      n['href'] as String?,
      n['category'] as String?,
      _role,
    );
    if (page == null) return;
    final nav = Navigator.of(context);
    if (page is! MainShellScreen) {
      nav.push(MaterialPageRoute(builder: (_) => page));
    } else if (page.initialIndex == 2 && widget.onOpenChatTab != null) {
      nav.pop();
      widget.onOpenChatTab!();
    } else {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => page),
        (_) => false,
      );
    }
  }

  Future<void> _readAll() async {
    final ok = await runWithSnack(context, _api.markAllNotificationsRead);
    if (!ok || !mounted) return;
    UnreadCounts().setNotifications(0);
    setState(() {
      for (final n in _items!) {
        n['isRead'] = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        if (_unread > 0)
          TextButton(onPressed: _readAll, child: const Text('Read all')),
      ],
    ),
    body: _error != null
        ? ErrorState(
            message: errorText(_error!),
            onRetry: () {
              setState(() => _error = null);
              _load();
            },
          )
        : _items == null
        ? const SkeletonList()
        : RefreshIndicator(onRefresh: _load, child: _list()),
  );

  Widget _list() {
    final shown = [
      for (final n in _items!)
        if (_filter.isEmpty || _category(n) == _filter) n,
    ];
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 12),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              for (final f in _filters.entries)
                ChoiceChip(
                  label: Text(f.value),
                  selected: _filter == f.key,
                  onSelected: (_) => setState(() => _filter = f.key),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_filter.isEmpty)
          for (final t in _todos)
            _tile(
              icon: Icons.task_alt_rounded,
              title: t.title,
              message: t.message,
              time: 'To do',
              unread: true,
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => t.page))
                      .then((_) => _load()),
            ),
        if (shown.isEmpty && (_filter.isNotEmpty || _todos.isEmpty))
          EmptyState(
            icon: Icons.notifications_none_rounded,
            title: _filter.isEmpty
                ? 'You are all caught up'
                : 'Nothing under ${_filters[_filter]}',
            message:
                'Race updates, payments, approvals and messages appear here.',
          ),
        for (final n in shown)
          _tile(
            icon: _icons[_category(n)] ?? Icons.campaign_outlined,
            title: '${n['title'] ?? 'Notification'}',
            message: '${n['message'] ?? ''}',
            time: timeAgo(n['createdAt'] as String?),
            unread: n['isRead'] != true,
            onTap: () => _open(n),
          ),
      ],
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    required String message,
    required String time,
    required bool unread,
    required VoidCallback onTap,
  }) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTheme.rLg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.rLg),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.rLg),
              border: Border.all(
                color: unread ? AppTheme.crimsonBorder : AppTheme.borderLight,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: unread ? 'Unread' : null,
                  child: IconTile(
                    icon,
                    color: unread
                        ? AppTheme.crimsonPrimary
                        : AppTheme.slateMuted,
                    size: 38,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      if (message.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(message, style: text.bodyMedium),
                      ],
                      if (time.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(time, style: text.bodySmall),
                      ],
                    ],
                  ),
                ),
                if (unread)
                  Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(top: 4, left: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonPrimary,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
