import 'package:flutter/material.dart';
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

class _VolunteerDashboardScreenState extends State<VolunteerDashboardScreen> {
  ApiVolunteerDashboard? _dashboard;
  bool _isLoading = true;
  String? _errorMessage;
  final _dutyKey = GlobalKey();
  final _checklistKey = GlobalKey();
  bool _handledInitialSection = false;

  @override
  void initState() {
    super.initState();
    _fetchDashboard();
  }

  Future<void> _fetchDashboard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await ApiClient().getVolunteerMe();
      setState(() {
        _dashboard = data;
      });
      if (!_handledInitialSection && data != null && widget.initialSection != null) {
        _handledInitialSection = true;
        WidgetsBinding.instance.addPostFrameCallback((_) => _openSection(widget.initialSection!));
      }
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(() => _errorMessage = 'Failed to load volunteer deployment data.');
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
      setState(() => _errorMessage = e.message);
      setState(() => _isLoading = false);
    }
  }

  Future<void> _handleCheckOut() async {
    setState(() => _isLoading = true);
    try {
      await ApiClient().volunteerCheckOut();
      await _fetchDashboard();
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
      setState(() => _isLoading = false);
    }
  }

  Future<void> _changeDutyStatus(String status) async {
    setState(() => _isLoading = true);
    try {
      await ApiClient().setVolunteerDutyStatus(status);
      await _fetchDashboard();
    } catch (_) {
      setState(() => _isLoading = false);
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
      if (mounted) setState(() => _errorMessage = e.message);
      if (mounted) setState(() => _isLoading = false);
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Volunteer Command Hub'),
        actions: [
          IconButton(
            tooltip: 'Help & Support',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SupportTicketsScreen(userRole: ApiRole.VOLUNTEER)),
              );
            },
          ),
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _fetchDashboard),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : _dashboard == null
              ? Center(
                  child: Text(_errorMessage ?? 'No active volunteer record found.'),
                )
              : _buildContent(),
    );
  }

  void _openSection(String section) {
    if (!mounted || _dashboard == null) return;
    if (section == 'badge') {
      _showCrewBadgeSheet();
    } else if (section == 'sops') {
      _showFieldSopSheet();
    } else if (section == 'duty' && _dutyKey.currentContext != null) {
      Scrollable.ensureVisible(_dutyKey.currentContext!, duration: const Duration(milliseconds: 350));
    } else if (section == 'checklist' && _checklistKey.currentContext != null) {
      Scrollable.ensureVisible(_checklistKey.currentContext!, duration: const Duration(milliseconds: 350));
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'V';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _showCrewBadgeSheet() {
    final v = _dashboard!.volunteer;
    final isApproved = v.status?.toLowerCase() == 'approved';
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppTheme.obsidianHeadings,
                  child: Text(_initials(v.fullName), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(v.fullName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                      Text('ID: VOL-${v.id.substring(0, v.id.length >= 8 ? 8 : v.id.length).toUpperCase()}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                MetricBadge(
                  label: isApproved ? 'APPROVED' : 'UNDER REVIEW',
                  variant: isApproved ? BadgeVariant.success : BadgeVariant.warning,
                ),
              ],
            ),
            const Divider(height: 24),
            _badgeRow('Role Preference', v.assignedRole ?? v.rolePreference),
            _badgeRow('Assigned Station', v.assignedStation ?? 'Unassigned (Assigned race week)'),
            _badgeRow('Sector', v.assignedSector ?? 'TBA'),
            _badgeRow('T-Shirt Size', v.tShirtSize),
            _badgeRow('Supervisor', v.supervisorName ?? 'Volunteer Desk'),
          ],
        ),
      ),
    );
  }

  Widget _badgeRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(width: 120, child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppTheme.slateMuted))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }

  void _showFieldSopSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Field SOP Manual', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            SizedBox(height: 12),
            Text('1. Report at your assigned station 60 minutes prior to gun time.', style: TextStyle(fontSize: 13, height: 1.5)),
            SizedBox(height: 6),
            Text('2. Check in via Duty & Shift Control upon arrival and verify your checklist.', style: TextStyle(fontSize: 13, height: 1.5)),
            SizedBox(height: 6),
            Text('3. For any runner collapse, heat exhaustion, or route hazard, raise an Incident / SOS immediately.', style: TextStyle(fontSize: 13, height: 1.5)),
            SizedBox(height: 6),
            Text('4. Emergency Helplines: 112 (Emergency), 108 (Ambulance), 100 (Police).', style: TextStyle(fontSize: 13, height: 1.5, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final v = _dashboard!.volunteer;
    final statusLower = (v.status ?? 'pending').toLowerCase();
    final isApproved = statusLower == 'approved';
    final isRejected = statusLower == 'rejected';
    final isCheckedIn = _dashboard!.attendance.isNotEmpty &&
        _dashboard!.attendance.any((a) => a.checkOutAt == null);
    final checkInOpen = _dashboard!.checkInOpen;

    const checklistItems = [
      {'id': 'hydration_stock', 'title': 'Hydration & energy drink supplies stocked'},
      {'id': 'medical_kit', 'title': 'First-aid kit & ice packs on stand-by'},
      {'id': 'scanner_test', 'title': 'RFID timing mat & handheld scanner tested'},
      {'id': 'cones_placed', 'title': 'Course barriers and direction markers checked'},
    ];
    final doneCount = checklistItems.where((i) => v.checklist[i['id']] != null).length;

    Color dutyColor = AppTheme.slateMuted;
    if (v.dutyStatus == 'ON_DUTY') dutyColor = AppTheme.successGreen;
    if (v.dutyStatus == 'ON_BREAK') dutyColor = AppTheme.warningOrange;

    final dutyText = v.dutyStatus == 'ON_DUTY'
        ? 'On Duty'
        : v.dutyStatus == 'ON_BREAK'
            ? 'On Break'
            : 'Off Duty';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mobile Overview Hub Welcome Card (matching website Overview Hub)
          StatusCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          _initials(v.fullName),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              MetricBadge(
                                label: isApproved
                                    ? 'Approved'
                                    : isRejected
                                        ? 'Application Rejected'
                                        : 'Application Under Review',
                                variant: isApproved
                                    ? BadgeVariant.success
                                    : isRejected
                                        ? BadgeVariant.primary
                                        : BadgeVariant.warning,
                              ),
                              MetricBadge(label: v.rolePreference, variant: BadgeVariant.primary),
                              MetricBadge(label: dutyText, variant: BadgeVariant.neutral),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Welcome, ${v.fullName}',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Race Day: Sun, 21 Nov, 2027 · Briefing: 20 Nov, 3:00 pm (Rajgir Sports Complex)',
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _quickChip(Icons.schedule_rounded, 'Duty & Shift', true, () => _openSection('duty')),
                    _quickChip(Icons.badge_outlined, 'Crew Badge', false, _showCrewBadgeSheet),
                    _quickChip(Icons.checklist_rounded, 'Checklist ($doneCount/${checklistItems.length})', false, () => _openSection('checklist')),
                    _quickChip(Icons.menu_book_rounded, 'Field SOPs', false, _showFieldSopSheet),
                  ],
                ),
              ],
            ),
          ),
          if (isRejected) ...[
            const SizedBox(height: 12),
            StatusCard(
              backgroundColor: AppTheme.crimsonSoft,
              border: Border.all(color: AppTheme.crimsonBorder),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.cancel_outlined, color: AppTheme.crimsonPrimary, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Application Not Approved',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppTheme.crimsonPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Your volunteer application was rejected. You can submit a re-appeal to be reconsidered by the organizing committee.',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.charcoalBody, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  CustomButton(
                    text: 'Re-Appeal Application',
                    width: double.infinity,
                    height: 44,
                    onPressed: _handleReappeal,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // 2x2 Compact Mobile KPI Grid (matching website 4 metric cards)
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _kpiTile('LIVE DUTY STATUS', dutyText, 'Shift timing confirmed by supervisor', dutyColor),
              _kpiTile('DEPLOYMENT STATION', v.assignedStation ?? 'Unassigned', 'Sector: ${v.assignedSector ?? 'TBA'}', AppTheme.obsidianHeadings),
              _kpiTile('STATION SUPERVISOR', v.supervisorName ?? 'Volunteer Desk', v.supervisorPhone ?? 'Assigned before race week', AppTheme.obsidianHeadings),
              _kpiTile('SERVICE & ACTIVITY', '${_dashboard!.attendance.length} shifts', '${_dashboard!.incidents.length} incident reports', AppTheme.crimsonPrimary),
            ],
          ),
          const SizedBox(height: 16),

          // Station & Shift Status Banner
          Container(
            key: _dutyKey,
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: dutyColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: dutyColor.withOpacity(0.5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: dutyColor, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            v.dutyStatus.replaceAll('_', ' '),
                            style: TextStyle(
                              color: dutyColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'STATUS: ${v.status?.toUpperCase() ?? 'APPROVED'}',
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  v.assignedStation ?? 'Hydration Station #3 (Ratnagiri Hill base)',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Role: ${v.assignedRole ?? v.rolePreference}',
                  style: const TextStyle(fontSize: 13, color: AppTheme.stupaGold, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 20),

                // Duty Toggle Buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isCheckedIn ? () => _changeDutyStatus('ON_DUTY') : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: v.dutyStatus == 'ON_DUTY' ? AppTheme.successGreen : Colors.white12,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('ON DUTY', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isCheckedIn ? () => _changeDutyStatus('ON_BREAK') : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: v.dutyStatus == 'ON_BREAK' ? AppTheme.warningOrange : Colors.white12,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('ON BREAK', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Shift Check-in / Check-out Tile
          StatusCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isCheckedIn ? const Color(0xFFF0FDF4) : AppTheme.baseCanvas,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isCheckedIn ? Icons.how_to_reg_rounded : Icons.login_rounded,
                    color: isCheckedIn ? AppTheme.successGreen : AppTheme.slateMuted,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCheckedIn ? 'Checked In' : 'Shift Not Started',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isCheckedIn
                            ? 'Currently logged on station'
                            : 'Check in upon reaching your assigned sector',
                        style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                      ),
                    ],
                  ),
                ),
                CustomButton(
                  text: isCheckedIn
                      ? 'Check Out'
                      : !isApproved
                          ? 'Pending'
                          : !checkInOpen
                              ? 'Race Week'
                              : 'Check In',
                  variant: isCheckedIn ? ButtonVariant.outline : ButtonVariant.primary,
                  height: 42,
                  onPressed: isCheckedIn
                      ? _handleCheckOut
                      : (isApproved && checkInOpen)
                          ? _handleCheckIn
                          : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Supervisor & Station Details
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sector Supervisor',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, color: AppTheme.crimsonPrimary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.supervisorName ?? 'Volunteer Desk',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          Text(
                            v.supervisorPhone ?? 'Coordinator assigned before race week',
                            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Station Checklist Section
          Container(
            key: _checklistKey,
            child: StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Station Operational Checklist',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                      ),
                      Icon(Icons.checklist_rounded, color: isApproved ? AppTheme.stupaGoldDark : AppTheme.slateMuted, size: 20),
                    ],
                  ),
                  if (!isApproved) ...[
                    const SizedBox(height: 6),
                    const Text(
                      'Checklist unlocks once your volunteer application is approved.',
                      style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                    ),
                  ],
                  const SizedBox(height: 10),
                  ...checklistItems.map((item) {
                    final itemId = item['id']!;
                    final isDone = v.checklist[itemId] != null;
                    return CheckboxListTile(
                      value: isDone,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppTheme.successGreen,
                      title: Text(item['title']!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                      onChanged: isApproved ? (val) => _toggleChecklist(itemId, val ?? false) : null,
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Emergency SOS & Incident Reporting Section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.crimsonSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.crimsonBorder, width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(color: AppTheme.crimsonPrimary, shape: BoxShape.circle),
                  child: const Icon(Icons.emergency_rounded, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Incident / SOS Alert',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.crimsonPrimary),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Report medical emergencies, hazards, or lost runners directly to Race Control.',
                        style: TextStyle(fontSize: 12, color: AppTheme.charcoalBody),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ReportIncidentScreen()),
                    ).then((_) => _fetchDashboard());
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.crimsonPrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Report'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Reported Incidents List
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recent Station Incidents',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
              ),
              MetricBadge(
                label: '${_dashboard!.incidents.length} Reported',
                variant: BadgeVariant.neutral,
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_dashboard!.incidents.isEmpty)
            StatusCard(
              child: const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No active incidents at your station. Clear course!',
                    style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
                  ),
                ),
              ),
            )
          else
            ..._dashboard!.incidents.map((inc) {
              final isSos = inc.isSos;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                child: StatusCard(
                  border: Border.all(
                    color: isSos ? AppTheme.crimsonPrimary : AppTheme.borderLight,
                    width: isSos ? 1.5 : 1.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          MetricBadge(
                            label: inc.type,
                            variant: isSos ? BadgeVariant.primary : BadgeVariant.neutral,
                          ),
                          MetricBadge(
                            label: inc.status,
                            variant: inc.status == 'RESOLVED' ? BadgeVariant.success : BadgeVariant.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(inc.description, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        'Location: ${inc.location} • Severity: ${inc.severity}',
                        style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _quickChip(IconData icon, String label, bool primary, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: primary ? AppTheme.crimsonPrimary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: primary ? AppTheme.crimsonPrimary : AppTheme.borderLight),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: primary ? Colors.white : AppTheme.obsidianHeadings),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primary ? Colors.white : AppTheme.obsidianHeadings,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpiTile(String label, String value, String sub, Color valueColor) {
    return StatusCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.slateMuted, letterSpacing: 0.6),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: valueColor),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: AppTheme.slateMuted),
          ),
        ],
      ),
    );
  }
}
