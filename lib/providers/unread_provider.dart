import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/api/api_client.dart';
import '../core/storage/session_storage.dart';

/// Unread notifications and chat messages for the bell and the Chat tab. Checked every minute and
/// when the app comes back to the front, but only while something on screen shows them.
class UnreadCounts extends ChangeNotifier with WidgetsBindingObserver {
  static final UnreadCounts _instance = UnreadCounts._();
  factory UnreadCounts() => _instance;
  UnreadCounts._();

  int notifications = 0;
  int chat = 0;
  Timer? _timer;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (hasListeners || _timer == null) return;
    _timer!.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) {
      return;
    }
    final token = await SessionStorage.getAccessToken();
    if (token == null || token.isEmpty) return _set(0, 0);
    final api = ApiClient();
    // A failed check keeps the last known number.
    Future<int> count(Future<int> call, int last) =>
        call.catchError((_) => last);
    final counts = await Future.wait([
      count(
        api.getMyNotifications(limit: 1).then((r) => r.unreadCount),
        notifications,
      ),
      count(api.getChatUnreadCount(), chat),
    ]);
    _set(counts[0], counts[1]);
  }

  void setNotifications(int count) => _set(count, chat);

  void _set(int newNotifications, int newChat) {
    if (newNotifications == notifications && newChat == chat) return;
    notifications = newNotifications;
    chat = newChat;
    notifyListeners();
  }
}

/// A small red number on the corner of [child]; nothing when [count] is 0.
class CountBadge extends StatelessWidget {
  final int count;
  final Widget child;
  const CountBadge({super.key, required this.count, required this.child});

  @override
  Widget build(BuildContext context) => count <= 0
      ? child
      : Semantics(label: '$count unread', child: _badge(context));

  Widget _badge(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      child,
      Positioned(
        right: -8,
        top: -5,
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            constraints: const BoxConstraints(minWidth: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFE31B23),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Color(0xFFFFFFFF), width: 1.5),
            ),
            child: Text(
              count > 99 ? '99+' : '$count',
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: Color(0xFFFFFFFF),
                fontSize: 10,
                height: 1.2,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
