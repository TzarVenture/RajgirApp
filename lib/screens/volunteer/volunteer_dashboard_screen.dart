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
  const VolunteerDashboardScreen({super.key});

  @override
  State<VolunteerDashboardScreen> createState() => _VolunteerDashboardScreenState();
}

class _VolunteerDashboardScreenState extends State<VolunteerDashboardScreen> {
  ApiVolunteerDashboard? _dashboard;
  bool _isLoading = true;
  String? _errorMessage;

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

  Widget _buildContent() {
    final v = _dashboard!.volunteer;
    final isCheckedIn = _dashboard!.attendance.isNotEmpty &&
        _dashboard!.attendance.any((a) => a.checkOutAt == null);

    Color dutyColor = AppTheme.slateMuted;
    if (v.dutyStatus == 'ON_DUTY') dutyColor = AppTheme.successGreen;
    if (v.dutyStatus == 'ON_BREAK') dutyColor = AppTheme.warningOrange;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Station & Shift Status Banner
          Container(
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
                  text: isCheckedIn ? 'Check Out' : 'Check In',
                  variant: isCheckedIn ? ButtonVariant.outline : ButtonVariant.primary,
                  height: 42,
                  onPressed: isCheckedIn ? _handleCheckOut : _handleCheckIn,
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
                            v.supervisorName ?? 'Sector Lead: Captain R. Sinha',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          Text(
                            v.supervisorPhone ?? 'Helpline: +91 94310 00000',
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
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Station Operational Checklist',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                    ),
                    Icon(Icons.checklist_rounded, color: AppTheme.stupaGoldDark, size: 20),
                  ],
                ),
                const SizedBox(height: 10),
                ...[
                  {'id': 'hydration_stock', 'title': 'Hydration & energy drink supplies stocked'},
                  {'id': 'medical_kit', 'title': 'First-aid kit & ice packs on stand-by'},
                  {'id': 'scanner_test', 'title': 'RFID timing mat & handheld scanner tested'},
                  {'id': 'cones_placed', 'title': 'Course barriers and direction markers checked'},
                ].map((item) {
                  final itemId = item['id']!;
                  final isDone = v.checklist[itemId] != null;
                  return CheckboxListTile(
                    value: isDone,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppTheme.successGreen,
                    title: Text(item['title']!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                    onChanged: (val) => _toggleChecklist(itemId, val ?? false),
                  );
                }),
              ],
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
}
