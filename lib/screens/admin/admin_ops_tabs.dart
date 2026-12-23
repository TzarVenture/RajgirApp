import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

/// Overview, Users, and Events tabs for [AdminDashboardScreen].
class AdminOverviewTab extends StatefulWidget {
  final ValueChanged<int> onJumpToTab;
  const AdminOverviewTab({super.key, required this.onJumpToTab});

  @override
  State<AdminOverviewTab> createState() => _AdminOverviewTabState();
}

class _AdminOverviewTabState extends State<AdminOverviewTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _overview = const {};
  Map<String, dynamic> _appeals = const {};
  List<Map<String, dynamic>> _feed = const [];
  int _feedUnread = 0;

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
      final results = await Future.wait<dynamic>([
        ApiClient().getAdminOverview(),
        ApiClient().getAdminAppealsSummary(),
        ApiClient().getAdminFeed(limit: 25),
      ]);
      if (!mounted) return;
      final feedRes =
          results[2] as ({List<Map<String, dynamic>> items, int unreadCount});
      setState(() {
        _overview = results[0] as Map<String, dynamic>;
        _appeals = results[1] as Map<String, dynamic>;
        _feed = feedRes.items;
        _feedUnread = feedRes.unreadCount;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not load admin overview.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markFeedRead() async {
    try {
      await ApiClient().markAdminFeedReadAll();
      if (mounted) setState(() => _feedUnread = 0);
      _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.slateMuted),
              ),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final totalUsers = _overview['totalUsers'] ?? _overview['usersCount'] ?? 0;
    final runners = _overview['runnersCount'] ?? _overview['runners'] ?? 0;
    final volunteers =
        _overview['volunteersCount'] ?? _overview['volunteers'] ?? 0;
    final revenue =
        _overview['confirmedRevenue'] ?? _overview['totalRevenue'] ?? 0;
    final pendingApps =
        _appeals['pendingProfiles'] ?? _appeals['applications'] ?? 0;
    final lateAppeals =
        _appeals['runnerLateAppeals'] ?? _appeals['lateAppeals'] ?? 0;
    final quotaAppeals =
        _appeals['runnerQuotaAppeals'] ?? _appeals['quotaAppeals'] ?? 0;
    final commAppeals = _appeals['communityAppeals'] ?? 0;

    return RefreshIndicator(
      color: AppTheme.crimsonPrimary,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.65,
            children: [
              _kpiCard(
                'Total Users',
                '$totalUsers',
                Icons.people_rounded,
                AppTheme.crimsonPrimary,
                () => widget.onJumpToTab(1),
              ),
              _kpiCard(
                'Runners',
                '$runners',
                Icons.directions_run_rounded,
                const Color(0xFF1D4ED8),
                () => widget.onJumpToTab(2),
              ),
              _kpiCard(
                'Volunteers',
                '$volunteers',
                Icons.volunteer_activism_rounded,
                const Color(0xFF0F766E),
                () => widget.onJumpToTab(3),
              ),
              _kpiCard(
                'Revenue',
                '₹$revenue',
                Icons.payments_rounded,
                AppTheme.stupaGoldDark,
                () => widget.onJumpToTab(5),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Pending Queues',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          StatusCard(
            onTap: () => widget.onJumpToTab(3),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MetricBadge(
                  label: 'Partner Apps: $pendingApps',
                  variant: BadgeVariant.warning,
                ),
                MetricBadge(
                  label: 'Late Appeals: $lateAppeals',
                  variant: BadgeVariant.primary,
                ),
                MetricBadge(
                  label: 'Quota Appeals: $quotaAppeals',
                  variant: BadgeVariant.neutral,
                ),
                MetricBadge(
                  label: 'Community Appeals: $commAppeals',
                  variant: BadgeVariant.neutral,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Admin Activity Feed ($_feedUnread unread)',
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_feedUnread > 0)
                TextButton(
                  onPressed: _markFeedRead,
                  child: const Text(
                    'Mark all read',
                    style: TextStyle(
                      color: AppTheme.crimsonPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (_feed.isEmpty)
            const StatusCard(
              child: Text(
                'No admin feed items yet.',
                style: TextStyle(color: AppTheme.slateMuted),
              ),
            )
          else
            ..._feed.map((item) {
              final unread = item['isRead'] == false;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                child: StatusCard(
                  padding: const EdgeInsets.all(12),
                  backgroundColor: unread
                      ? AppTheme.crimsonSoft.withValues(alpha: 0.45)
                      : Colors.white,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['title'] as String? ?? 'Update',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: unread
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                          MetricBadge(
                            label: (item['category'] as String? ?? 'SYSTEM'),
                            variant: BadgeVariant.neutral,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['message'] as String? ?? '',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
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

  Widget _kpiCard(
    String label,
    String value,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return StatusCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 20),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 12,
                color: AppTheme.coolGrey,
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
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.slateMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _users = const [];
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await ApiClient().getAdminUsers(limit: 300);
      if (mounted) setState(() => _users = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleStatus(Map<String, dynamic> user) async {
    final id = user['id'] as String? ?? '';
    final status = (user['status'] as String? ?? 'ACTIVE').toUpperCase();
    final next = status == 'SUSPENDED' ? 'ACTIVE' : 'SUSPENDED';
    try {
      await ApiClient().setAdminUserStatus(id, next);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final id = user['id'] as String? ?? '';
    final email = user['email'] as String? ?? '';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete User?'),
        content: Text('Permanently delete $email? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppTheme.crimsonPrimary),
            ),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiClient().deleteAdminUser(id);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _openCreateUser() async {
    final firstCtrl = TextEditingController();
    final lastCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();
    String role = 'RUNNER';

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Create User'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: firstCtrl,
                  decoration: const InputDecoration(labelText: 'First Name'),
                ),
                TextField(
                  controller: lastCtrl,
                  decoration: const InputDecoration(labelText: 'Last Name'),
                ),
                TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                TextField(
                  controller: pwdCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items:
                      const [
                            'RUNNER',
                            'VOLUNTEER',
                            'INFLUENCER',
                            'TEAM_CAPTAIN',
                            'CORPORATE_MANAGER',
                            'SCHOOL_COORDINATOR',
                            'SPONSOR',
                            'VENDOR',
                            'TOURISM_PARTNER',
                            'SUPER_ADMIN',
                          ]
                          .map(
                            (r) => DropdownMenuItem(value: r, child: Text(r)),
                          )
                          .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => role = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.crimsonPrimary,
              ),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    if (created == true) {
      try {
        await ApiClient().createAdminUser({
          'firstName': firstCtrl.text.trim(),
          'lastName': lastCtrl.text.trim(),
          'email': emailCtrl.text.trim(),
          'phone': phoneCtrl.text.trim(),
          'password': pwdCtrl.text,
          'role': role,
        });
        _load();
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
    firstCtrl.dispose();
    lastCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    pwdCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _users.where((u) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final name =
          '${u['firstName'] ?? ''} ${u['lastName'] ?? ''} ${u['fullName'] ?? ''}'
              .toLowerCase();
      final email = (u['email'] as String? ?? '').toLowerCase();
      final role = (u['role'] as String? ?? '').toLowerCase();
      return name.contains(q) || email.contains(q) || role.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search users by name, email, role...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _openCreateUser,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                label: const Text('Add'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.crimsonPrimary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.crimsonPrimary,
                  ),
                )
              : RefreshIndicator(
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final u = filtered[i];
                      final name =
                          ('${u['firstName'] ?? ''} ${u['lastName'] ?? ''}')
                              .trim();
                      final status = u['status'] as String? ?? 'ACTIVE';
                      final role = u['role'] as String? ?? 'ONBOARDING';
                      final isAdmin = role == 'SUPER_ADMIN';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: StatusCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name.isEmpty
                                          ? (u['email'] as String? ?? 'User')
                                          : name,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      u['email'] as String? ?? '',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.slateMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      children: [
                                        MetricBadge(
                                          label: role,
                                          variant: isAdmin
                                              ? BadgeVariant.primary
                                              : BadgeVariant.neutral,
                                        ),
                                        MetricBadge(
                                          label: status,
                                          variant: status == 'SUSPENDED'
                                              ? BadgeVariant.warning
                                              : BadgeVariant.success,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (!isAdmin)
                                PopupMenuButton<String>(
                                  onSelected: (v) {
                                    if (v == 'status') _toggleStatus(u);
                                    if (v == 'delete') _deleteUser(u);
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'status',
                                      child: Text(
                                        status == 'SUSPENDED'
                                            ? 'Reactivate'
                                            : 'Suspend',
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        'Delete User',
                                        style: TextStyle(
                                          color: AppTheme.crimsonPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class AdminEventsTab extends StatefulWidget {
  const AdminEventsTab({super.key});

  @override
  State<AdminEventsTab> createState() => _AdminEventsTabState();
}

class _AdminEventsTabState extends State<AdminEventsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _events = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await ApiClient().getAdminEvents();
      if (mounted) setState(() => _events = list);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor([Map<String, dynamic>? existing]) async {
    final distCtrl = TextEditingController(
      text: existing?['distance'] as String? ?? '',
    );
    final titleCtrl = TextEditingController(
      text: existing?['title'] as String? ?? '',
    );
    final feeCtrl = TextEditingController(text: '${existing?['fee'] ?? 999}');
    final capCtrl = TextEditingController(
      text: '${existing?['capacity'] ?? 1000}',
    );
    final ageCtrl = TextEditingController(text: '${existing?['minAge'] ?? 18}');
    final startCtrl = TextEditingController(
      text: existing?['startTime'] as String? ?? '05:30',
    );
    final cutoffCtrl = TextEditingController(
      text: '${existing?['cutoffMinutes'] ?? 180}',
    );
    final terrainCtrl = TextEditingController(
      text: existing?['terrain'] as String? ?? '',
    );
    final descCtrl = TextEditingController(
      text: existing?['description'] as String? ?? '',
    );
    bool isTimed = existing?['isTimed'] as bool? ?? true;
    bool isActive = existing?['isActive'] as bool? ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            existing == null
                ? 'New Race Category'
                : 'Edit ${existing['distance']}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: distCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Distance (e.g. 21.1 KM)',
                  ),
                ),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: feeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Fee (₹)'),
                ),
                TextField(
                  controller: capCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Capacity'),
                ),
                TextField(
                  controller: ageCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Min Age'),
                ),
                TextField(
                  controller: startCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Start Time (HH:MM)',
                  ),
                ),
                TextField(
                  controller: cutoffCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Cutoff (minutes)',
                  ),
                ),
                TextField(
                  controller: terrainCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Terrain (optional)',
                  ),
                ),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                SwitchListTile(
                  title: const Text('RFID Timed'),
                  value: isTimed,
                  onChanged: (v) => setDlg(() => isTimed = v),
                ),
                SwitchListTile(
                  title: const Text('Active'),
                  value: isActive,
                  onChanged: (v) => setDlg(() => isActive = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.crimsonPrimary,
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      try {
        await ApiClient().upsertAdminEvent({
          if (existing?['id'] != null) 'id': existing!['id'],
          'distance': distCtrl.text.trim(),
          'title': titleCtrl.text.trim(),
          'fee': int.tryParse(feeCtrl.text.trim()) ?? 999,
          'capacity': int.tryParse(capCtrl.text.trim()) ?? 1000,
          'minAge': int.tryParse(ageCtrl.text.trim()) ?? 18,
          'startTime': startCtrl.text.trim(),
          'cutoffMinutes': int.tryParse(cutoffCtrl.text.trim()) ?? 180,
          'isTimed': isTimed,
          'isActive': isActive,
          if (terrainCtrl.text.trim().isNotEmpty)
            'terrain': terrainCtrl.text.trim(),
          if (descCtrl.text.trim().isNotEmpty)
            'description': descCtrl.text.trim(),
        });
        _load();
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
    distCtrl.dispose();
    titleCtrl.dispose();
    feeCtrl.dispose();
    capCtrl.dispose();
    ageCtrl.dispose();
    startCtrl.dispose();
    cutoffCtrl.dispose();
    terrainCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _deleteEvent(String id, String distance) async {
    try {
      await ApiClient().deleteAdminEvent(id);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        backgroundColor: AppTheme.crimsonPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Category'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : RefreshIndicator(
              color: AppTheme.crimsonPrimary,
              onRefresh: _load,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                itemCount: _events.length,
                itemBuilder: (_, i) {
                  final ev = _events[i];
                  final count = ev['registrationsCount'] ?? 0;
                  final active = ev['isActive'] as bool? ?? true;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: StatusCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '${ev['distance']} • ${ev['title']}',
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${ev['fee']} • $count / ${ev['capacity']} registered',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.slateMuted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                MetricBadge(
                                  label: active ? 'ACTIVE' : 'PAUSED',
                                  variant: active
                                      ? BadgeVariant.success
                                      : BadgeVariant.warning,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _openEditor(ev),
                          ),
                          if (count == 0)
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppTheme.crimsonPrimary,
                              ),
                              onPressed: () => _deleteEvent(
                                ev['id'] as String,
                                ev['distance'] as String? ?? '',
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
