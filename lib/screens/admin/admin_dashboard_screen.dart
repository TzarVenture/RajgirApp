import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/user_model.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

/// Mobile Operations Console for ORGANIZER and SUPER_ADMIN accounts, backed by
/// GET /admin/overview, GET /admin/applications, POST /admin/applications/:type/:id/review,
/// and GET /incidents.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _api = ApiClient();
  bool _loading = true;
  String? _error;
  ApiUser? _user;
  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _pendingApps = [];
  List<Map<String, dynamic>> _incidents = [];
  String? _busyAppId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = await _api.getMe();
      if (user.role != ApiRole.ORGANIZER && user.role != ApiRole.SUPER_ADMIN) {
        _error = 'Staff authorization (Organizer or Super Admin) is required.';
        if (mounted) setState(() => _loading = false);
        return;
      }
      _user = user;

      final results = await Future.wait([
        _api.getAdminOverview(),
        _api.getAdminApplications(),
        _api.getAdminIncidents(),
      ]);

      _overview = results[0] as Map<String, dynamic>;

      final appsMap = results[1] as Map<String, dynamic>;
      final flattened = <Map<String, dynamic>>[];
      const keyToType = {
        'corporates': ('corporate', 'companyName'),
        'schools': ('school', 'schoolName'),
        'sponsors': ('sponsor', 'brandName'),
        'vendors': ('vendor', 'businessName'),
        'tourism': ('tourism', 'businessName'),
      };
      for (final entry in keyToType.entries) {
        final list = (appsMap[entry.key] as List?) ?? [];
        for (final raw in list) {
          final item = (raw as Map).cast<String, dynamic>();
          final status = (item['status'] ?? 'pending').toString().toLowerCase();
          if (status == 'pending') {
            flattened.add({
              'type': entry.value.$1,
              'name': (item[entry.value.$2] ?? 'Application').toString(),
              'id': (item['id'] ?? '').toString(),
              'status': status,
              'contact': (item['contact'] as Map?)?.cast<String, dynamic>() ?? {},
            });
          }
        }
      }
      _pendingApps = flattened;

      _incidents = (results[2] as List).map((e) => (e as Map).cast<String, dynamic>()).toList();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Could not load staff operations console. Please try again.';
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _review(Map<String, dynamic> app, String decision) async {
    final id = app['id'] as String;
    final type = app['type'] as String;
    setState(() => _busyAppId = id);
    try {
      await _api.reviewAdminApplication(type: type, id: id, decision: decision);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${app['name']} ${decision == 'approve' ? 'approved' : 'rejected'}.')),
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyAppId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSuperAdmin = _user?.role == ApiRole.SUPER_ADMIN;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Text(isSuperAdmin ? 'Super Admin Console' : 'Organizer Console'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: [
                      StatusCard(
                        child: Column(
                          children: [
                            const Icon(Icons.lock_outline_rounded, size: 40, color: AppTheme.crimsonPrimary),
                            const SizedBox(height: 12),
                            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                            const SizedBox(height: 16),
                            TextButton(onPressed: _load, child: const Text('Retry')),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      StatusCard(
                        backgroundColor: const Color(0xFF111827),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppTheme.crimsonPrimary,
                              child: Icon(
                                isSuperAdmin ? Icons.shield_rounded : Icons.admin_panel_settings_rounded,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _user?.fullName ?? 'Staff Member',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isSuperAdmin ? 'SUPER ADMIN' : 'RACE ORGANIZER',
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Platform Metrics Grid
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.9,
                        children: [
                          _kpiCard('Runners', '${_overview['totalRunners'] ?? 0}', AppTheme.crimsonPrimary),
                          _kpiCard('Volunteers', '${_overview['totalVolunteers'] ?? 0}', const Color(0xFF15803D)),
                          _kpiCard('Pending Reviews', '${_overview['pendingApprovalsCount'] ?? 0}', AppTheme.stupaGoldDark),
                          _kpiCard('Open Incidents', '${_overview['openIncidentsCount'] ?? 0}', const Color(0xFF1D4ED8)),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Pending Applications Queue
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Pending Applications', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          MetricBadge(
                            label: '${_pendingApps.length} PENDING',
                            variant: _pendingApps.isEmpty ? BadgeVariant.success : BadgeVariant.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_pendingApps.isEmpty)
                        const StatusCard(
                          child: Text(
                            'No pending Corporate, School, Sponsor, Vendor, or Tourism applications.',
                            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
                          ),
                        )
                      else
                        ..._pendingApps.map((app) {
                          final contact = app['contact'] as Map<String, dynamic>;
                          final busy = _busyAppId == app['id'];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: StatusCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          app['name'] as String,
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                                        ),
                                      ),
                                      MetricBadge(
                                        label: (app['type'] as String).toUpperCase(),
                                        variant: BadgeVariant.neutral,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${contact['fullName'] ?? ''} · ${contact['email'] ?? ''}',
                                    style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton(
                                        onPressed: busy ? null : () => _review(app, 'reject'),
                                        child: const Text('Reject', style: TextStyle(color: AppTheme.errorRed, fontWeight: FontWeight.w700)),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        onPressed: busy ? null : () => _review(app, 'approve'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.successGreen,
                                          foregroundColor: Colors.white,
                                        ),
                                        child: busy
                                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                            : const Text('Approve', style: TextStyle(fontWeight: FontWeight.w700)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),

                      const SizedBox(height: 20),

                      // Recent Field Incidents
                      Text(
                        'Field Incidents (${_incidents.length})',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      if (_incidents.isEmpty)
                        const StatusCard(
                          child: Text('No field incidents reported.', style: TextStyle(fontSize: 13, color: AppTheme.slateMuted)),
                        )
                      else
                        ..._incidents.take(8).map((inc) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: StatusCard(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  const Icon(Icons.warning_amber_rounded, color: AppTheme.crimsonPrimary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('${inc['type'] ?? 'INCIDENT'} · ${inc['severity'] ?? ''}',
                                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                        Text('${inc['description'] ?? ''}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                                      ],
                                    ),
                                  ),
                                  MetricBadge(
                                    label: '${inc['status'] ?? 'OPEN'}',
                                    variant: '${inc['status']}' == 'RESOLVED' ? BadgeVariant.success : BadgeVariant.warning,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                    ],
                  ),
      ),
    );
  }

  Widget _kpiCard(String label, String value, Color accent) {
    return StatusCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: accent)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.slateMuted)),
        ],
      ),
    );
  }
}
