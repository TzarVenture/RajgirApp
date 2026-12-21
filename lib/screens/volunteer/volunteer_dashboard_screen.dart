import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/user_model.dart';
import '../../models/volunteer_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../support/support_tickets_screen.dart';
import 'report_incident_screen.dart';

class VolunteerDashboardScreen extends StatefulWidget {
  final String? initialSection;
  const VolunteerDashboardScreen({super.key, this.initialSection});

  @override
  State<VolunteerDashboardScreen> createState() => _VolunteerDashboardScreenState();
}

class _VolunteerDashboardScreenState extends State<VolunteerDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  ApiVolunteerDashboard? _dashboard;
  bool _isLoading = true;
  String? _errorMessage;
  bool _handledInitialSection = false;

  static const _checklistItems = [
    {'id': 'hydration_stock', 'title': 'Hydration & energy drink supplies stocked'},
    {'id': 'medical_kit', 'title': 'First-aid kit & ice packs on stand-by'},
    {'id': 'scanner_test', 'title': 'RFID timing mat & handheld scanner tested'},
    {'id': 'cones_placed', 'title': 'Course barriers and direction markers checked'},
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 6, vsync: this, initialIndex: _tabIndexFor(widget.initialSection));
    _fetchDashboard();
  }

  @override
  void dispose() {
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
      default:
        return 0;
    }
  }

  Future<void> _fetchDashboard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await ApiClient().getVolunteerMe();
      if (mounted) setState(() => _dashboard = data);
      if (!_handledInitialSection && data != null && widget.initialSection == 'application') {
        _handledInitialSection = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _showApplicationSheet());
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.statusCode == 429
            ? 'Too many requests. Please wait a few seconds and retry.'
            : e.message);
      }
    } catch (_) {
      if (mounted) setState(() => _errorMessage = 'Failed to load volunteer deployment data.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleCheckIn() async {
    setState(() => _isLoading = true);
    try {
      await ApiClient().volunteerCheckIn();
      await _fetchDashboard();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleCheckOut() async {
    setState(() => _isLoading = true);
    try {
      await ApiClient().volunteerCheckOut();
      await _fetchDashboard();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _changeDutyStatus(String status) async {
    setState(() => _isLoading = true);
    try {
      await ApiClient().setVolunteerDutyStatus(status);
      await _fetchDashboard();
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleChecklist(String itemId, bool done) async {
    try {
      await ApiClient().updateVolunteerChecklist(itemId, done);
      await _fetchDashboard();
    } catch (_) {}
  }

  Future<void> _handleReappeal() async {
    setState(() => _isLoading = true);
    try {
      await ApiClient().reappealVolunteer();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your volunteer application has been resubmitted for review.')),
      );
      await _fetchDashboard();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _volId(ApiVolunteer v) {
    final len = v.id.length >= 8 ? 8 : v.id.length;
    return 'VOL-${v.id.substring(0, len).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Volunteer Hub'),
        actions: [
          IconButton(
            tooltip: 'My Application',
            icon: const Icon(Icons.assignment_outlined),
            onPressed: _dashboard == null ? null : _showApplicationSheet,
          ),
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
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchDashboard,
          ),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: AppTheme.crimsonPrimary,
          unselectedLabelColor: AppTheme.slateMuted,
          indicatorColor: AppTheme.crimsonPrimary,
          tabs: const [
            Tab(icon: Icon(Icons.grid_view_rounded, size: 17), text: 'Overview'),
            Tab(icon: Icon(Icons.schedule_rounded, size: 17), text: 'Shift'),
            Tab(icon: Icon(Icons.badge_outlined, size: 17), text: 'Badge'),
            Tab(icon: Icon(Icons.fact_check_outlined, size: 17), text: 'Checklist'),
            Tab(icon: Icon(Icons.warning_amber_rounded, size: 17), text: 'Incidents'),
            Tab(icon: Icon(Icons.menu_book_outlined, size: 17), text: 'Manual'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : _dashboard == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_errorMessage ?? 'No active volunteer record found.', textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton(onPressed: _fetchDashboard, child: const Text('Retry')),
                      ],
                    ),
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
                  ],
                ),
    );
  }

  Widget _pendingBanner(bool isApproved, bool isRejected) {
    if (isApproved) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isRejected ? AppTheme.crimsonSoft : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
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
            color: isRejected ? AppTheme.crimsonPrimary : const Color(0xFFB45309),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRejected ? 'Application Not Approved' : 'Your application is under review',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isRejected ? AppTheme.crimsonPrimary : const Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isRejected
                      ? 'Submit a re-appeal below for the organizing committee to reconsider.'
                      : 'The organizing committee is reviewing your registration. We will notify you once approved.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isRejected ? AppTheme.charcoalBody : const Color(0xFF78350F),
                  ),
                ),
                if (isRejected) ...[
                  const SizedBox(height: 10),
                  CustomButton(text: 'Re-Appeal Application', height: 40, onPressed: _handleReappeal),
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
    final doneCount = _checklistItems.where((i) => v.checklist[i['id']] != null).length;
    final totalTasks = _checklistItems.length;
    final pct = totalTasks == 0 ? 0 : ((doneCount / totalTasks) * 100).round();
    final dutyText = v.dutyStatus == 'ON_DUTY'
        ? 'On Duty'
        : v.dutyStatus == 'ON_BREAK'
            ? 'On Break'
            : 'Off Duty';

    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(isApproved, isRejected),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              MetricBadge(
                label: isApproved ? 'Approved' : (isRejected ? 'Rejected' : 'Application Under Review'),
                variant: isApproved ? BadgeVariant.success : (isRejected ? BadgeVariant.primary : BadgeVariant.warning),
              ),
              MetricBadge(label: v.rolePreference, variant: BadgeVariant.primary),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Welcome, ${v.fullName}',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
          ),
          const SizedBox(height: 3),
          Text(
            'ID: ${_volId(v)} · Race Day: Sun, 21 Nov · Briefing: 20 Nov, 3:00 pm',
            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 14),

          // 2x2 KPI Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.6,
            children: [
              _kpiBox('DUTY STATUS', dutyText, isApproved ? 'Ready for shift' : 'Shift pending', Icons.schedule_rounded),
              _kpiBox('ASSIGNED STATION', v.assignedStation ?? 'Unassigned', 'Sector: ${v.assignedSector ?? 'TBA'}', Icons.location_on_outlined),
              _kpiBox('SUPERVISOR', v.supervisorName ?? 'Volunteer Desk', v.supervisorPhone ?? 'Assigned race week', Icons.person_outline_rounded),
              _kpiBox('SHIFTS & ALERTS', '${_dashboard!.attendance.length}', '${_dashboard!.incidents.length} incidents logged', Icons.military_tech_outlined),
            ],
          ),
          const SizedBox(height: 14),

          // Checklist Progress Card
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('CHECKLIST PROGRESS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppTheme.slateMuted, letterSpacing: 0.6)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppTheme.inputFill, borderRadius: BorderRadius.circular(10)),
                      child: Text('$pct%', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('$doneCount', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    Text(' / $totalTasks', style: const TextStyle(fontSize: 14, color: AppTheme.slateMuted, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: totalTasks == 0 ? 0 : doneCount / totalTasks,
                    minHeight: 7,
                    backgroundColor: AppTheme.inputFill,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.crimsonPrimary),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Complete every pre-race verification item at your station', style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Checklist Breakdown Donut
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Checklist Breakdown', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    SizedBox(
                      width: 90,
                      height: 90,
                      child: CustomPaint(
                        painter: _VolunteerDonutPainter(
                          doneFraction: totalTasks == 0 ? 0 : doneCount / totalTasks,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('$totalTasks', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                              const Text('TASKS', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: AppTheme.slateMuted)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          _legendRow(AppTheme.successGreen, 'Completed', '$doneCount ($pct%)'),
                          const SizedBox(height: 8),
                          _legendRow(AppTheme.stupaGoldDark, 'Remaining', '${totalTasks - doneCount} (${100 - pct}%)'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Quick Actions 2x2
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Quick actions', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.1,
                  children: [
                    _quickCard('Shift Control', 'Check in / out', () => _tabCtrl.animateTo(1)),
                    _quickCard('Station Checklist', '$doneCount/$totalTasks done', () => _tabCtrl.animateTo(3)),
                    _quickCard('Crew Badge', 'QR pass & cert', () => _tabCtrl.animateTo(2)),
                    _quickCard('Incident Desk', 'Report or track', () => _tabCtrl.animateTo(4)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Milestones & Assignment Details
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Assignment Details', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                _detailRow('Volunteer ID', _volId(v)),
                _detailRow('Assigned Role', v.assignedRole ?? v.rolePreference),
                _detailRow('Station', v.assignedStation ?? 'Awaiting deployment'),
                _detailRow('Sector', v.assignedSector ?? 'To be assigned'),
                _detailRow('Briefing Venue', 'Rajgir Sports Complex'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 2. SHIFT CONTROL TAB ───────────────────────────────────────────────────
  Widget _buildShiftTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    final isCheckedIn = _dashboard!.attendance.any((a) => a.checkOutAt == null);
    final checkInOpen = _dashboard!.checkInOpen;

    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(isApproved, isRejected),
          const Text('Duty & Shift Attendance', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          const Text(
            'Check in and out of your station and toggle your live duty status.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 14),
          if (!isApproved)
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Shift Tools Locked', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      MetricBadge(label: 'LOCKED', variant: BadgeVariant.neutral),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Race-day check-in and live duty status unlock once your application is approved and race week begins.',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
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
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    v.assignedStation ?? 'Assigned station pending',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text('Role: ${v.assignedRole ?? v.rolePreference}', style: const TextStyle(fontSize: 12.5, color: Color(0xFFCBD5E1))),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isCheckedIn ? () => _changeDutyStatus('ON_DUTY') : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: v.dutyStatus == 'ON_DUTY' ? AppTheme.successGreen : Colors.white12,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('ON DUTY', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isCheckedIn ? () => _changeDutyStatus('ON_BREAK') : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: v.dutyStatus == 'ON_BREAK' ? AppTheme.warningOrange : Colors.white12,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('ON BREAK', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            StatusCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(isCheckedIn ? 'Checked In' : 'Shift Standby', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                        Text(isCheckedIn ? 'Active at station' : (checkInOpen ? 'Tap to check in' : 'Opens race week'),
                            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                      ],
                    ),
                  ),
                  CustomButton(
                    text: isCheckedIn ? 'Check Out' : (checkInOpen ? 'Check In' : 'Race Week'),
                    variant: isCheckedIn ? ButtonVariant.outline : ButtonVariant.primary,
                    height: 40,
                    onPressed: isCheckedIn ? _handleCheckOut : (checkInOpen ? _handleCheckIn : null),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          StatusCard(
            backgroundColor: const Color(0xFFF8FAFC),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, size: 18, color: AppTheme.slateMuted),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Always check out at the end of each shift so your hours count toward your Certificate of Appreciation.',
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
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('RAJGIR MARATHON 2027', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFFCBD5E1))),
                        Text('OFFICIAL CREW PASS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(14)),
                      child: Text(volId, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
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
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: isApproved
                          ? Center(child: QrImageView(data: 'RAJGIR-VOL:$volId', size: 80))
                          : const Center(
                              child: Padding(
                                padding: EdgeInsets.all(8),
                                child: Text(
                                  'QR issued\nupon approval',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 10, color: AppTheme.slateMuted, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v.fullName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              MetricBadge(label: v.rolePreference, variant: BadgeVariant.primary),
                              MetricBadge(
                                label: isApproved ? 'Approved' : 'Pending Review',
                                variant: isApproved ? BadgeVariant.success : BadgeVariant.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('T-Shirt Size: ${v.tShirtSize} · Kit at Briefing', style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('SECTOR', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.slateMuted)),
                          Text(v.assignedSector ?? 'Pending', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('STATION', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.slateMuted)),
                          Text(v.assignedStation ?? 'TBA', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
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
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text('Service Certificate', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  ),
                  MetricBadge(label: 'LOCKED', variant: BadgeVariant.neutral),
                ],
              ),
              const SizedBox(height: 10),
              _detailRow('Completed Shifts', '${_dashboard!.attendance.length} shift(s)'),
              _detailRow('Certificate Status', 'Unlocks After Race'),
              const SizedBox(height: 6),
              const Text(
                'Certificates unlock after race day (21 Nov 2027) once your shifts are checked in and out.',
                style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── 4. STATION CHECKLIST TAB ───────────────────────────────────────────────
  Widget _buildChecklistTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    final doneCount = _checklistItems.where((i) => v.checklist[i['id']] != null).length;
    final total = _checklistItems.length;
    final pct = total == 0 ? 0 : ((doneCount / total) * 100).round();

    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(isApproved, isRejected),
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Task Completion Status', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text('$pct% Completed', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : doneCount / total,
                    minHeight: 7,
                    backgroundColor: AppTheme.inputFill,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.crimsonPrimary),
                  ),
                ),
                const SizedBox(height: 6),
                Text('$doneCount of $total mandatory checks completed', style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isApproved) ...[
                  const Text('Checklist Inactive', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text(
                    'Operational checklists become active once your volunteer application is approved.',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
                  ),
                  const Divider(height: 20),
                ],
                ..._checklistItems.map((item) {
                  final id = item['id']!;
                  final done = v.checklist[id] != null;
                  return CheckboxListTile(
                    value: done,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppTheme.successGreen,
                    title: Text(item['title']!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    onChanged: isApproved ? (val) => _toggleChecklist(id, val ?? false) : null,
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 5. INCIDENT DESK TAB ───────────────────────────────────────────────────
  Widget _buildIncidentsTab() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    final incidents = _dashboard!.incidents;
    final openCount = incidents.where((i) => i.status != 'RESOLVED').length;
    final sosCount = incidents.where((i) => i.isSos).length;

    return RefreshIndicator(
      onRefresh: _fetchDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _pendingBanner(isApproved, isRejected),
          Row(
            children: [
              Expanded(child: _miniStatCard('TOTAL', '${incidents.length}', AppTheme.obsidianHeadings)),
              const SizedBox(width: 8),
              Expanded(child: _miniStatCard('OPEN', '$openCount', AppTheme.stupaGoldDark)),
              const SizedBox(width: 8),
              Expanded(child: _miniStatCard('SOS', '$sosCount', AppTheme.crimsonPrimary)),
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
                      const Text('Incident Desk Inactive', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      MetricBadge(label: 'LOCKED', variant: BadgeVariant.neutral),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Real-time incident reporting opens once your volunteer application is approved.',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
                  ),
                ],
              ),
            )
          else
            CustomButton(
              text: 'Report New Incident / SOS',
              icon: Icons.emergency_rounded,
              width: double.infinity,
              onPressed: () {
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const ReportIncidentScreen()))
                    .then((_) => _fetchDashboard());
              },
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.crimsonSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.crimsonBorder),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: AppTheme.crimsonPrimary, size: 19),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Life Safety Urgent Protocol: For life-threatening emergencies, dial 108 (Ambulance) or 112 (Race Control Desk) immediately.',
                    style: TextStyle(fontSize: 12, color: AppTheme.crimsonPrimary, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          if (incidents.isNotEmpty) ...[
            const SizedBox(height: 14),
            ...incidents.map((inc) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: StatusCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            MetricBadge(label: inc.type, variant: inc.isSos ? BadgeVariant.primary : BadgeVariant.neutral),
                            MetricBadge(label: inc.status, variant: inc.status == 'RESOLVED' ? BadgeVariant.success : BadgeVariant.warning),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(inc.description, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        Text('${inc.location} • ${inc.severity}', style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted)),
                      ],
                    ),
                  ),
                )),
          ],
        ],
      ),
    );
  }

  // ── 6. FIELD MANUAL (SOP) TAB ──────────────────────────────────────────────
  Widget _buildManualTab() {
    const modules = [
      (
        '1. Hydration station layout',
        'How a station is laid out, from advance sign to cup-drop zone.',
        '• 200 m before: "Water ahead" sign so runners choose a side.\n'
            '• Tables 1–2: Water. Tables 3–4: Electrolyte. Fruit/energy last.\n'
            '• Keep a clear running lane of at least 3 m.\n'
            '• 50–100 m past last table: cup-drop zone with bins.\n'
            '• Fill cups half to two-thirds and call out "Water!" / "Electrolyte!".',
      ),
      (
        '2. Heat exhaustion recognition',
        'Spot heat illness early, act, and escalate red flags immediately.',
        '• Watch for staggering, confusion, dizziness, or pale/clammy skin.\n'
            '• Move runner to shade, loosen clothing, and apply cold wet towels.\n'
            '• Never force fluids if confused or vomiting — call 108 / Race Control immediately.',
      ),
      (
        '3. Radio etiquette',
        'Keep the channel clear so emergencies get through.',
        '• Think before pressing PTT; keep messages short and factual.\n'
            '• State station number, location, and exact need first.\n'
            '• Stop all non-urgent chatter when an SOS call is active.',
      ),
      (
        '4. Lost child or lost person',
        'Keep them with you and safe; never hand a child to anyone unverified.',
        '• Keep the person in clear sight at your station desk.\n'
            '• Radio Race Control with name, age, clothing description, and station ID.\n'
            '• Verify government ID before releasing a child to a parent/guardian.',
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Field Standard Operating Procedures', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        const Text(
          'Read all 4 essential protocol modules before your volunteer briefing.',
          style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 14),
        ...modules.map(
          (m) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: ExpansionTile(
              shape: const Border(),
              title: Text(m.$1, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
              subtitle: Text(m.$2, style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted)),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              children: [
                Text(m.$3, style: const TextStyle(fontSize: 12.5, color: AppTheme.charcoalBody, height: 1.5)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── MY APPLICATION SHEET ───────────────────────────────────────────────────
  void _showApplicationSheet() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('My Application', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
                    MetricBadge(
                      label: isApproved ? 'APPROVED' : (isRejected ? 'REJECTED' : 'UNDER REVIEW'),
                      variant: isApproved ? BadgeVariant.success : (isRejected ? BadgeVariant.primary : BadgeVariant.warning),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Ref: ${_volId(v)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.slateMuted)),
                const Divider(height: 22),
                _detailRow('Full Name', v.fullName),
                _detailRow('Preferred Duty', v.rolePreference),
                _detailRow('Official Role', v.assignedRole ?? 'Confirmed upon approval'),
                _detailRow('Station', v.assignedStation ?? 'Assigned before race week'),
                _detailRow('Sector', v.assignedSector ?? 'Pending assignment'),
                _detailRow('T-Shirt Size', v.tShirtSize),
                _detailRow('Supervisor', v.supervisorName ?? 'Volunteer Desk'),
                _detailRow('Briefing', '20 Nov, 3:00 pm · Rajgir Sports Complex'),
                const SizedBox(height: 12),
                const Text(
                  'To request changes to your application, email rajgirmarathon@gmail.com with your reference ID.',
                  style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── SHARED SMALL HELPERS ───────────────────────────────────────────────────
  Widget _kpiBox(String label, String value, String sub, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.slateMuted, letterSpacing: 0.5)),
              ),
              Icon(icon, size: 15, color: AppTheme.slateMuted),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: AppTheme.slateMuted)),
            ],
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
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.slateMuted)),
        ],
      ),
    );
  }

  Widget _legendRow(Color color, String label, String val) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
        Text(val, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900)),
      ],
    );
  }

  Widget _quickCard(String title, String sub, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.baseCanvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppTheme.slateMuted)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, size: 15, color: AppTheme.slateMuted),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 118, child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.slateMuted))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class _VolunteerDonutPainter extends CustomPainter {
  final double doneFraction;
  const _VolunteerDonutPainter({required this.doneFraction});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;
    const stroke = 12.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final remPaint = Paint()
      ..color = AppTheme.stupaGoldDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final donePaint = Paint()
      ..color = AppTheme.successGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    canvas.drawCircle(center, radius, remPaint);
    final sweep = doneFraction.clamp(0.0, 1.0) * 2 * math.pi;
    if (sweep > 0) {
      canvas.drawArc(rect, -math.pi / 2, sweep, false, donePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VolunteerDonutPainter oldDelegate) =>
      oldDelegate.doneFraction != doneFraction;
}
