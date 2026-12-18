import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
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

const _groupRoles = {ApiRole.TEAM_CAPTAIN, ApiRole.CORPORATE_MANAGER, ApiRole.SCHOOL_COORDINATOR};
const _partnerRoles = {ApiRole.SPONSOR, ApiRole.VENDOR, ApiRole.TOURISM_PARTNER};

bool isGroupOrPartnerRole(ApiRole? role) => _groupRoles.contains(role) || _partnerRoles.contains(role);

/// Dashboard for group managers (GET groups/dashboard) and partners (GET partners/dashboard).
/// Bulk CSV upload and profile editing stay on the website.
class GroupPartnerDashboardScreen extends StatefulWidget {
  const GroupPartnerDashboardScreen({super.key});

  @override
  State<GroupPartnerDashboardScreen> createState() => _GroupPartnerDashboardScreenState();
}

class _GroupPartnerDashboardScreenState extends State<GroupPartnerDashboardScreen> {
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
        _error = 'This dashboard is for teams, companies, schools and partners.';
      }
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Could not load your dashboard. Please try again.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Map<String, dynamic> get _profile => (_data?['profile'] as Map?)?.cast<String, dynamic>() ?? {};
  Map<String, dynamic> get _quota => (_data?['quota'] as Map?)?.cast<String, dynamic>() ?? {};
  List<Map<String, dynamic>> get _runners =>
      ((_data?['runners'] as List?) ?? []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  String get _orgName =>
      (_profile['teamName'] ?? _profile['companyName'] ?? _profile['schoolName'] ?? _profile['brandName'] ??
              _profile['businessName'] ?? 'Your Organization')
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
                  parsedRole = ApiRole.values.firstWhere((e) => e.name == roleStr);
                } catch (_) {}
              }
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => SupportTicketsScreen(userRole: parsedRole)),
              );
            },
          ),
        ],
      ),
      floatingActionButton: !_loading &&
              _isGroup &&
              _error == null &&
              remaining > 0 &&
              (_user?.status == AccountStatus.ACTIVE || _user?.role == ApiRole.TEAM_CAPTAIN)
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              onPressed: _openAddRunner,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add Runner'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: _error != null
                    ? [
                        StatusCard(child: Text(_error!, style: const TextStyle(color: AppTheme.crimsonPrimary))),
                        const SizedBox(height: 12),
                        CustomButton(text: 'Retry', onPressed: _load, width: double.infinity),
                      ]
                    : [_headerCard(), const SizedBox(height: 16), ...(_isGroup ? _groupSection() : _partnerSection())],
              ),
            ),
    );
  }

  Widget _headerCard() {
    final status = (_profile['status'] ?? _data?['accountStatus'] ?? 'pending').toString();
    final identity = (_data?['identity'] as Map?)?.cast<String, dynamic>() ?? {};
    return StatusCard(
      backgroundColor: AppTheme.warmHeritage,
      border: Border.all(color: AppTheme.stupaGoldBorder),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_orgName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings)),
              ),
              IconButton(
                tooltip: 'Edit Profile',
                icon: const Icon(Icons.edit_outlined, size: 20, color: AppTheme.obsidianHeadings),
                onPressed: _openEditProfile,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Contact: ${identity['fullName'] ?? ''}', style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted)),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            MetricBadge(label: _roleLabel(_data?['role'] as String?), variant: BadgeVariant.gold),
            MetricBadge(label: status.toUpperCase(), variant: _statusVariant(status)),
            if (_profile['teamJoinCode'] != null)
              MetricBadge(label: 'JOIN CODE ${_profile['teamJoinCode']}', variant: BadgeVariant.neutral),
          ]),
        ],
      ),
    );
  }

  List<Widget> _groupSection() {
    final used = (_quota['used'] as num?)?.toInt() ?? 0;
    final max = (_quota['maxRunnerQuota'] as num?)?.toInt() ?? 50;
    final appeal = (_quota['appealStatus'] ?? 'NONE').toString();
    final isPendingOrg = _user?.status != AccountStatus.ACTIVE && _user?.role != ApiRole.TEAM_CAPTAIN;
    return [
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
                  style: TextStyle(fontSize: 12.5, color: AppTheme.charcoalBody, height: 1.4),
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
            const Text('Runner Quota', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: max == 0 ? 0.0 : (used / max).clamp(0.0, 1.0).toDouble(),
              minHeight: 8,
              color: AppTheme.crimsonPrimary,
              backgroundColor: AppTheme.borderLight,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            Text('$used of $max runners registered', style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted)),
            if (appeal != 'NONE') ...[
              const SizedBox(height: 8),
              MetricBadge(
                label: 'APPEAL $appeal${_quota['appealRequestedQuota'] != null ? ' (${_quota['appealRequestedQuota']})' : ''}',
                variant: appeal == 'APPROVED' ? BadgeVariant.success : BadgeVariant.warning,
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
      Text('Registered Runners (${_runners.length})',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings)),
      const SizedBox(height: 10),
      if (_runners.isEmpty)
        const StatusCard(
          child: Text('No runners yet. Tap "Add Runner" to register members. Bulk CSV upload is available on the website.',
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted)),
        ),
      for (final r in _runners)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              const Icon(Icons.directions_run_rounded, color: AppTheme.crimsonPrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['fullName'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${r['distance'] ?? ''} · ${r['registrationNumber'] ?? ''}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                ]),
              ),
              if (r['bibNumber'] != null) ...[
                MetricBadge(label: 'BIB ${r['bibNumber']}', variant: BadgeVariant.success),
                const SizedBox(width: 4),
              ],
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 20, color: AppTheme.slateMuted),
                onSelected: (action) {
                  if (action == 'edit') _openEditRunner(r);
                  if (action == 'delete') _confirmDeleteRunner(r);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit Runner')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Remove Runner', style: TextStyle(color: AppTheme.errorRed)),
                  ),
                ],
              ),
            ]),
          ),
        ),
    ];
  }

  List<Widget> _partnerSection() {
    const hidden = {'id', 'userId', 'status'};
    final entries = _profile.entries.where((e) => !hidden.contains(e.key) && e.value != null && '${e.value}'.isNotEmpty);
    String pretty(String k) => k.replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m[1]}').replaceFirstMapped(
        RegExp(r'^.'), (m) => m[0]!.toUpperCase());
    String val(dynamic v) {
      if (v is bool) return v ? 'Yes' : 'No';
      final s = '$v';
      return RegExp(r'^\d{4}-\d{2}-\d{2}T').hasMatch(s) ? s.substring(0, 10) : s;
    }

    return [
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Application Details', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 10),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 2, child: Text(pretty(e.key), style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted))),
                  Expanded(flex: 3, child: Text(val(e.value), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                ]),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (_user?.role == ApiRole.SPONSOR) const SponsorPortalSection(),
      if (_user?.role == ApiRole.VENDOR) const VendorPortalSection(),
      if (_user?.role == ApiRole.TOURISM_PARTNER) const TourismPartnerPortalSection(),
    ];
  }

  Future<void> _openAppeal(int currentMax) async {
    final qtyCtrl = TextEditingController(text: '${currentMax < 51 ? 100 : currentMax + 50}');
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request Higher Quota'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CustomTextField(
              controller: qtyCtrl,
              label: 'Requested total runners',
              keyboardType: TextInputType.number,
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n < 51 || n > 5000 || n <= currentMax) return 'Enter ${currentMax < 51 ? 51 : currentMax + 1}-5000';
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
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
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
    await _run(() => _api.submitQuotaAppeal(
          requestedQuota: int.parse(qtyCtrl.text.trim()),
          reason: reasonCtrl.text.trim(),
        ), 'Appeal submitted to the organizers.');
  }

  Future<void> _openAddRunner() async {
    final payload = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _AddRunnerSheet(),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _AddRunnerSheet(existingRunner: runner),
    );
    if (payload == null) return;
    await _run(() => _api.updateManagedRunner(runnerUserId, payload), 'Runner updated.');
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
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => _api.deleteManagedRunner(runnerUserId), 'Runner removed from roster.');
  }

  Future<void> _openEditProfile() async {
    final identity = (_data?['identity'] as Map?)?.cast<String, dynamic>() ?? {};
    final firstCtrl = TextEditingController(text: (identity['firstName'] ?? '').toString());
    final lastCtrl = TextEditingController(text: (identity['lastName'] ?? '').toString());
    final phoneCtrl = TextEditingController(text: (identity['phone'] ?? '').toString());
    final orgCtrl = TextEditingController(text: _orgName == 'Your Organization' ? '' : _orgName);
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
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                CustomTextField(
                  controller: lastCtrl,
                  label: 'Coordinator Last Name',
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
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
                  label: _isGroup ? 'Organization / Team Name' : 'Business / Brand Name',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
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
          if (orgCtrl.text.trim().isNotEmpty) 'organizationName': orgCtrl.text.trim(),
        }),
        'Group profile updated.',
      );
    } else {
      await _run(
        () => _api.updatePartnerProfile({
          'firstName': firstCtrl.text.trim(),
          'lastName': lastCtrl.text.trim(),
          if (phoneCtrl.text.trim().isNotEmpty) 'phone': phoneCtrl.text.trim(),
          if (orgCtrl.text.trim().isNotEmpty) 'businessName': orgCtrl.text.trim(),
        }),
        'Partner profile updated.',
      );
    }
  }

  Future<void> _run(Future<dynamic> Function() action, String success) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request failed. Please try again.')));
      }
    }
  }
}

