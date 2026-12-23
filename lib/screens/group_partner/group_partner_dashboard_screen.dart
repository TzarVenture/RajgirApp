import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/labeled_dropdown.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../support/support_tickets_screen.dart';
import 'partner_role_modules.dart';
import 'bulk_runner_upload_sheet.dart';
import '../../widgets/profile_photo_card.dart';
import '../../widgets/vendor_compliance_card.dart';
import '../profile/profile_hub_screen.dart';

const _groupRoles = {
  ApiRole.TEAM_CAPTAIN,
  ApiRole.CORPORATE_MANAGER,
  ApiRole.SCHOOL_COORDINATOR,
};
const _partnerRoles = {
  ApiRole.SPONSOR,
  ApiRole.VENDOR,
  ApiRole.TOURISM_PARTNER,
};

bool isGroupOrPartnerRole(ApiRole? role) =>
    _groupRoles.contains(role) || _partnerRoles.contains(role);

/// Dashboard for group managers (GET groups/dashboard) and partners (GET partners/dashboard).
/// Includes single and bulk (CSV / Excel) runner registration.
class GroupPartnerDashboardScreen extends StatefulWidget {
  const GroupPartnerDashboardScreen({super.key});

  @override
  State<GroupPartnerDashboardScreen> createState() =>
      _GroupPartnerDashboardScreenState();
}

