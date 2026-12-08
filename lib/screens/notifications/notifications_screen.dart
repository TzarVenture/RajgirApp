import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../auth/login_screen.dart';
import '../chat/chat_list_screen.dart';
import '../runner/choose_race_screen.dart';
import '../runner/runner_dashboard_screen.dart';
import '../support/support_tickets_screen.dart';

class NotificationsScreen extends StatefulWidget {
  final ApiUser? currentUser;
  const NotificationsScreen({super.key, this.currentUser});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _loading = true;
  int _unreadChat = 0;
  RunnerPortalState? _runnerState;
  List<dynamic> _tickets = [];

  @override
  void initState() {
    super.initState();
    _loadUpdates();
  }

  Future<void> _loadUpdates() async {
    setState(() => _loading = true);
    final user = widget.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      final futures = <Future<void>>[];

      if (user.role != null) {
        futures.add(
          ApiClient().getChatUnread().then((count) {
            if (mounted) _unreadChat = count;
          }).catchError((_) {}),
        );
      }

      if (user.role == ApiRole.RUNNER) {
        futures.add(
          ApiClient().getRunnerPortalState().then((state) {
            if (mounted) _runnerState = state;
          }).catchError((_) {}),
        );
      }

      futures.add(
        ApiClient().getMySupportTickets().then((list) {
          if (mounted) _tickets = list;
        }).catchError((_) {}),
      );

      await Future.wait(futures);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.currentUser;
    final runnerReg = _runnerState?.registration;
    final runnerDraft = _runnerState?.draft;
    final pendingPayment = runnerReg != null && runnerReg.paymentStatus != 'CONFIRMED';

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Notifications & Updates'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadUpdates,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : RefreshIndicator(
              color: AppTheme.crimsonPrimary,
              onRefresh: _loadUpdates,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: [
                  if (user == null) ...[
                    StatusCard(
                      backgroundColor: AppTheme.crimsonSoft,
                      border: Border.all(color: AppTheme.crimsonBorder),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sign in for Personal Alerts',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Sign in to receive unread chat alerts, bib & payment reminders, and support ticket updates.',
                            style: TextStyle(fontSize: 13, color: AppTheme.charcoalBody, height: 1.4),
                          ),
                          const SizedBox(height: 12),
                          CustomButton(
                            text: 'Sign In',
                            onPressed: () {
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ] else ...[
                    const Text(
                      'Action & Account Alerts',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.slateMuted),
                    ),
                    const SizedBox(height: 10),
                    if (_unreadChat > 0)
                      _notifCard(
                        icon: Icons.chat_bubble_rounded,
                        color: const Color(0xFF0284C7),
                        title: '$_unreadChat Unread Chat ${_unreadChat == 1 ? 'Message' : 'Messages'}',
                        subtitle: 'You have new messages in your channels or direct chats.',
                        badge: 'LIVE CHAT',
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const ChatListScreen()))
                            .then((_) => _loadUpdates()),
                      ),
                    if (runnerDraft != null)
                      _notifCard(
                        icon: Icons.flag_rounded,
                        color: AppTheme.crimsonPrimary,
                        title: 'Choose Your Race Category',
                        subtitle: 'Your runner details are saved. Pick your distance and complete payment to lock your bib.',
                        badge: 'ACTION NEEDED',
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => ChooseRaceScreen(draft: runnerDraft)))
                            .then((_) => _loadUpdates()),
                      ),
                    if (pendingPayment)
                      _notifCard(
                        icon: Icons.payment_rounded,
                        color: AppTheme.stupaGoldDark,
                        title: 'Registration Payment Pending',
                        subtitle: 'Complete Razorpay payment for ${runnerReg.distance} (${runnerReg.registrationNumber}) to unlock your Digital Bib & Expo QR.',
                        badge: 'PENDING',
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()))
                            .then((_) => _loadUpdates()),
                      ),
                    if (_tickets.isNotEmpty)
                      _notifCard(
                        icon: Icons.support_agent_rounded,
                        color: AppTheme.successGreen,
                        title: '${_tickets.length} Support ${_tickets.length == 1 ? 'Ticket' : 'Tickets'}',
                        subtitle: 'Tap to view replies and resolution updates from the race helpdesk.',
                        badge: 'HELPDESK',
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => SupportTicketsScreen(userRole: user.role)))
                            .then((_) => _loadUpdates()),
                      ),
                    if (_unreadChat == 0 && runnerDraft == null && !pendingPayment && _tickets.isEmpty)
                      const StatusCard(
                        child: Row(
                          children: [
                            Icon(Icons.check_circle_outline_rounded, color: AppTheme.successGreen),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'You are all caught up! No pending actions right now.',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.charcoalBody),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 20),
                  ],

                  const Text(
                    'Official Race Announcements',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.slateMuted),
                  ),
                  const SizedBox(height: 10),
                  _notifCard(
                    icon: Icons.event_available_rounded,
                    color: AppTheme.crimsonPrimary,
                    title: 'Race Day: ${AppConstants.raceDate}',
                    subtitle: 'Start & Finish at Vishwa Shanti Stupa, Rajgir. Arrive 45 minutes before your category flag-off.',
                    badge: 'RACE DAY',
                  ),
                  _notifCard(
                    icon: Icons.badge_rounded,
                    color: AppTheme.stupaGoldDark,
                    title: 'Bib & Race Kit Expo',
                    subtitle: 'Bring your Digital Bib QR pass and a valid photo ID to collect your RFID bib and race kit.',
                    badge: 'EXPO',
                  ),
                ],
              ),
            ),
    );
  }

  Widget _notifCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String badge,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                        ),
                      ),
                      MetricBadge(label: badge, variant: BadgeVariant.neutral),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12.5, color: AppTheme.slateMuted, height: 1.4),
                  ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.coolGrey),
            ],
          ],
        ),
      ),
    );
  }
}