/// Single managed-runner form (POST groups/runners or PATCH groups/runners/:runnerUserId).
class _AddRunnerSheet extends StatefulWidget {
  final Map<String, dynamic>? existingRunner;
  const _AddRunnerSheet({this.existingRunner});

  @override
  State<_AddRunnerSheet> createState() => _AddRunnerSheetState();
}

class _AddRunnerSheetState extends State<_AddRunnerSheet> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _dob = TextEditingController();
  final _emName = TextEditingController();
  final _emPhone = TextEditingController();
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  late String _distance = _categories.first.distance;
  String _gender = 'Male';
  String _blood = AppConstants.bloodGroups.first;
  String _tshirt = 'M';

  bool get _isEditing => widget.existingRunner != null;

  @override
  void initState() {
    super.initState();
    _loadLiveCategories();
    final r = widget.existingRunner;
    if (r != null) {
      _first.text = (r['firstName'] ?? '').toString();
      _last.text = (r['lastName'] ?? '').toString();
      _email.text = (r['email'] ?? '').toString();
      _phone.text = (r['phone'] ?? '').toString();
      final dobRaw = (r['dateOfBirth'] ?? '').toString();
      _dob.text = dobRaw.length >= 10 ? dobRaw.substring(0, 10) : dobRaw;
      _emName.text = (r['emergencyName'] ?? '').toString();
      _emPhone.text = (r['emergencyPhone'] ?? '').toString();
      final d = (r['distance'] ?? '').toString();
      if (_categories.any((c) => c.distance == d)) _distance = d;
      final g = (r['gender'] ?? '').toString();
      if (const ['Male', 'Female', 'Other'].contains(g)) _gender = g;
      final b = (r['bloodGroup'] ?? '').toString();
      if (AppConstants.bloodGroups.contains(b)) _blood = b;
      final t = (r['tshirtSize'] ?? '').toString();
      if (AppConstants.tshirtSizes.contains(t)) _tshirt = t;
    }
  }

  Future<void> _loadLiveCategories() async {
    try {
      final live = await ApiClient().getPublicEvents();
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
    for (final c in [_first, _last, _email, _phone, _dob, _emName, _emPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;
  String? _mobile(String? v, {bool optional = false}) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return optional ? null : 'Required';
    return RegExp(r'^\d{10}$').hasMatch(s) ? null : '10 digits';
  }

  Widget _drop(String label, String value, List<String> items, ValueChanged<String> onChanged) =>
      LabeledDropdown(label: label, value: value, items: items, onChanged: (v) => setState(() => onChanged(v)));

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_isEditing ? 'Edit Runner' : 'Add Runner', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            gap,
            Row(children: [
              Expanded(child: CustomTextField(controller: _first, label: 'First Name', validator: _req)),
              const SizedBox(width: 10),
              Expanded(child: CustomTextField(controller: _last, label: 'Last Name', validator: _req)),
            ]),
            gap,
            CustomTextField(controller: _email, label: 'Email (optional)', keyboardType: TextInputType.emailAddress),
            gap,
            CustomTextField(
                controller: _phone,
                label: 'Mobile (optional)',
                keyboardType: TextInputType.phone,
                validator: (v) => _mobile(v, optional: true)),
            gap,
            _drop('Race Category', _distance, _categories.map((c) => c.distance).toList(), (v) => _distance = v),
            gap,
            CustomTextField(
              controller: _dob,
              label: 'Date of Birth',
              readOnly: true,
              validator: _req,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: DateTime(2005, 1, 1),
                  firstDate: DateTime(1930),
                  lastDate: DateTime.now(),
                );
                if (d != null) {
                  _dob.text = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                }
              },
            ),
            gap,
            Row(children: [
              Expanded(child: _drop('Gender', _gender, const ['Male', 'Female', 'Other'], (v) => _gender = v)),
              const SizedBox(width: 10),
              Expanded(child: _drop('Blood', _blood, AppConstants.bloodGroups, (v) => _blood = v)),
              const SizedBox(width: 10),
              Expanded(child: _drop('T-Shirt', _tshirt, AppConstants.tshirtSizes, (v) => _tshirt = v)),
            ]),
            gap,
            CustomTextField(controller: _emName, label: 'Emergency Contact Name', validator: _req),
            gap,
            CustomTextField(
                controller: _emPhone, label: 'Emergency Mobile', keyboardType: TextInputType.phone, validator: _mobile),
            const SizedBox(height: 18),
            CustomButton(
              text: _isEditing ? 'Save Changes' : 'Add Runner',
              width: double.infinity,
              onPressed: () {
                if (!_formKey.currentState!.validate()) return;
                Navigator.pop(context, {
                  'firstName': _first.text.trim(),
                  'lastName': _last.text.trim(),
                  if (!_isEditing && _email.text.trim().isNotEmpty) 'email': _email.text.trim().toLowerCase(),
                  if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
                  'categoryDistance': _distance,
                  'dateOfBirth': _dob.text.trim(),
                  'gender': _gender,
                  'bloodGroup': _blood,
                  'tshirtSize': _tshirt,
                  'emergencyName': _emName.text.trim(),
                  'emergencyPhone': _emPhone.text.trim(),
                });
              },
            ),
          ]),
        ),
      ),
    );
  }
}