class _GroupPartnerDashboardScreenState
    extends State<GroupPartnerDashboardScreen> {
  final _api = ApiClient();
  bool _loading = true;
  String? _error;
  bool _isGroup = false;
  ApiUser? _user;
  Map<String, dynamic>? _data;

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
      _user = user;
      if (_groupRoles.contains(user.role)) {
        _isGroup = true;
        _data = await _api.getGroupDashboard();
      } else if (_partnerRoles.contains(user.role)) {
        _isGroup = false;
        _data = await _api.getPartnerDashboard();
      } else {
        _error =
            'This dashboard is for teams, companies, schools and partners.';
      }
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Could not load your dashboard. Please try again.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Map<String, dynamic> get _profile =>
      (_data?['profile'] as Map?)?.cast<String, dynamic>() ?? {};
  Map<String, dynamic> get _quota =>
      (_data?['quota'] as Map?)?.cast<String, dynamic>() ?? {};
  List<Map<String, dynamic>> get _runners =>
      ((_data?['runners'] as List?) ?? [])
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();

  String get _orgName =>
      (_profile['teamName'] ??
              _profile['companyName'] ??
              _profile['schoolName'] ??
              _profile['brandName'] ??
              _profile['businessName'] ??
              'Your Organization')
          .toString();

  String _roleLabel(String? r) => (r ?? '').replaceAll('_', ' ');

  BadgeVariant _statusVariant(String s) {
    switch (s.toLowerCase()) {
      case 'approved':
      case 'active':
      case 'active_listing':
      case 'stall_allocated':
        return BadgeVariant.success;
      case 'rejected':
        return BadgeVariant.primary;
      default:
        return BadgeVariant.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = (_quota['remaining'] as num?)?.toInt() ?? 0;
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Text(_isGroup ? 'Group Dashboard' : 'Partner Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Help & Support',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: () {
              final roleStr = _data?['role'] as String?;
              ApiRole? parsedRole;
              if (roleStr != null) {
                try {
                  parsedRole = ApiRole.values.firstWhere(
                    (e) => e.name == roleStr,
                  );
                } catch (_) {}
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SupportTicketsScreen(userRole: parsedRole),
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton:
          !_loading &&
              _isGroup &&
              _error == null &&
              remaining > 0 &&
              (_user?.status == AccountStatus.ACTIVE ||
                  _user?.role == ApiRole.TEAM_CAPTAIN)
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              onPressed: _openAddOptions,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text('Add $_memberLabel'),
            )
          : null,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: _error != null
                    ? [
                        StatusCard(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: AppTheme.crimsonPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        CustomButton(
                          text: 'Retry',
                          onPressed: _load,
                          width: double.infinity,
                        ),
                      ]
                    : [
                        _headerCard(),
                        const SizedBox(height: 16),
                        ...(_isGroup ? _groupSection() : _partnerSection()),
                        const SizedBox(height: 18),
                        ProfilePhotoCard(user: _user),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ProfileHubScreen(),
                            ),
                          ),
                          icon: const Icon(
                            Icons.manage_accounts_outlined,
                            size: 18,
                          ),
                          label: const Text(
                            'Password, security & delete account',
                          ),
                        ),
                      ],
              ),
            ),
    );
  }

  Widget _headerCard() {
    final status = (_profile['status'] ?? _data?['accountStatus'] ?? 'pending')
        .toString();
    final identity =
        (_data?['identity'] as Map?)?.cast<String, dynamic>() ?? {};
    return StatusCard(
      backgroundColor: AppTheme.warmHeritage,
      border: Border.all(color: AppTheme.stupaGoldBorder),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _orgName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit Profile',
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: AppTheme.obsidianHeadings,
                ),
                onPressed: _openEditProfile,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Contact: ${identity['fullName'] ?? ''}',
            style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              MetricBadge(
                label: _roleLabel(_data?['role'] as String?),
                variant: BadgeVariant.gold,
              ),
              MetricBadge(
                label: status.toUpperCase(),
                variant: _statusVariant(status),
              ),
              if (_profile['teamJoinCode'] != null)
                MetricBadge(
                  label: 'JOIN CODE ${_profile['teamJoinCode']}',
                  variant: BadgeVariant.neutral,
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _groupSection() {
    final used = (_quota['used'] as num?)?.toInt() ?? 0;
    final max = (_quota['maxRunnerQuota'] as num?)?.toInt() ?? 50;
    final appeal = (_quota['appealStatus'] ?? 'NONE').toString();
    final isPendingOrg =
        _user?.status != AccountStatus.ACTIVE &&
        _user?.role != ApiRole.TEAM_CAPTAIN;
    final p = _profile;
    final planned =
        p['estimatedMembers'] ?? p['estimatedPasses'] ?? p['estimatedStudents'];
    Widget kpi(String label, String value, String sub, {VoidCallback? onTap}) =>
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.slateMuted,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
    final code = p['teamJoinCode']?.toString();
    return [
      Row(
        children: [
          if (code != null)
            kpi(
              'TEAM JOIN CODE',
              code,
              'Tap to copy',
              onTap: () {
                Clipboard.setData(ClipboardData(text: code));
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('Copied $code')));
              },
            )
          else
            kpi('PLANNED', '${planned ?? '-'}', 'Requested at onboarding'),
          const SizedBox(width: 10),
          kpi(
            '${_memberLabel.toUpperCase()}S',
            '$used',
            '${(max - used).clamp(0, max)} slots left',
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          kpi(
            'CITY',
            '${p['city'] ?? 'Rajgir'}',
            code != null ? 'Home club base' : 'Location',
          ),
          const SizedBox(width: 10),
          kpi(
            'QUOTA APPEAL',
            appeal == 'NONE' ? 'Standard ($max)' : appeal,
            '50+ runner requests',
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (isPendingOrg) ...[
        StatusCard(
          backgroundColor: const Color(0xFFFFFBEB),
          border: Border.all(color: const Color(0xFFFDE68A)),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.hourglass_top_rounded, color: AppTheme.stupaGoldDark),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your organization is pending admin approval. You can add runners once your account is approved.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.charcoalBody,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Runner Quota',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: max == 0 ? 0.0 : (used / max).clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              color: AppTheme.crimsonPrimary,
              backgroundColor: AppTheme.borderLight,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            Text(
              '$used of $max runners registered',
              style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
            if (appeal != 'NONE') ...[
              const SizedBox(height: 8),
              MetricBadge(
                label:
                    'APPEAL $appeal${_quota['appealRequestedQuota'] != null ? ' (${_quota['appealRequestedQuota']})' : ''}',
                variant: appeal == 'APPROVED'
                    ? BadgeVariant.success
                    : BadgeVariant.warning,
              ),
            ],
            if (appeal != 'PENDING') ...[
              const SizedBox(height: 12),
              CustomButton(
                text: 'Request Higher Quota',
                variant: ButtonVariant.outline,
                width: double.infinity,
                onPressed: () => _openAppeal(max),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        'Registered Runners (${_runners.length})',
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: AppTheme.obsidianHeadings,
        ),
      ),
      const SizedBox(height: 10),
      if (_runners.isEmpty)
        const StatusCard(
          child: Text(
            'No runners yet. Tap "Add" to register one runner or upload a CSV / Excel file.',
            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
        ),
      for (final r in _runners)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.directions_run_rounded,
                  color: AppTheme.crimsonPrimary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r['fullName'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${r['distance'] ?? ''} · ${r['registrationNumber'] ?? ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      if ((r['email'] ?? '').toString().isNotEmpty)
                        Text(
                          '${r['email']}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      if (r['initialTempPassword'] != null)
                        InkWell(
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(
                                text: '${r['initialTempPassword']}',
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Initial password copied. Share it privately with the runner.',
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.key_rounded,
                                  size: 13,
                                  color: AppTheme.stupaGoldDark,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Initial password: ${r['initialTempPassword']}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.stupaGoldDark,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.copy_rounded,
                                  size: 12,
                                  color: AppTheme.stupaGoldDark,
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (r['passwordChangedAt'] != null)
                        const Text(
                          'Runner has set their own password',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.successGreen,
                          ),
                        ),
                    ],
                  ),
                ),
                if (r['bibNumber'] != null) ...[
                  MetricBadge(
                    label: 'BIB ${r['bibNumber']}',
                    variant: BadgeVariant.success,
                  ),
                  const SizedBox(width: 4),
                ],
                PopupMenuButton<String>(
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: AppTheme.slateMuted,
                  ),
                  onSelected: (action) {
                    if (action == 'edit') _openEditRunner(r);
                    if (action == 'delete') _confirmDeleteRunner(r);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit Runner')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Remove Runner',
                        style: TextStyle(color: AppTheme.errorRed),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _partnerSection() {
    const hidden = {'id', 'userId', 'status'};
    final entries = _profile.entries.where(
      (e) =>
          !hidden.contains(e.key) && e.value != null && '${e.value}'.isNotEmpty,
    );
    String pretty(String k) => k
        .replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m[1]}')
        .replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase());
    String val(dynamic v) {
      if (v is bool) return v ? 'Yes' : 'No';
      final s = '$v';
      return RegExp(r'^\d{4}-\d{2}-\d{2}T').hasMatch(s)
          ? s.substring(0, 10)
          : s;
    }

    return [
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Application Details',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 10),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        pretty(e.key),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        val(e.value),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (_user?.role == ApiRole.SPONSOR) const SponsorPortalSection(),
      if (_user?.role == ApiRole.VENDOR) const VendorPortalSection(),
      if (_user?.role == ApiRole.VENDOR)
        VendorComplianceCard(profile: _profile, onChanged: _load),
      if (_user?.role == ApiRole.TOURISM_PARTNER)
        const TourismPartnerPortalSection(),
    ];
  }

  Future<void> _openAppeal(int currentMax) async {
    final qtyCtrl = TextEditingController(
      text: '${currentMax < 51 ? 100 : currentMax + 50}',
    );
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request Higher Quota'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextField(
                controller: qtyCtrl,
                label: 'Requested total runners',
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  if (n == null || n < 51 || n > 5000 || n <= currentMax) {
                    return 'Enter ${currentMax < 51 ? 51 : currentMax + 1}-5000';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: reasonCtrl,
                label: 'Reason',
                maxLines: 3,
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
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
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => _api.submitQuotaAppeal(
        requestedQuota: int.parse(qtyCtrl.text.trim()),
        reason: reasonCtrl.text.trim(),
      ),
      'Appeal submitted to the organizers.',
    );
  }

  String get _memberLabel => switch (_data?['role']) {
    'CORPORATE_MANAGER' => 'Employee',
    'SCHOOL_COORDINATOR' => 'Student',
    _ => 'Club Runner',
  };
  String get _defaultRelation => switch (_data?['role']) {
    'CORPORATE_MANAGER' => 'Colleague / Family',
    'SCHOOL_COORDINATOR' => 'Parent / Guardian',
    _ => 'Teammate / Family',
  };

  void _openAddOptions() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.person_add_alt_1_rounded,
                color: AppTheme.crimsonPrimary,
              ),
              title: Text('Add $_memberLabel'),
              subtitle: const Text('Fill in one runner at a time'),
              onTap: () {
                Navigator.pop(ctx);
                _openAddRunner();
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.upload_file_rounded,
                color: AppTheme.crimsonPrimary,
              ),
              title: const Text('Upload CSV / Excel'),
              subtitle: const Text(
                'Register many runners from a .csv or .xlsx file',
              ),
              onTap: () {
                Navigator.pop(ctx);
                _openBulkUpload();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _openBulkUpload() async {
    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BulkRunnerUploadSheet(
        memberLabel: _memberLabel,
        defaultRelation: _defaultRelation,
        defaultCity: (_profile['city'] ?? 'Rajgir').toString(),
      ),
    );
    if (added == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Successfully registered $added ${_memberLabel.toLowerCase()}(s) with login accounts!',
        ),
      ),
    );
    _load();
  }

  Future<void> _openAddRunner() async {
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddRunnerSheet(
        defaultCity: (_profile['city'] ?? 'Rajgir').toString(),
        defaultRelation: _defaultRelation,
        memberLabel: _memberLabel,
      ),
    );
    if (payload == null) return;
    await _run(() => _api.addManagedRunner(payload), 'Runner added.');
  }

  Future<void> _openEditRunner(Map<String, dynamic> runner) async {
    final runnerUserId = runner['userId'] as String? ?? '';
    if (runnerUserId.isEmpty) return;
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddRunnerSheet(
        existingRunner: runner,
        defaultRelation: _defaultRelation,
        memberLabel: _memberLabel,
      ),
    );
    if (payload == null) return;
    await _run(
      () => _api.updateManagedRunner(runnerUserId, payload),
      'Runner updated.',
    );
  }

  Future<void> _confirmDeleteRunner(Map<String, dynamic> runner) async {
    final runnerUserId = runner['userId'] as String? ?? '';
    if (runnerUserId.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Runner?'),
        content: Text(
          'Remove ${runner['fullName'] ?? 'this runner'} (${runner['registrationNumber'] ?? ''}) from your roster? This is blocked if a bib or kit has already been issued.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => _api.deleteManagedRunner(runnerUserId),
      'Runner removed from roster.',
    );
  }

  Future<void> _openEditProfile() async {
    final identity =
        (_data?['identity'] as Map?)?.cast<String, dynamic>() ?? {};
    final firstCtrl = TextEditingController(
      text: (identity['firstName'] ?? '').toString(),
    );
    final lastCtrl = TextEditingController(
      text: (identity['lastName'] ?? '').toString(),
    );
    final phoneCtrl = TextEditingController(
      text: (identity['phone'] ?? '').toString(),
    );
    final orgCtrl = TextEditingController(
      text: _orgName == 'Your Organization' ? '' : _orgName,
    );
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_isGroup ? 'Edit Group Profile' : 'Edit Partner Profile'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomTextField(
                  controller: firstCtrl,
                  label: 'Coordinator First Name',
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: lastCtrl,
                  label: 'Coordinator Last Name',
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: phoneCtrl,
                  label: 'Contact Mobile',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: orgCtrl,
                  label: _isGroup
                      ? 'Organization / Team Name'
                      : 'Business / Brand Name',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    if (_isGroup) {
      await _run(
        () => _api.updateGroupProfile({
          'firstName': firstCtrl.text.trim(),
          'lastName': lastCtrl.text.trim(),
          if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
          if (orgCtrl.text.trim().isNotEmpty)
            'organizationName': orgCtrl.text.trim(),
        }),
        'Group profile updated.',
      );
    } else {
      await _run(
        () => _api.updatePartnerProfile({
          'firstName': firstCtrl.text.trim(),
          'lastName': lastCtrl.text.trim(),
          if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
          if (orgCtrl.text.trim().isNotEmpty)
            'businessName': orgCtrl.text.trim(),
        }),
        'Partner profile updated.',
      );
    }
  }

  Future<void> _run(Future<dynamic> Function() action, String success) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
      await _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request failed. Please try again.')),
        );
      }
    }
  }
}

/// Single managed-runner form (POST groups/runners or PATCH groups/runners/:runnerUserId).
/// Add / edit a managed runner (backend AddManagedRunnerDto / UpdateManagedRunnerDto), same fields as the
/// website roster form: the runner gets their own login with the email and initial password set here.
class _AddRunnerSheet extends StatefulWidget {
  final Map<String, dynamic>? existingRunner;
  final String defaultCity;
  final String defaultRelation;
  final String memberLabel;
  const _AddRunnerSheet({
    this.existingRunner,
    this.defaultCity = 'Rajgir',
    this.defaultRelation = 'Teammate / Family',
    this.memberLabel = 'Runner',
  });

  @override
  State<_AddRunnerSheet> createState() => _AddRunnerSheetState();
}

class _AddRunnerSheetState extends State<_AddRunnerSheet> {
  static const _sizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];
  static const _bloods = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _dob = TextEditingController();
  final _bib = TextEditingController();
  final _est = TextEditingController();
  final _emName = TextEditingController();
  final _emRel = TextEditingController();
  final _emPhone = TextEditingController();
  final _medical = TextEditingController();
  final _city = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();
  List<RaceCategory> _categories = RaceCategoryCatalog.current
      .where((c) => !c.isClosed && !c.isSoldOut)
      .toList();
  late String _distance = _categories.isEmpty
      ? RaceCategoryCatalog.current.first.distance
      : _categories.first.distance;
  String _gender = 'Male';
  String _blood = 'O+';
  String _tshirt = 'M';
  bool _showPwd = true;

  bool get _isEditing => widget.existingRunner != null;

  @override
  void initState() {
    super.initState();
    _emRel.text = widget.defaultRelation;
    _city.text = widget.defaultCity;
    _state.text = 'Bihar';
    _pin.text = '803116';
    _loadLiveCategories();
    final r = widget.existingRunner;
    if (r != null) {
      String g(String k) => (r[k] ?? '').toString();
      _first.text = g('firstName');
      _last.text = g('lastName');
      _email.text = g('email');
      _phone.text = g('phone');
      final dobRaw = g('dateOfBirth');
      _dob.text = dobRaw.length >= 10 ? dobRaw.substring(0, 10) : dobRaw;
      _bib.text = g('bibName');
      _est.text = g('estimatedFinishTime');
      _emName.text = g('emergencyName');
      if (g('emergencyRelation').isNotEmpty) {
        _emRel.text = g('emergencyRelation');
      }
      _emPhone.text = g('emergencyPhone');
      _medical.text = g('medicalNotes');
      if (g('city').isNotEmpty) _city.text = g('city');
      if (g('state').isNotEmpty) _state.text = g('state');
      if (g('pincode').isNotEmpty) _pin.text = g('pincode');
      if (g('distance').isNotEmpty) _distance = g('distance');
      if (const ['Male', 'Female', 'Other'].contains(g('gender'))) {
        _gender = g('gender');
      }
      if (_bloods.contains(g('bloodGroup'))) _blood = g('bloodGroup');
      if (_sizes.contains(g('tshirtSize'))) _tshirt = g('tshirtSize');
    } else {
      _password.text = _generatePassword();
    }
  }

  static String _generatePassword() {
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ',
        lower = 'abcdefghijkmnopqrstuvwxyz',
        digits = '23456789',
        symbols = '@#\$!';
    final r = math.Random.secure();
    String pick(String p) => p[r.nextInt(p.length)];
    final chars = [
      pick(upper),
      pick(lower),
      pick(digits),
      pick(symbols),
      pick(upper),
      pick(lower),
      pick(digits),
      pick(lower),
      pick(digits),
      pick(upper),
    ]..shuffle(r);
    return chars.join();
  }

  Future<void> _loadLiveCategories() async {
    try {
      final live = (await ApiClient().getPublicEvents())
          .where((c) => !c.isClosed && !c.isSoldOut && !c.isNotYetOpen)
          .toList();
      if (mounted && live.isNotEmpty) {
        setState(() {
          _categories = live;
          if (!_categories.any((c) => c.distance == _distance)) {
            _distance = _categories.first.distance;
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [
      _first,
      _last,
      _email,
      _phone,
      _password,
      _dob,
      _bib,
      _est,
      _emName,
      _emRel,
      _emPhone,
      _medical,
      _city,
      _state,
      _pin,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;
  String? _mobile(String? v) =>
      RegExp(r'^\d{10}$').hasMatch((v ?? '').trim()) ? null : '10 digits';

  Widget _drop(
    String label,
    String value,
    List<String> items,
    ValueChanged<String> onChanged,
  ) => LabeledDropdown(
    label: label,
    value: value,
    items: items,
    onChanged: (v) => setState(() => onChanged(v)),
  );

  Widget _two(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 10),
      Expanded(child: b),
    ],
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final distances = {
      ..._categories.map((c) => c.distance),
      _distance,
    }.toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEditing
                    ? 'Edit ${widget.memberLabel}'
                    : 'Add ${widget.memberLabel}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _isEditing ? 'Update the runner\'s race and contact details.' : 'They get an individual runner login, bib number and QR pass. Share the email and initial password with them.',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.slateMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              _two(
                CustomTextField(
                  controller: _first,
                  label: 'First Name *',
                  validator: _req,
                ),
                CustomTextField(
                  controller: _last,
                  label: 'Last Name *',
                  validator: _req,
                ),
              ),
              gap,
              if (!_isEditing) ...[
                CustomTextField(
                  controller: _email,
                  label: 'Email (for runner login) *',
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) =>
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch((v ?? '').trim())
                      ? null
                      : 'Enter a valid email',
                ),
                gap,
              ],
              CustomTextField(
                controller: _phone,
                label: 'Mobile (10 digits) *',
                keyboardType: TextInputType.phone,
                maxLength: 10,
                validator: _mobile,
              ),
              gap,
              if (!_isEditing) ...[
                CustomTextField(
                  controller: _password,
                  label: 'Initial Login Password (min 8 chars) *',
                  obscureText: !_showPwd,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _showPwd ? 'Hide' : 'Show',
                        icon: Icon(
                          _showPwd
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                        ),
                        onPressed: () => setState(() => _showPwd = !_showPwd),
                      ),
                      IconButton(
                        tooltip: 'Auto-generate',
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 20),
                        onPressed: () => setState(
                          () => _password.text = _generatePassword(),
                        ),
                      ),
                    ],
                  ),
                  validator: (v) => (v ?? '').trim().length < 8
                      ? 'Minimum 8 characters'
                      : null,
                ),
                gap,
              ],
              _drop(
                'Race Category *',
                _distance,
                distances,
                (v) => _distance = v,
              ),
              gap,
              CustomTextField(
                controller: _dob,
                label: 'Date of Birth *',
                readOnly: true,
                validator: _req,
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate:
                        DateTime.tryParse(_dob.text) ?? DateTime(2000, 1, 1),
                    firstDate: DateTime(1930),
                    lastDate: DateTime.now(),
                  );
                  if (d != null) {
                    _dob.text =
                        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                  }
                },
              ),
              gap,
              _drop('Gender *', _gender, const [
                'Male',
                'Female',
                'Other',
              ], (v) => _gender = v),
              gap,
              CustomTextField(
                controller: _bib,
                label: 'Name on Bib *',
                maxLength: 20,
                validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
              ),
              gap,
              _two(
                _drop('Blood Group *', _blood, _bloods, (v) => _blood = v),
                _drop('T-Shirt Size *', _tshirt, _sizes, (v) => _tshirt = v),
              ),
              gap,
              CustomTextField(
                controller: _est,
                label: 'Expected Finish (H:MM, optional)',
                hint: 'e.g. 2:05',
                validator: (v) {
                  final t = (v ?? '').trim();
                  return t.isEmpty || RegExp(r'^\d{1,2}:[0-5]\d$').hasMatch(t)
                      ? null
                      : 'Use H:MM';
                },
              ),
              gap,
              CustomTextField(
                controller: _emName,
                label: 'Emergency Contact Name *',
                validator: _req,
              ),
              gap,
              _two(
                CustomTextField(
                  controller: _emRel,
                  label: 'Emergency Relation *',
                  validator: _req,
                ),
                CustomTextField(
                  controller: _emPhone,
                  label: 'Emergency Phone *',
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  validator: _mobile,
                ),
              ),
              gap,
              CustomTextField(
                controller: _medical,
                label: 'Medical Notes (optional)',
                hint: 'Allergies, asthma, etc.',
              ),
              gap,
              CustomTextField(
                controller: _city,
                label: 'City *',
                validator: _req,
              ),
              gap,
              _two(
                CustomTextField(
                  controller: _state,
                  label: 'State *',
                  validator: _req,
                ),
                CustomTextField(
                  controller: _pin,
                  label: 'Pincode *',
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  validator: (v) =>
                      RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                      ? null
                      : '6 digits',
                ),
              ),
              const SizedBox(height: 18),
              CustomButton(
                text: _isEditing ? 'Save Changes' : 'Add ${widget.memberLabel}',
                width: double.infinity,
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;
                  String t(TextEditingController c) => c.text.trim();
                  Navigator.pop(context, {
                    'firstName': t(_first),
                    'lastName': t(_last),
                    if (!_isEditing) 'email': t(_email).toLowerCase(),
                    'phone': t(_phone),
                    if (!_isEditing) 'password': t(_password),
                    'categoryDistance': _distance,
                    'dateOfBirth': t(_dob),
                    'gender': _gender,
                    'bloodGroup': _blood,
                    'tshirtSize': _tshirt,
                    'bibName': t(_bib).toUpperCase(),
                    if (t(_est).isNotEmpty) 'estimatedFinishTime': t(_est),
                    'emergencyName': t(_emName),
                    'emergencyRelation': t(_emRel),
                    'emergencyPhone': t(_emPhone),
                    if (t(_medical).isNotEmpty) 'medicalNotes': t(_medical),
                    'city': t(_city),
                    'state': t(_state),
                    'pincode': t(_pin),
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
