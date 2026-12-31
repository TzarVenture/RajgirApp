import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/modern_kit.dart';

import 'package:qr_flutter/qr_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/credential_pdf.dart';
import '../../core/utils/device_location.dart';
import '../../models/user_model.dart';
import '../../models/volunteer_duty.dart';
import '../../models/volunteer_model.dart';
import '../../widgets/contact.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/role_end_drawer.dart';
import '../../widgets/ui.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../support/support_tickets_screen.dart';
import 'report_incident_screen.dart';
import 'volunteer_desk_screen.dart';
import 'volunteer_attendance_screen.dart';
import 'volunteer_tasks_card.dart';

import 'package:intl/intl.dart';

import 'sos_sheet.dart';
import 'volunteer_registration_screen.dart';
import '../../models/volunteer_ops_content.dart';
import '../../widgets/profile_photo_card.dart';
import '../../core/storage/session_storage.dart';
import '../profile/profile_hub_screen.dart';

class VolunteerDashboardScreen extends StatefulWidget {
  final String? initialSection;
  const VolunteerDashboardScreen({super.key, this.initialSection});

  @override
  State<VolunteerDashboardScreen> createState() =>
      _VolunteerDashboardScreenState();
}

class _VolunteerDashboardScreenState extends State<VolunteerDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  ApiVolunteerDashboard? _dashboard;
  bool _isLoading = true;
  String? _errorMessage;

  /// Something is being saved: buttons wait for it.
  bool _busy = false;

  /// Checklist items ticked here, shown at once and checked against the server's answer.
  final Map<String, bool> _ticks = {};

  /// Keeps the incident desk up to date while it is open.
  Timer? _incidentTimer;

  ApiUser? _me;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 8,
      vsync: this,
      initialIndex: _tabIndexFor(widget.initialSection),
    );
    _fetchDashboard();
    _incidentTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _refreshIncidents(),
    );
    SessionStorage.getCachedUser().then((u) {
      if (mounted) setState(() => _me = u);
    });
  }

  @override
  void dispose() {
    _incidentTimer?.cancel();
    _tabCtrl.dispose();
    super.dispose();
  }

  int _tabIndexFor(String? section) {
    switch (section) {
      case 'duty':
        return 1;
      case 'badge':
        return 2;
      case 'checklist':
        return 3;
      case 'incidents':
        return 4;
      case 'sops':
        return 5;
      case 'application':
        return 6;
      case 'profile':
        return 7;
      default:
        return 0;
    }
  }

  Future<void> _fetchDashboard() async {
    // Once there is something to show it stays on screen while it is refreshed.
    setState(() {
      _isLoading = _dashboard == null;
      _errorMessage = null;
    });
    try {
      final data = await ApiClient().getVolunteerMe();
      if (mounted) {
        setState(() {
          _dashboard = data;
          _ticks.clear();
        });
      }
    } catch (e) {
      if (!mounted) return;
      final message = errorText(e, 'Could not load your volunteer dashboard.');
      if (_dashboard == null) {
        setState(() => _errorMessage = message);
      } else {
        showSnack(context, message, error: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshIncidents() async {
    final d = _dashboard;
    if (d == null ||
        _tabCtrl.index != 4 ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) {
      return;
    }
    try {
      final incidents = await ApiClient().getVolunteerIncidents();
      if (!mounted || _dashboard != d) return;
      setState(
        () => _dashboard = ApiVolunteerDashboard(
          volunteer: d.volunteer,
          attendance: d.attendance,
          incidents: incidents,
          checkInOpen: d.checkInOpen,
          shifts: d.shifts,
          unreadMessages: d.unreadMessages,
          badgeCode: d.badgeCode,
        ),
      );
    } catch (_) {
      // Tried again in 20 seconds.
    }
  }

  /// Runs one action at a time, says how it went and loads the new state.
  Future<void> _act(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await runWithSnack(context, action, success: success);
    if (ok && mounted) await _fetchDashboard();
    if (mounted) setState(() => _busy = false);
  }

  /// Check-in is checked against the station's location (geofence), so wait for a proper fix
  /// and send its accuracy. The server explains when the phone is too far away.
  Future<void> _handleCheckIn() async {
    if (_busy) return;
    showSnack(context, 'Finding your location…');
    final fix = await currentFix(const Duration(seconds: 15));
    if (!mounted) return;
    if (fix == null) {
      final go = await confirmDialog(
        context,
        title: 'Location is off',
        message: 'Your station checks where you are. Turn on location and allow it for this app, then try again. Check in without location anyway?',
        confirm: 'Try without',
      );
      if (!go) return;
    }
    await _act(
      () => ApiClient().volunteerCheckIn(
        latitude: fix?.latitude,
        longitude: fix?.longitude,
        accuracyM: fix?.accuracy,
      ),
      'You are checked in.',
    );
  }

  Future<void> _handleCheckOut() async {
    final sure = await confirmDialog(
      context,
      title: 'Check out and end this shift?',
      message: 'Your hours are recorded up to now.',
      confirm: 'Check out',
    );
    if (sure) await _act(ApiClient().volunteerCheckOut, 'You are checked out.');
  }

  Future<void> _changeDutyStatus(String status) => _act(
    () => ApiClient().setVolunteerDutyStatus(status),
    status == 'ON_DUTY' ? 'You are on duty.' : 'You are on a break.',
  );

  Future<void> _toggleChecklist(String itemId, bool done) async {
    setState(() => _ticks[itemId] = done);
    final ok = await runWithSnack(
      context,
      () => ApiClient().updateVolunteerChecklist(itemId, done),
    );
    if (!ok && mounted) setState(() => _ticks[itemId] = !done);
  }

  Future<void> _handleReappeal() async {
    final reason = await askText(
      context,
      title: 'Ask for a new review',
      message: 'Tell the volunteer team what has changed or what they missed.',
      label: 'Your reason',
      hint: 'For example: I can now attend both race days, or I have first-aid training.',
      submit: 'Send',
      min: 10,
    );
    if (reason == null || !mounted) return;
    await _act(
      () => ApiClient().reappealVolunteer(reason),
      'Your application was sent for a new review.',
    );
  }

  Future<void> _reportIncident() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReportIncidentScreen(
          station: _dashboard!.volunteer.assignedStation,
        ),
      ),
    );
    if (mounted) _fetchDashboard();
  }

  String _volId(ApiVolunteer v) {
    final len = v.id.length >= 8 ? 8 : v.id.length;
    return 'VOL-${v.id.substring(0, len).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final activeVolSection = switch (_tabCtrl.index) {
      1 => 'duty',
      2 => 'badge',
      3 => 'checklist',
      4 => 'incidents',
      5 => 'sops',
      6 => 'application',
      7 => 'profile',
      _ => 'overview',
    };
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      endDrawer: RoleEndDrawer(
        role: ApiRole.VOLUNTEER,
        activeSection: activeVolSection,
        unreadMessages: _dashboard?.unreadMessages ?? 0,
        onSelectSection: (s) => _tabCtrl.animateTo(_tabIndexFor(s)),
      ),
      appBar: AppBar(
        title: const Text('My Shift'),
        actions: [
          IconButton(
            tooltip: 'Volunteer desk',
            onPressed: () => Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (_) => const VolunteerDeskScreen(),
                  ),
                )
                .then((_) => mounted ? _fetchDashboard() : null),
            icon: Badge(
              isLabelVisible: (_dashboard?.unreadMessages ?? 0) > 0,
              label: Text('${_dashboard?.unreadMessages ?? 0}'),
              child: const Icon(Icons.forum_outlined),
            ),
          ),
          const NotificationsBellButton(),
          IconButton(
            tooltip: 'Support',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SupportTicketsScreen(
                    userRole: ApiRole.VOLUNTEER,
                    customTitle: 'Volunteer Support Desk',
                  ),
                ),
              );
            },
          ),
          const RoleDrawerButton(),
          const SizedBox(width: 4),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Today'),
            Tab(text: 'Shift'),
            Tab(text: 'Badge'),
            Tab(text: 'Checklist'),
            Tab(text: 'Incidents'),
            Tab(text: 'Manual'),
            Tab(text: 'Application'),
            Tab(text: 'Profile'),
          ],
        ),
      ),
      body: _isLoading
          ? const SkeletonList(count: 4, height: 120)
          : _dashboard == null
          ? SingleChildScrollView(
              child: _errorMessage != null
                  ? ErrorState(
                      message: _errorMessage!,
                      onRetry: _fetchDashboard,
                    )
                  : EmptyState(
                      icon: Icons.assignment_outlined,
                      title: 'Finish your volunteer registration',
                      message: 'Your account is set up as a volunteer, but we have not received your registration form yet. Complete it to unlock your dashboard.',
                      actionLabel: 'Complete registration',
                      onAction: () => Navigator.of(context)
                          .push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const VolunteerRegistrationScreen(),
                            ),
                          )
                          .then((_) => mounted ? _fetchDashboard() : null),
                    ),
            )
          : TabBarView(
              controller: _tabCtrl,
              children: [
                _buildOverviewTab(),
                _buildShiftTab(),
                _buildBadgeTab(),
                _buildChecklistTab(),
                _buildIncidentsTab(),
                _buildManualTab(),
                _buildApplicationTab(),
                _buildProfileTab(),
              ],
            ),
    );
  }

  String get _rejectionReason {
    final note = (_dashboard!.volunteer.rejectionNote ?? '').trim();
    return note.isEmpty ? '' : 'Reason: $note\n';
  }

  Widget _pendingBanner(bool isApproved, bool isRejected) {
    if (isApproved) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isRejected ? AppTheme.crimsonSoft : AppTheme.warningSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRejected ? AppTheme.crimsonBorder : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isRejected ? Icons.cancel_outlined : Icons.warning_amber_rounded,
            size: 19,
            color: isRejected
                ? AppTheme.crimsonPrimary
                : const Color(0xFFB45309),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRejected
                      ? 'Application Not Approved'
                      : 'Your application is under review',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isRejected
                        ? AppTheme.crimsonPrimary
                        : const Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isRejected
                      ? '${_rejectionReason}You can ask the organisers for a new review.'
                      : 'The organizing committee is reviewing your registration. We will notify you once approved.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isRejected
                        ? AppTheme.charcoalBody
                        : const Color(0xFF78350F),
                  ),
                ),
                if (isRejected) ...[
                  const SizedBox(height: 10),
                  CustomButton(
                    text: 'Re-Appeal Application',
                    height: 40,
                    onPressed: _handleReappeal,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 1. OVERVIEW TAB ────────────────────────────────────────────────────────
  Widget _buildOverviewTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    final doneCount = _allItems.where((i) => _isDone(i.$1)).length;
    final totalTasks = _allItems.length;
    final pct = totalTasks == 0 ? 0 : ((doneCount / totalTasks) * 100).round();
    final onDuty = v.dutyStatus == 'ON_DUTY';
    final dutyText = onDuty
        ? 'On duty'
        : v.dutyStatus == 'ON_BREAK'
        ? 'On break'
        : 'Off duty';
    final hours = hoursServed(_dashboard!.attendance);
    final shifts = completedShifts(_dashboard!.attendance).length;

    final (String nTitle, String nText, String nAction, int nTab) = !isApproved
        ? (
            isRejected
                ? 'Application not approved'
                : 'Application under review',
            isRejected
                ? 'Ask the organisers for a new review from the Application tab.'
                : 'We will notify you as soon as the committee approves you.',
            'View application',
            6,
          )
        : doneCount < totalTasks
        ? (
            'Finish your station checklist',
            '${totalTasks - doneCount} of $totalTasks pre-race checks are still open.',
            'Open checklist',
            3,
          )
        : !onDuty
        ? (
            'Check in for your shift',
            'Start your shift when you reach your station.',
            'Go to shift',
            1,
          )
        : (
            'You are on duty',
            'Report anything unusual right away from the incident desk.',
            'Incident desk',
            4,
          );

    Widget stat(String value, String label, IconData icon, Color c) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: AppTheme.cardDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: c),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
            ),
          ],
        ),
      ),
    );

    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _pendingBanner(isApproved, isRejected),
          ),
          // Crew hero.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: HeroCard(
              gradient: AppTheme.nightGradient,
              onTap: () => _tabCtrl.animateTo(2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: StatusPill(
                            isApproved
                                ? dutyText
                                : (isRejected
                                      ? 'Not approved'
                                      : 'Under review'),
                            color: onDuty
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFFFBBF24),
                            icon: onDuty
                                ? Icons.radio_button_checked_rounded
                                : Icons.schedule_rounded,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.qr_code_2_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    (v.assignedRole ?? v.rolePreference).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.3,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFF2C46A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    v.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 26,
                      height: 1.15,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Crew ID ${_volId(v)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xB3FFFFFF),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _heroFact(
                          v.assignedStation ?? 'Unassigned',
                          'Station',
                        ),
                      ),
                      Expanded(
                        child: _heroFact(v.assignedSector ?? 'TBA', 'Sector'),
                      ),
                      Expanded(
                        child: _heroFact(shiftLabel(v) ?? 'TBC', 'Shift'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Next step.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: AppTheme.cardDecoration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconTile(
                        Icons.bolt_rounded,
                        color: AppTheme.crimsonPrimary,
                        size: 34,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'NEXT STEP',
                        style: TextStyle(
                          fontSize: 11.5,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.crimsonPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    nTitle,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    nText,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: AppTheme.charcoalBody,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => _tabCtrl.animateTo(nTab),
                      child: Text(nAction),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                stat(
                  hours.toStringAsFixed(1),
                  'Hours',
                  Icons.timer_outlined,
                  AppTheme.crimsonPrimary,
                ),
                const SizedBox(width: 8),
                stat(
                  '$shifts',
                  'Shifts',
                  Icons.event_available_outlined,
                  AppTheme.successGreen,
                ),
                const SizedBox(width: 8),
                stat(
                  '$pct%',
                  'Checklist',
                  Icons.checklist_rounded,
                  AppTheme.stupaGold,
                ),
                const SizedBox(width: 8),
                stat(
                  '${_dashboard!.incidents.length}',
                  'Incidents',
                  Icons.report_gmailerrorred_rounded,
                  const Color(0xFF1D4ED8),
                ),
              ],
            ),
          ),
          const GroupLabel('Crew tools'),
          ShortcutGrid(
            tiles: [
              ShortcutTile(
                icon: Icons.schedule_rounded,
                label: 'Shift control',
                color: AppTheme.crimsonPrimary,
                onTap: () => _tabCtrl.animateTo(1),
              ),
              ShortcutTile(
                icon: Icons.qr_code_2_rounded,
                label: 'Crew badge',
                color: AppTheme.stupaGold,
                onTap: () => _tabCtrl.animateTo(2),
              ),
              ShortcutTile(
                icon: Icons.checklist_rounded,
                label: 'Checklist',
                color: AppTheme.successGreen,
                onTap: () => _tabCtrl.animateTo(3),
              ),
              ShortcutTile(
                icon: Icons.report_gmailerrorred_rounded,
                label: 'Incidents',
                color: AppTheme.errorRed,
                onTap: () => _tabCtrl.animateTo(4),
              ),
              ShortcutTile(
                icon: Icons.menu_book_outlined,
                label: 'Field manual',
                color: const Color(0xFF1D4ED8),
                onTap: () => _tabCtrl.animateTo(5),
              ),
              ShortcutTile(
                icon: Icons.assignment_ind_outlined,
                label: 'Application',
                color: const Color(0xFF7C3AED),
                onTap: () => _tabCtrl.animateTo(6),
              ),
            ],
          ),
          const GroupLabel('Your assignment'),
          GroupCard(
            children: [
              NavRow(
                icon: Icons.person_outline_rounded,
                color: const Color(0xFF1D4ED8),
                title: v.supervisorName ?? 'Volunteer desk',
                subtitle:
                    'Supervisor${v.supervisorPhone != null ? ' · ${v.supervisorPhone}' : ''}',
              ),
              NavRow(
                icon: Icons.location_on_outlined,
                color: AppTheme.crimsonPrimary,
                title: v.assignedStation ?? 'Awaiting deployment',
                subtitle: 'Sector ${v.assignedSector ?? 'to be assigned'}',
              ),
              NavRow(
                icon: Icons.campaign_outlined,
                color: AppTheme.stupaGold,
                title: 'Briefing',
                subtitle: briefingLine,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _milestonesCard(isApproved, isRejected),
          ),
        ],
      ),
    );
  }

  Widget _heroFact(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: Color(0xB3FFFFFF)),
      ),
    ],
  );

  // ── 2. SHIFT CONTROL TAB ───────────────────────────────────────────────────
  Widget _buildShiftTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';

    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(isApproved, isRejected),
          const TabIntro(
            'Your shift',
            subtitle:
                'Check in and out at your station and set your duty status.',
          ),
          if (_dashboard!.shifts.isNotEmpty) ...[
            _shiftsCard(),
            const SizedBox(height: 14),
          ],
          if (isApproved) ...[
            GroupCard(
              margin: EdgeInsets.zero,
              children: [
                NavRow(
                  icon: Icons.calendar_month_rounded,
                  title: 'My attendance',
                  subtitle: 'Hours, late or missed shifts, and corrections',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const VolunteerAttendanceScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          if (!isApproved)
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Shift Tools Locked',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      MetricBadge(
                        label: 'LOCKED',
                        variant: BadgeVariant.neutral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Shift check-in and live duty status unlock once your application is approved and the volunteer desk assigns you a shift.',
                    style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
                  ),
                  const SizedBox(height: 12),
                  CustomButton(
                    text: 'Review Field SOP Manual',
                    onPressed: () => _tabCtrl.animateTo(5),
                  ),
                ],
              ),
            )
          else ...[
            _shiftCard(),
            const SizedBox(height: 12),
            SosCard(station: v.assignedStation, onSent: _fetchDashboard),
            const SizedBox(height: 12),
            _attendanceCard(),
          ],
          const SizedBox(height: 12),
          StatusCard(
            backgroundColor: AppTheme.inputFill,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 18,
                  color: AppTheme.slateMuted,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Field Attendance Policy: please check out at the end of each shift to record your hours towards your official Certificate of Appreciation. Take regular breaks as coordinated with your station supervisor.',
                    style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _shiftCard() {
    final v = _dashboard!.volunteer;
    final text = Theme.of(context).textTheme;
    final open = _dashboard!.attendance
        .where((a) => a.checkOutAt == null)
        .firstOrNull;
    final checkInOpen = _dashboard!.checkInOpen;
    final phone = v.supervisorPhone ?? '';
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            v.assignedStation ?? 'Station not assigned yet',
            style: text.titleLarge,
          ),
          Text(
            'Role: ${v.assignedRole ?? v.rolePreference}',
            style: text.bodyMedium,
          ),
          Text(
            shiftLabel(v) ?? 'Shift time to be confirmed by your supervisor',
            style: text.bodyMedium,
          ),
          const Divider(height: 24),
          Text(switch (v.dutyStatus) {
            'ON_DUTY' => 'On duty',
            'ON_BREAK' => 'On break',
            _ => 'Off duty',
          }, style: text.titleMedium),
          if (open != null) _ShiftClock(open.checkInAt),
          const SizedBox(height: 12),
          if (open == null) ...[
            ElevatedButton.icon(
              onPressed: checkInOpen && !_busy ? _handleCheckIn : null,
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Check in'),
            ),
            const SizedBox(height: 8),
            Text(
              checkInOpen
                  ? 'Be at your station with location on: check-in only works within the station area.'
                  : 'Check-in opens 2 hours before your next shift starts. Be at your station with location turned on.',
              style: text.bodySmall,
            ),
          ] else ...[
            Wrap(
              spacing: 8,
              children: [
                for (final (value, label) in const [
                  ('ON_DUTY', 'On duty'),
                  ('ON_BREAK', 'On break'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: v.dutyStatus == value,
                    onSelected: _busy || v.dutyStatus == value
                        ? null
                        : (_) => _changeDutyStatus(value),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _handleCheckOut,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Check out'),
            ),
          ],
          if ((v.supervisorName ?? '').isNotEmpty) ...[
            const Divider(height: 24),
            Text('Station lead: ${v.supervisorName}', style: text.titleSmall),
            if (phone.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: CallButton(label: 'Call', number: phone),
              ),
          ],
        ],
      ),
    );
  }

  Widget _attendanceCard() {
    final all = _dashboard!.attendance;
    final text = Theme.of(context).textTheme;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Attendance', style: text.titleMedium),
          if (all.isEmpty)
            Text('No shifts recorded yet.', style: text.bodyMedium)
          else
            Text(
              'Total ${formatDuration(timeServed(all, until: DateTime.now()))}',
              style: text.bodySmall,
            ),
          for (final a in all)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${indiaDay(a.checkInAt)}: ${indiaTime(a.checkInAt)} - ${a.checkOutAt == null ? 'now' : indiaTime(a.checkOutAt)}',
                    style: text.titleSmall,
                  ),
                  Text(a.station ?? 'No station', style: text.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── 3. ACCREDITATION BADGE TAB ─────────────────────────────────────────────
  Widget _buildBadgeTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    final volId = _volId(v);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _pendingBanner(isApproved, isRejected),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppTheme.darkPanel),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rajgir Marathon 2027',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.borderLight,
                            ),
                          ),
                          Text(
                            'Official crew pass',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white12,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        volId,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: AppTheme.baseCanvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: isApproved
                          ? Center(
                              child: QrImageView(
                                data:
                                    _dashboard!.badgeCode ??
                                    'RAJGIR-VOLUNTEER:${v.id}',
                                size: 80,
                              ),
                            )
                          : Center(
                              child: Padding(
                                padding: EdgeInsets.all(8),
                                child: Text(
                                  'QR issued\nupon approval',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.slateMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.fullName,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              MetricBadge(
                                label: v.assignedRole ?? v.rolePreference,
                                variant: BadgeVariant.primary,
                              ),
                              MetricBadge(
                                label: isApproved
                                    ? 'Approved'
                                    : isRejected
                                    ? 'Not approved'
                                    : 'Pending review',
                                variant: isApproved
                                    ? BadgeVariant.success
                                    : BadgeVariant.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${shiftLabel(v) ?? 'Shift: assigned before race week'}\nT-shirt size: ${v.tShirtSize} · Kit at briefing',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SECTOR',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          Text(
                            v.assignedSector ?? 'Pending',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'STATION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          Text(
                            v.assignedStation ?? 'TBA',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _certificateCard(),
      ],
    );
  }

  Widget _certificateCard() {
    final v = _dashboard!.volunteer;
    final attendance = _dashboard!.attendance;
    final shifts = completedShifts(attendance).length;
    final hours = hoursServed(attendance).toStringAsFixed(1);
    final ready = certificateReady(attendance);
    final text = Theme.of(context).textTheme;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Certificate of appreciation', style: text.titleMedium),
          const SizedBox(height: 12),
          _detailRow('Completed shifts', '$shifts'),
          _detailRow('Hours served', hours),
          Text(
            ready
                ? 'Your certificate is ready. You can print it or save it as a PDF.'
                : 'Your certificate unlocks after race day (21 Nov 2027) once at least one shift is checked in and out here.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: !ready
                ? null
                : () => runWithSnack(
                    context,
                    () => printPdf(
                      certificatePdf(
                        name: v.fullName,
                        role: v.assignedRole ?? v.rolePreference,
                        volunteerId: _volId(v),
                        hours: hours,
                        shifts: shifts,
                        station: v.assignedStation ?? '',
                        issuedOn: indiaDay(DateTime.now().toIso8601String()),
                      ),
                      'rajgir-volunteer-certificate',
                    ),
                  ),
            icon: Icon(
              ready ? Icons.print_outlined : Icons.lock_outline_rounded,
              size: 18,
            ),
            label: const Text('Print / save PDF'),
          ),
        ],
      ),
    );
  }

  // ── 4. STATION CHECKLIST TAB ───────────────────────────────────────────────
  Widget _buildIncidentsTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    final incidents = _dashboard!.incidents;
    final openCount = incidents.where((i) => i.status != 'RESOLVED').length;
    final sosCount = incidents
        .where((i) => i.isSos || i.severity == 'CRITICAL')
        .length;

    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(isApproved, isRejected),
          const TabIntro(
            'Incident desk',
            subtitle:
                'Report problems on your course and track what you raised.',
          ),
          Row(
            children: [
              Expanded(
                child: _miniStatCard(
                  'TOTAL',
                  '${incidents.length}',
                  AppTheme.obsidianHeadings,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniStatCard(
                  'OPEN',
                  '$openCount',
                  AppTheme.stupaGoldDark,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _miniStatCard(
                  'SOS',
                  '$sosCount',
                  AppTheme.crimsonPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!isApproved)
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Incident Desk Inactive',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      MetricBadge(
                        label: 'LOCKED',
                        variant: BadgeVariant.neutral,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Real-time incident reporting opens once your volunteer application is approved.',
                    style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
                  ),
                ],
              ),
            )
          else ...[
            CustomButton(
              text: 'Report an incident',
              icon: Icons.edit_note_rounded,
              variant: ButtonVariant.outline,
              width: double.infinity,
              onPressed: _reportIncident,
            ),
            const SizedBox(height: 12),
            SosCard(station: v.assignedStation, onSent: _fetchDashboard),
          ],
          const SizedBox(height: 16),
          Text(
            'At your station',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            'Updated every 20 seconds.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (incidents.isEmpty)
            const EmptyState(
              icon: Icons.verified_user_outlined,
              title: 'No incidents logged at your station',
            ),
          for (final i in incidents) _incidentCard(i),
        ],
      ),
    );
  }

  Widget _incidentCard(ApiIncident i) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (i.isSos)
                  const MetricBadge(
                    label: 'SOS',
                    variant: BadgeVariant.primary,
                  ),
                MetricBadge(
                  label: (incidentSeverityLabels[i.severity] ?? i.severity)
                      .split(':')
                      .first,
                  variant: switch (i.severity) {
                    'CRITICAL' => BadgeVariant.primary,
                    'HIGH' => BadgeVariant.warning,
                    _ => BadgeVariant.neutral,
                  },
                ),
                MetricBadge(
                  label: switch (i.status) {
                    'RESOLVED' => 'Resolved',
                    'ACKNOWLEDGED' => 'Acknowledged',
                    _ => 'Open',
                  },
                  variant: i.status == 'RESOLVED'
                      ? BadgeVariant.success
                      : BadgeVariant.warning,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(i.description, style: text.titleSmall),
            const SizedBox(height: 4),
            Text(
              [
                incidentTypeLabels[i.type] ?? i.type,
                indiaDateTime(i.createdAt),
                i.location,
                if ((i.runnerBib ?? '').isNotEmpty) 'Bib ${i.runnerBib}',
              ].where((t) => t.isNotEmpty).join(' · '),
              style: text.bodySmall,
            ),
            if ((i.resolutionNote ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Race control: ${i.resolutionNote}', style: text.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }

  // ── 6. FIELD MANUAL (SOP) TAB ──────────────────────────────────────────────
  // ---------------------------------------------------------------- checklist (website volunteerOps.ts)

  List<ChecklistGroup> get _groups => volunteerChecklistFor(
    _dashboard?.volunteer.assignedRole ?? _dashboard?.volunteer.rolePreference,
  );
  List<(String, String)> get _allItems => [for (final g in _groups) ...g.items];
  bool _isDone(String id) {
    if (_ticks[id] case final ticked?) return ticked;
    final v = _dashboard?.volunteer.checklist[id];
    return v != null && v != false;
  }

  Widget _buildChecklistTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    if (statusLower != 'approved') {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(false, statusLower == 'rejected'),
          const EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Checklist inactive',
            message: 'Once your volunteer application is approved, your station checklist will activate here.',
          ),
        ],
      );
    }
    final items = _allItems;
    final done = items.where((i) => _isDone(i.$1)).length;
    final pct = items.isEmpty ? 0.0 : done / items.length;
    final role = v.assignedRole ?? v.rolePreference;
    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(statusLower == 'approved', statusLower == 'rejected'),
          TabIntro(
            'Station checklist',
            subtitle: 'For your role: $role. Ticks save automatically.',
          ),
          if (statusLower == 'approved') const VolunteerTasksCard(),
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Task Completion Status',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${(pct * 100).round()}% Completed',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 6),
                Text(
                  '$done of ${items.length} mandatory checks completed',
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final g in _groups) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      g.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${g.items.where((i) => _isDone(i.$1)).length}/${g.items.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: AppTheme.surfaceElevated,
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: AppTheme.borderLight),
              ),
              child: Column(
                children: [
                  for (final (id, label) in g.items)
                    CheckboxListTile(
                      value: _isDone(id),
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        label,
                        style: TextStyle(
                          fontSize: 13,
                          decoration: _isDone(id)
                              ? TextDecoration.lineThrough
                              : null,
                          color: _isDone(id)
                              ? AppTheme.slateMuted
                              : AppTheme.charcoalBody,
                        ),
                      ),
                      onChanged: (val) => _toggleChecklist(id, val ?? false),
                    ),
                ],
              ),
            ),
          ],
          Text(
            'Changes to checkboxes are synchronized live to Race Operations Control.',
            style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _tabCtrl.animateTo(5),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: const Text('Read Full SOP Manual'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- SOP manual (website volunteerOps.ts)

  Widget _buildManualTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TabIntro(
          'Field manual',
          subtitle:
              'Read all ${kSopSections.length} modules before your briefing. Ask your station supervisor if anything is unclear.',
        ),
        for (var i = 0; i < kSopSections.length; i++)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: AppTheme.surfaceElevated,
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: AppTheme.borderLight),
            ),
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: AppTheme.crimsonSoft,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                ),
                title: Text(
                  kSopSections[i].title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  kSopSections[i].summary,
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final b in kSopSections[i].blocks)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 8),
                      padding: b.tone == null
                          ? EdgeInsets.zero
                          : const EdgeInsets.all(10),
                      decoration: b.tone == null
                          ? null
                          : BoxDecoration(
                              color: b.tone == 'error'
                                  ? AppTheme.crimsonSoft
                                  : AppTheme.stupaGoldLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (b.heading != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                b.heading!,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: b.tone == 'error'
                                      ? AppTheme.crimsonPrimary
                                      : AppTheme.obsidianHeadings,
                                ),
                              ),
                            ),
                          for (final p in b.points)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '•  ',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      p,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- application (website /volunteer/application)

  Future<void> _withdraw() async {
    final reason = await askText(
      context,
      title: 'Withdraw from volunteering?',
      message: 'Your upcoming shifts are released and the organisers are told. You can ask to rejoin later.',
      label: 'Reason',
      submit: 'Withdraw',
      min: 3,
      max: 300,
    );
    if (reason == null || !mounted) return;
    if (await runWithSnack(
      context,
      () => ApiClient().withdrawVolunteer(reason),
      success: 'You have withdrawn.',
    )) {
      await _fetchDashboard();
    }
  }

  Future<void> _rejoin() async {
    if (await runWithSnack(
      context,
      () => ApiClient().rejoinVolunteer(),
      success: 'Sent. The organisers will review it.',
    )) {
      await _fetchDashboard();
    }
  }

  Future<void> _confirmShift(String id) async {
    if (await runWithSnack(
      context,
      () => ApiClient().confirmVolunteerShift(id),
      success: 'Shift confirmed.',
    )) {
      await _fetchDashboard();
    }
  }

  Future<void> _declineShift(String id) async {
    final reason = await askText(
      context,
      title: 'Decline this shift?',
      message: 'The volunteer desk will find someone else. Tell them why.',
      label: 'Reason',
      submit: 'Decline',
      min: 3,
      max: 300,
    );
    if (reason == null || !mounted) return;
    if (await runWithSnack(
      context,
      () => ApiClient().declineVolunteerShift(id, reason),
      success: 'Shift declined.',
    )) {
      await _fetchDashboard();
    }
  }

  /// Shifts the volunteer desk assigned, with Confirm / Decline while they are open.
  Widget _shiftsCard() {
    String when(Object? a, Object? b) {
      final s = DateTime.tryParse('${a ?? ''}')?.toLocal();
      final e = DateTime.tryParse('${b ?? ''}')?.toLocal();
      if (s == null) return '';
      final day = DateFormat('EEE d MMM').format(s);
      return '$day, ${DateFormat('h:mm a').format(s)}${e == null ? '' : ' to ${DateFormat('h:mm a').format(e)}'}';
    }

    final now = DateTime.now();
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('My shifts', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final sh in _dashboard!.shifts) ...[
            Builder(
              builder: (_) {
                final station =
                    (sh['station'] as Map?)?.cast<String, dynamic>() ??
                    const {};
                final race = (sh['raceCategory'] as Map?)
                    ?.cast<String, dynamic>();
                final status = '${sh['status'] ?? ''}';
                final ends = DateTime.tryParse('${sh['endsAt'] ?? ''}');
                final starts = DateTime.tryParse('${sh['startsAt'] ?? ''}');
                final open = ends == null || ends.isAfter(now);
                final color = switch (status) {
                  'CONFIRMED' => AppTheme.successGreen,
                  'ASSIGNED' => AppTheme.warningOrange,
                  _ => AppTheme.slateMuted,
                };
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${station['name'] ?? 'Station'} · ${sh['role'] ?? station['role'] ?? ''}',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: StatusPill(switch (status) {
                              'ASSIGNED' => 'Please confirm',
                              'CONFIRMED' => 'Confirmed',
                              'DECLINED' => 'Declined',
                              'CANCELLED' => 'Cancelled',
                              'NO_SHOW' => 'No-show',
                              _ => status,
                            }, color: color),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          when(sh['startsAt'], sh['endsAt']),
                          race == null ? 'All races' : '${race['distance']}',
                          if (station['kmMark'] != null)
                            'km ${station['kmMark']}',
                        ].where((t) => t.isNotEmpty).join(' · '),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      if (open &&
                          (status == 'ASSIGNED' || status == 'CONFIRMED')) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            if (status == 'ASSIGNED')
                              FilledButton(
                                onPressed: () => _confirmShift('${sh['id']}'),
                                child: const Text('Confirm'),
                              ),
                            if (status == 'ASSIGNED') const SizedBox(width: 8),
                            if (starts == null || starts.isAfter(now))
                              TextButton(
                                onPressed: () => _declineShift('${sh['id']}'),
                                child: const Text('Decline'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildApplicationTab() {
    final v = _dashboard!.volunteer;
    final status = (v.status ?? 'pending').toLowerCase();
    final approved = status == 'approved', rejected = status == 'rejected';
    final assigned = (v.assignedStation ?? '').isNotEmpty;
    Widget step(
      int n,
      String title,
      String sub,
      bool done, {
      bool current = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: done
                ? AppTheme.successGreen
                : (current ? AppTheme.crimsonPrimary : AppTheme.borderLight),
            child: done
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : Text(
                    '$n',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: current ? Colors.white : AppTheme.slateMuted,
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  sub,
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final submitted = v.submittedAt.length >= 10
        ? v.submittedAt.substring(0, 10)
        : v.submittedAt;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Application Status & Details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Ref: ${_volId(v)}',
          style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 12),
        StatusCard(
          backgroundColor: approved
              ? AppTheme.successSoft
              : (rejected ? AppTheme.crimsonSoft : AppTheme.stupaGoldLight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                approved
                    ? 'Application Approved'
                    : (rejected
                          ? 'Application Not Approved'
                          : 'Application Under Review'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                approved
                    ? 'Congratulations, ${v.fullName}! You have been accepted for ${v.assignedRole ?? v.rolePreference}. Your official accreditation pass and station tools are ready.'
                    : rejected
                    ? 'Your application was not approved this time.${(v.rejectionNote ?? '').isEmpty ? '' : ' Reason: ${v.rejectionNote}.'} You can ask for a new review.'
                    : 'The organisers are reviewing your application for ${v.rolePreference}. This usually takes 48 to 72 hours, and you will be notified once it is decided.',
                style: const TextStyle(fontSize: 13, height: 1.45),
              ),
              if (approved) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _tabCtrl.animateTo(2),
                  child: const Text('View Crew Pass →'),
                ),
              ],
              if (rejected) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _handleReappeal,
                  child: const Text('Re-apply for review'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Application Lifecycle',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              step(1, 'Application Submitted', 'Completed on $submitted', true),
              step(
                2,
                'Committee Vetting',
                approved
                    ? 'Approved by Volunteer Coordination'
                    : (rejected ? 'Not approved' : 'In review'),
                approved,
                current: !approved && !rejected,
              ),
              step(
                3,
                'Station & Shift Allotment',
                assigned
                    ? 'Allotted: ${v.assignedStation}'
                    : 'Allotment scheduled prior to race week',
                assigned,
                current: approved && !assigned,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Role Preferences & Availability',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              _detailRow('Preferred Duty', v.rolePreference),
              _detailRow(
                'Allotted Official Role',
                v.assignedRole ?? 'Assigned before race week',
              ),
              _detailRow(
                'Station Allocation',
                v.assignedStation ?? 'Assigned before race week',
              ),
              _detailRow(
                'Sector Zone',
                v.assignedSector ?? 'Pending assignment',
              ),
              _detailRow(
                'Availability Slots',
                v.availability.isEmpty ? '-' : v.availability.join(', '),
              ),
              _detailRow(
                'Assigned Shift',
                shiftLabel(v) ?? 'Will be confirmed at volunteer briefing',
              ),
              _detailRow(
                'Station Lead',
                v.supervisorName ?? 'Assigned before race week',
              ),
              if ((v.supervisorPhone ?? '').isNotEmpty)
                CallButton(label: 'Call', number: v.supervisorPhone!),
            ],
          ),
        ),
        const SizedBox(height: 14),
        StatusCard(
          backgroundColor: AppTheme.warmHeritage,
          child: Text(
            'Volunteer Kit Collection & Briefing: approved volunteers receive an official Rajgir Marathon Crew T-shirt (Size ${v.tShirtSize}), '
            'accreditation security pass with lanyard, cap, and volunteer handbook. Kit handover takes place at the volunteer briefing: $briefingLine.',
            style: const TextStyle(fontSize: 13, height: 1.45),
          ),
        ),
        const SizedBox(height: 14),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Need to update information?',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Submitted applications cannot be edited online. Email the help desk with your reference ${_volId(v)} and the correction needed.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              TextButton(
                onPressed: () => sendMail(
                  context,
                  EventContacts.helpEmail,
                  'Volunteer ${_volId(v)}: correction',
                ),
                child: const Text(EventContacts.helpEmail),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (status == 'withdrawn')
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You withdrew from volunteering',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Changed your mind? Ask to rejoin and the organisers will review your application again.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _rejoin,
                  child: const Text('Ask to rejoin'),
                ),
              ],
            ),
          )
        else if (status == 'pending' || status == 'approved')
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: AppTheme.errorRed),
            onPressed: _withdraw,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Withdraw from volunteering'),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- profile (website /volunteer/profile)

  Widget _buildProfileTab() {
    final v = _dashboard!.volunteer;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ProfilePhotoCard(user: _me),
        const SizedBox(height: 14),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Crew profile',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              _detailRow('Full Name', v.fullName),
              _detailRow('Primary Email', v.email),
              _detailRow('Mobile Phone', '+91 ${v.phone}'),
              _detailRow('Crew T-Shirt Size', 'Size ${v.tShirtSize}'),
              _detailRow(
                'Languages Spoken',
                (v.languagesSpoken ?? '').isEmpty ? '-' : v.languagesSpoken!,
              ),
              _detailRow('Assigned Role', v.assignedRole ?? v.rolePreference),
              _detailRow(
                'Station & Sector',
                v.assignedStation == null
                    ? 'Assigned before race week'
                    : '${v.assignedStation} · ${v.assignedSector ?? '-'}',
              ),
              _detailRow(
                'First-Aid / CPR',
                v.medicalCertification == true ? 'Certified' : 'Standard Crew',
              ),
              _detailRow(
                'Emergency Contact',
                '${v.emergencyContactName} (+91 ${v.emergencyContactPhone})',
              ),
              _detailRow(
                'Dietary Preferences',
                (v.dietaryRestrictions ?? '').isEmpty
                    ? 'None specified'
                    : v.dietaryRestrictions!,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        StatusCard(
          backgroundColor: AppTheme.stupaGoldLight,
          child: const Text(
            'Fixed Operational Parameters: your volunteer role, allotted station, and shift timings are coordinated centrally by Race Operations Control. '
            'For urgent station reassignments or schedule adjustments, contact your supervisor or the volunteer desk.',
            style: TextStyle(fontSize: 13, height: 1.45),
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ProfileHubScreen())),
          icon: const Icon(Icons.lock_outline_rounded, size: 18),
          label: const Text('Password, security & delete account'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  const SupportTicketsScreen(userRole: ApiRole.VOLUNTEER),
            ),
          ),
          icon: const Icon(Icons.support_agent_rounded, size: 18),
          label: const Text('Volunteer Support & Field Helpdesk'),
        ),
      ],
    );
  }

  /// Website "Volunteer Milestones & To-Do" list.
  Widget _milestonesCard(bool approved, bool rejected) {
    final v = _dashboard!.volunteer;
    final assigned = (v.assignedStation ?? '').isNotEmpty;
    final checkedIn = _dashboard!.attendance.isNotEmpty;
    final steps = [
      (
        'Volunteer application submitted',
        'Applied for ${v.rolePreference}.',
        'Done',
        true,
        null,
      ),
      (
        'Approval by the volunteer team',
        approved
            ? 'You are an approved volunteer crew member.'
            : (rejected
                  ? 'Not approved this time.'
                  : 'Under review by the volunteer team.'),
        approved ? 'Done' : (rejected ? 'Declined' : 'In review'),
        approved,
        null,
      ),
      (
        'Station, sector and shift assignment',
        assigned
            ? '${v.assignedStation} · ${v.assignedSector ?? 'Sector TBA'}'
            : 'Your coordinator assigns your station and shift before race week.',
        assigned ? 'Done' : 'With organizers',
        assigned,
        null,
      ),
      (
        'Read standard operating procedures',
        'Hydration layout, heat illness, radio etiquette and lost-person procedure. About 10 minutes.',
        briefingPassed() ? 'Done' : 'Action needed',
        briefingPassed(),
        5,
      ),
      (
        'Attend volunteer briefing & collect kit',
        '$briefingLine. Collect accreditation and T-shirt (size ${v.tShirtSize}).',
        briefingPassed()
            ? 'Done'
            : approved
            ? 'Action needed'
            : 'Coming up',
        briefingPassed(),
        null,
      ),
      (
        'Check in at your station on race day',
        'Use shift check-in on this dashboard when you arrive at your station during race week.',
        checkedIn ? 'Done' : 'Coming up',
        checkedIn,
        1,
      ),
    ];
    final doneN = steps.where((e) => e.$4).length;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Volunteer Milestones & To-Do',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            '$doneN of ${steps.length} steps complete.',
            style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 10),
          for (final (title, sub, tag, done, tab) in steps)
            InkWell(
              onTap: tab == null ? null : () => _tabCtrl.animateTo(tab),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      done
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: done ? AppTheme.successGreen : AppTheme.coolGrey,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            sub,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.slateMuted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tag,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: done
                            ? AppTheme.successGreen
                            : (tag == 'Action needed'
                                  ? AppTheme.crimsonPrimary
                                  : AppTheme.slateMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _miniStatCard(String label, String value, Color color) {
    return StatusCard(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTheme.displayFamily,
              fontSize: 22,
              fontWeight: FontWeight.w400,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.slateMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Checked in at 3:05 AM | 1:02:05 on shift", counting while it is on screen.
class _ShiftClock extends StatefulWidget {
  final String since;
  const _ShiftClock(this.since);

  @override
  State<_ShiftClock> createState() => _ShiftClockState();
}

class _ShiftClockState extends State<_ShiftClock> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) {
    if (mounted) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = DateTime.tryParse(widget.since);
    final on = start == null ? Duration.zero : DateTime.now().difference(start);
    return Text(
      'Checked in at ${indiaTime(widget.since)} | ${formatDuration(on.isNegative ? Duration.zero : on)} on shift',
      style: Theme.of(context).textTheme.bodyMedium,
    );
  }
}
