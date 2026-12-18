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
        title: const Text('Volunteer Hub'),
        actions: [
          _elevatedAppBarAction(
            icon: Icons.support_agent_rounded,
            tooltip: 'Help & Support',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SupportTicketsScreen(userRole: ApiRole.VOLUNTEER)),
              );
            },
          ),
          _elevatedAppBarAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onTap: _fetchDashboard,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : _dashboard == null
              ? Center(
                  child: Text(_errorMessage ?? 'No active volunteer record found.'),
                )
              : RefreshIndicator(
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _fetchDashboard,
                  child: _buildContent(),
                ),
    );
  }

  Widget _elevatedAppBarAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Center(
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.borderLight),
            boxShadow: const [
              BoxShadow(color: Color(0x12000000), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Tooltip(
                message: tooltip,
                child: Icon(icon, size: 19, color: AppTheme.obsidianHeadings),
              ),
            ),
          ),
        ),
      ),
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
                      Text(
                        'ID: VOL-${v.id.substring(0, v.id.length >= 8 ? 8 : v.id.length).toUpperCase()}',
                        style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted, fontWeight: FontWeight.w700),
                      ),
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
    final checklistRatio = doneCount / checklistItems.length;

    Color dutyColor = const Color(0xFF94A3B8);
    if (v.dutyStatus == 'ON_DUTY') dutyColor = AppTheme.successGreen;
    if (v.dutyStatus == 'ON_BREAK') dutyColor = AppTheme.warningOrange;

    final dutyText = v.dutyStatus == 'ON_DUTY'
        ? 'On Duty'
        : v.dutyStatus == 'ON_BREAK'
            ? 'On Break'
            : 'Off Duty';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Dark Heritage Hero Welcome Card
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1A1216), Color(0xFF31141B), Color(0xFF451622)],
              ),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.crimsonPrimary.withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -10,
                  top: -10,
                  child: Icon(
                    Icons.volunteer_activism_rounded,
                    size: 118,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Stack(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: Center(
                                  child: Text(
                                    _initials(v.fullName),
                                    style: const TextStyle(color: Color(0xFFFDE68A), fontWeight: FontWeight.w900, fontSize: 18),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 13,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: dutyColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFF1A1216), width: 2),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  v.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _heroPill(
                                      isApproved
                                          ? 'Approved'
                                          : isRejected
                                              ? 'Rejected'
                                              : 'Under Review',
                                      isApproved
                                          ? const Color(0xFFDCFCE7)
                                          : isRejected
                                              ? AppTheme.crimsonSoft
                                              : const Color(0xFFFDE68A),
                                      isApproved
                                          ? AppTheme.successGreen
                                          : isRejected
                                              ? AppTheme.crimsonPrimary
                                              : const Color(0xFF78350F),
                                    ),
                                    _heroPill(
                                      v.rolePreference,
                                      Colors.white.withValues(alpha: 0.14),
                                      Colors.white,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _heroInfoChip(Icons.flag_rounded, 'Race: 21 Nov 2027'),
                          _heroInfoChip(Icons.groups_rounded, 'Briefing: 20 Nov · 3 PM'),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. 4-Icon Quick Actions Strip
          Row(
            children: [
              Expanded(
                child: _quickActionTile(
                  Icons.schedule_rounded,
                  'Duty',
                  AppTheme.crimsonPrimary,
                  () => _openSection('duty'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickActionTile(
                  Icons.badge_outlined,
                  'Badge',
                  const Color(0xFF1D4ED8),
                  _showCrewBadgeSheet,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickActionTile(
                  Icons.checklist_rounded,
                  '$doneCount/${checklistItems.length} Tasks',
                  const Color(0xFF0F766E),
                  () => _openSection('checklist'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickActionTile(
                  Icons.menu_book_rounded,
                  'SOPs',
                  AppTheme.stupaGoldDark,
                  _showFieldSopSheet,
                ),
              ),
            ],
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
                    'Your volunteer application was rejected. Submit a re-appeal to be reconsidered.',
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
          const SizedBox(height: 14),

          // 3. 2x2 Visual Icon KPI Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.5,
            children: [
              _kpiTile(
                icon: Icons.radio_button_checked_rounded,
                iconBg: dutyColor.withValues(alpha: 0.14),
                iconColor: dutyColor,
                label: 'DUTY STATUS',
                value: dutyText,
                sub: isCheckedIn ? 'Logged in' : 'Standby',
                valueColor: dutyColor == const Color(0xFF94A3B8) ? AppTheme.obsidianHeadings : dutyColor,
              ),
              _kpiTile(
                icon: Icons.location_on_rounded,
                iconBg: AppTheme.crimsonSoft,
                iconColor: AppTheme.crimsonPrimary,
                label: 'STATION',
                value: v.assignedStation ?? 'Unassigned',
                sub: 'Sector ${v.assignedSector ?? 'TBA'}',
                valueColor: AppTheme.obsidianHeadings,
              ),
              _kpiTile(
                icon: Icons.support_agent_rounded,
                iconBg: const Color(0xFFEFF6FF),
                iconColor: const Color(0xFF1D4ED8),
                label: 'SUPERVISOR',
                value: v.supervisorName ?? 'Volunteer Desk',
                sub: v.supervisorPhone ?? 'Assigned race week',
                valueColor: AppTheme.obsidianHeadings,
              ),
              _kpiTile(
                icon: Icons.assessment_rounded,
                iconBg: AppTheme.stupaGoldLight,
                iconColor: AppTheme.stupaGoldDark,
                label: 'ACTIVITY',
                value: '${_dashboard!.attendance.length} Shifts',
                sub: '${_dashboard!.incidents.length} Incidents',
                valueColor: AppTheme.crimsonPrimary,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 4. Station & Shift Command Card
          Container(
            key: _dutyKey,
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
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
                        color: dutyColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: dutyColor.withValues(alpha: 0.6)),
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
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        v.status?.toUpperCase() ?? 'PENDING',
                        style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  v.assignedStation ?? 'Hydration Station #3 (Ratnagiri Hill base)',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.water_drop_rounded, size: 14, color: AppTheme.stupaGold),
                    const SizedBox(width: 5),
                    Text(
                      v.assignedRole ?? v.rolePreference,
                      style: const TextStyle(fontSize: 13, color: AppTheme.stupaGold, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isCheckedIn ? () => _changeDutyStatus('ON_DUTY') : null,
                        icon: const Icon(Icons.play_circle_fill_rounded, size: 16),
                        label: const Text('ON DUTY', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: v.dutyStatus == 'ON_DUTY' ? AppTheme.successGreen : Colors.white.withValues(alpha: 0.16),
                          disabledBackgroundColor: Colors.white.withValues(alpha: 0.10),
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white54,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isCheckedIn ? () => _changeDutyStatus('ON_BREAK') : null,
                        icon: const Icon(Icons.pause_circle_filled_rounded, size: 16),
                        label: const Text('ON BREAK', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: v.dutyStatus == 'ON_BREAK' ? AppTheme.warningOrange : Colors.white.withValues(alpha: 0.16),
                          disabledBackgroundColor: Colors.white.withValues(alpha: 0.10),
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white54,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 5. Shift Check-in / Check-out Card
          StatusCard(
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: isCheckedIn ? const Color(0xFFDCFCE7) : AppTheme.inputFill,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isCheckedIn ? Icons.how_to_reg_rounded : Icons.login_rounded,
                    color: isCheckedIn ? AppTheme.successGreen : AppTheme.slateMuted,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isCheckedIn ? 'Checked In' : 'Shift Standby',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isCheckedIn ? 'Active on station' : 'Check in on arrival',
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
                  height: 40,
                  onPressed: isCheckedIn
                      ? _handleCheckOut
                      : (isApproved && checkInOpen)
                          ? _handleCheckIn
                          : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 6. Visual Station Checklist with Progress Bar
          Container(
            key: _checklistKey,
            child: StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(Icons.checklist_rounded, color: Color(0xFF0F766E), size: 19),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Station Checklist',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.baseCanvas,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$doneCount / ${checklistItems.length}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0F766E)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: checklistRatio,
                      minHeight: 6,
                      backgroundColor: AppTheme.inputFill,
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF0F766E)),
                    ),
                  ),
                  if (!isApproved) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Unlocks after approval',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.slateMuted),
                    ),
                  ],
                  const SizedBox(height: 6),
                  ...checklistItems.map((item) {
                    final itemId = item['id']!;
                    final isDone = v.checklist[itemId] != null;
                    return CheckboxListTile(
                      value: isDone,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppTheme.successGreen,
                      title: Text(item['title']!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      onChanged: isApproved ? (val) => _toggleChecklist(itemId, val ?? false) : null,
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 7. Emergency SOS & Incident Alert Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.crimsonSoft,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.crimsonBorder, width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(color: AppTheme.crimsonPrimary, shape: BoxShape.circle),
                  child: const Icon(Icons.emergency_rounded, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Incident / SOS Alert',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: AppTheme.crimsonPrimary),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Medical, hazard or lost runner',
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
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  ),
                  child: const Text('Report', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 8. Reported Incidents List
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Station Incidents',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
              ),
              MetricBadge(
                label: '${_dashboard!.incidents.length} Reported',
                variant: BadgeVariant.neutral,
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (_dashboard!.incidents.isEmpty)
            StatusCard(
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified_outlined, color: AppTheme.successGreen, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'All clear at your station',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.slateMuted),
                  ),
                ],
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
        ],
      ),
    );
  }

  Widget _heroPill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _heroInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: const Color(0xFFFDE68A)),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _quickActionTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpiTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
    required String sub,
    required Color valueColor,
  }) {
    return StatusCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(7)),
                child: Icon(icon, size: 14, color: iconColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.slateMuted, letterSpacing: 0.5),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: valueColor),
              ),
              const SizedBox(height: 1),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10.5, color: AppTheme.slateMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
