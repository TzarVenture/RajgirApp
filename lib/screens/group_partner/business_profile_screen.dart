import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart';
import '../../core/utils/vendors.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/profile_photo_card.dart';
import '../../widgets/role_end_drawer.dart';
import '../../widgets/ui.dart';
import '../auth/login_screen.dart';
import 'portal_parts.dart' show rowsOf;
import 'tourism_partner_section.dart' show AmenityPicker;

class _BizField {
  final String key;
  final String from;
  final String label;
  final int max;
  final int lines;
  final String? hint;
  final bool keep;
  const _BizField(
    this.key,
    this.label,
    this.max, {
    String? from,
    this.lines = 1,
    this.hint,
    this.keep = false,
  }) : from = from ?? key;
}

const _bizFieldsByRole = <String, List<_BizField>>{
  'TEAM_CAPTAIN': [
    _BizField(
      'organizationName',
      'Team or running club name',
      128,
      from: 'teamName',
      keep: true,
    ),
    _BizField('city', 'City', 64, keep: true),
    _BizField('notes', 'Team notes', 1000, lines: 3),
  ],
  'CORPORATE_MANAGER': [
    _BizField(
      'organizationName',
      'Company name',
      128,
      from: 'companyName',
      keep: true,
    ),
    _BizField('gstin', 'GSTIN', 32, hint: 'Needed for a GST invoice.'),
    _BizField('billingAddress', 'Billing address', 500, lines: 3),
    _BizField('notes', 'CSR focus', 128, from: 'csrFocus'),
  ],
  'SCHOOL_COORDINATOR': [
    _BizField(
      'organizationName',
      'School or college name',
      128,
      from: 'schoolName',
      keep: true,
    ),
    _BizField('city', 'City', 64, keep: true),
    _BizField('teacherInCharge', 'Teacher in charge', 128, keep: true),
    _BizField('teacherDesignation', 'Teacher designation', 64, keep: true),
  ],
  'SPONSOR': [
    _BizField(
      'businessName',
      'Brand name',
      128,
      from: 'brandName',
      keep: true,
    ),
    _BizField(
      'brandWebsite',
      'Brand website',
      255,
      hint: 'Such as https://yourbrand.com',
    ),
  ],
  'VENDOR': [
    _BizField(
      'businessName',
      'Business / Property Name *',
      128,
      keep: true,
    ),
  ],
  'TOURISM_PARTNER': [
    _BizField(
      'businessName',
      'Business / Property Name *',
      128,
      keep: true,
    ),
    _BizField('location', 'Location or address', 128, keep: true),
    _BizField('distanceFromStartLine', 'Distance from the start line', 32),
    _BizField('inventoryCapacity', 'Room or fleet capacity', 64, keep: true),
    _BizField('discountOffering', 'Offer for registered runners', 128, lines: 2),
  ],
};

/// Website-aligned Business Profile & Account Settings screen for partners
/// (Vendor, Sponsor, Tourism Partner) and group coordinators (Team, Corporate, School).
class BusinessProfileScreen extends StatefulWidget {
  final ApiRole role;
  const BusinessProfileScreen({super.key, required this.role});

  static bool supports(ApiRole? role) =>
      role != null && _bizFieldsByRole.containsKey(role.name);

  @override
  State<BusinessProfileScreen> createState() => _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends State<BusinessProfileScreen> {
  final _profileForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();

  bool _loading = true;
  String? _loadError;
  ApiUser? _user;
  Json _identity = const {};
  Json _profile = const {};

  final _ctrl = <String, TextEditingController>{};
  String _category = '';
  String _size = '';
  bool _power = false;
  bool _savingProfile = false;
  String? _profileError;

  // Tourism Partner verification, map location & amenities.
  Json _tourismDetails = const {};
  String _docType = partnerDocTypes.keys.first;
  bool _tourismBusy = false;
  final Set<String> _amenities = {};
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  String? _locationError;

  final _currPwd = TextEditingController();
  final _newPwd = TextEditingController();
  final _confirmPwd = TextEditingController();
  bool _showCurrPwd = false;
  bool _showNewPwd = false;
  bool _showConfirmPwd = false;
  bool _savingPwd = false;
  String? _pwdError;

  List<_BizField> get _fields =>
      _bizFieldsByRole[widget.role.name] ?? const [];
  bool get _vendor => widget.role == ApiRole.VENDOR;
  bool get _sponsor => widget.role == ApiRole.SPONSOR;
  bool get _tourism => widget.role == ApiRole.TOURISM_PARTNER;
  bool get _isGroup => const {
    ApiRole.TEAM_CAPTAIN,
    ApiRole.CORPORATE_MANAGER,
    ApiRole.SCHOOL_COORDINATOR,
  }.contains(widget.role);

  String get _navTitle => switch (widget.role) {
    ApiRole.TEAM_CAPTAIN => 'Club profile',
    ApiRole.CORPORATE_MANAGER => 'Company profile',
    ApiRole.SCHOOL_COORDINATOR => 'School profile',
    ApiRole.SPONSOR => 'Brand profile',
    ApiRole.VENDOR => 'Business profile',
    ApiRole.TOURISM_PARTNER => 'Partner profile',
    _ => 'Profile and account',
  };

  String get _pageHeading => switch (widget.role) {
    ApiRole.TEAM_CAPTAIN => 'Club Profile & Account Settings',
    ApiRole.CORPORATE_MANAGER => 'Company Profile & Account Settings',
    ApiRole.SCHOOL_COORDINATOR => 'School Profile & Account Settings',
    ApiRole.SPONSOR => 'Brand Profile & Account Settings',
    ApiRole.VENDOR => 'Business Profile & Account Settings',
    ApiRole.TOURISM_PARTNER => 'Partner Profile & Account Settings',
    _ => 'Profile & Account Settings',
  };

  String get _pageSubtitle => switch (widget.role) {
    ApiRole.VENDOR =>
      'Update your business name, FSSAI license, utility requirements, contact phone, and password.',
    ApiRole.TOURISM_PARTNER =>
      'Get verified, set your map location and amenities, and update your property details, runner discount, contact phone and password.',
    _ =>
      'Update your contact details, organisation profile, and account password.',
  };

  bool get _proposalLocked => _profile['status'] == 'approved';
  bool get _stallLocked =>
      _was(_profile, 'stallNumber').isNotEmpty ||
      _profile['status'] == 'stall_allocated';
  bool get _food => isFoodVendor(_category, _size);

  static String _was(Json map, String key) => '${map[key] ?? ''}'.trim();
  String _now(String key) => _ctrl[key]?.text.trim() ?? '';

  @override
  void initState() {
    super.initState();
    _user = AuthProvider().currentUser;
    _initControllers();
    _load();
  }

  void _initControllers() {
    for (final k in ['firstName', 'lastName', 'phone']) {
      _ctrl[k] = TextEditingController();
    }
    for (final f in _fields) {
      _ctrl[f.key] = TextEditingController();
    }
    for (final k in ['proposalDeliverables', 'categoryOther', 'fssaiNumber']) {
      _ctrl[k] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _currPwd.dispose();
    _newPwd.dispose();
    _confirmPwd.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final user = await ApiClient().getMe();
      final data = _isGroup
          ? await ApiClient().getGroupDashboard()
          : await ApiClient().getPartnerDashboard();
      Json tourismDetails = const {};
      if (_tourism) {
        try {
          tourismDetails = await ApiClient().getTourismPartnerDetails();
        } catch (_) {}
      }
      if (!mounted) return;
      final identity =
          (data['identity'] as Map?)?.cast<String, dynamic>() ?? const {};
      final profile =
          (data['profile'] as Map?)?.cast<String, dynamic>() ?? const {};
      _applyData(user, identity, profile);
      if (_tourism) {
        _tourismDetails = tourismDetails;
        _amenities
          ..clear()
          ..addAll(
            ((tourismDetails['amenities'] as List?) ?? const []).map(
              (a) => '$a',
            ),
          );
        _latCtrl.text = tourismDetails['latitude'] is num
            ? '${tourismDetails['latitude']}'
            : '';
        _lngCtrl.text = tourismDetails['longitude'] is num
            ? '${tourismDetails['longitude']}'
            : '';
      }
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = errorText(e);
      });
    }
  }

  Future<void> _uploadTourismDoc() async {
    if (_tourismBusy) return;
    final verification =
        (_tourismDetails['verification'] as Map?)?.cast<String, dynamic>() ??
        const {};
    final verified = verification['state'] == 'VERIFIED';
    if (verified) {
      final ok = await confirmDialog(
        context,
        title: 'Add a new document?',
        message:
            'The organisers check you again, and guests do not see the verified mark until they finish.',
        confirm: 'Continue',
      );
      if (!ok || !mounted) return;
    }
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    final file = picked?.files.singleOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null || !mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      showSnack(context, 'File must be 5 MB or smaller.', error: true);
      return;
    }
    setState(() => _tourismBusy = true);
    final ok = await runWithSnack(
      context,
      () => ApiClient().uploadTourismPartnerDocument(_docType, bytes, file.name),
      success: 'Document uploaded.',
    );
    if (mounted) setState(() => _tourismBusy = false);
    if (ok && mounted) await _load();
  }

  Future<void> _removeTourismDoc(String id) async {
    if (_tourismBusy) return;
    setState(() => _tourismBusy = true);
    final ok = await runWithSnack(
      context,
      () => ApiClient().deleteTourismPartnerDocument(id),
      success: 'Document removed.',
    );
    if (mounted) setState(() => _tourismBusy = false);
    if (ok && mounted) await _load();
  }

  Future<void> _requestVerification() async {
    if (_tourismBusy) return;
    setState(() => _tourismBusy = true);
    final ok = await runWithSnack(
      context,
      ApiClient().requestTourismPartnerVerification,
      success: 'Verification request sent to the organisers.',
    );
    if (mounted) setState(() => _tourismBusy = false);
    if (ok && mounted) await _load();
  }

  Future<void> _saveTourismLocation() async {
    if (_tourismBusy) return;
    final latText = _latCtrl.text.trim();
    final lngText = _lngCtrl.text.trim();
    double? lat;
    double? lng;
    if (latText.isNotEmpty || lngText.isNotEmpty) {
      lat = double.tryParse(latText);
      lng = double.tryParse(lngText);
      if (lat == null ||
          lng == null ||
          lat.abs() > 90 ||
          lng.abs() > 180) {
        setState(
          () => _locationError =
              'Enter valid decimal coordinates (e.g. 25.0302 and 85.4207).',
        );
        return;
      }
    }
    setState(() {
      _locationError = null;
      _tourismBusy = true;
    });
    final ok = await runWithSnack(
      context,
      () => ApiClient().updateTourismPartnerDetails({
        'amenities': _amenities.toList(),
        'latitude': lat,
        'longitude': lng,
      }),
      success: 'Location and amenities saved.',
    );
    if (mounted) setState(() => _tourismBusy = false);
    if (ok && mounted) await _load();
  }

  Widget _tourismVerificationCard() {
    final v =
        (_tourismDetails['verification'] as Map?)?.cast<String, dynamic>() ??
        const {};
    final state = '${v['state'] ?? 'NOT_REQUESTED'}';
    final verified = state == 'VERIFIED';
    final docs = rowsOf(v['documents']);
    final (badgeLabel, badgeColor) = switch (state) {
      'VERIFIED' => ('Verified business', AppTheme.successGreen),
      'REQUESTED' => ('In review', AppTheme.warningOrange),
      'NEEDS_CHANGES' => ('Needs changes', AppTheme.errorRed),
      _ => ('Not verified yet', AppTheme.slateMuted),
    };

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.verified_outlined,
                size: 20,
                color: verified
                    ? AppTheme.successGreen
                    : AppTheme.crimsonPrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Get verified for faster approval',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(badgeLabel, color: badgeColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Upload your business documents (GST certificate, trade licence, hotel registration, owner ID). The organisers check them privately; once verified, guests see a "Verified business" badge on your listings.',
            style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
          ),
          if (state == 'NEEDS_CHANGES' && '${v['note'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Organiser note: ${v['note']}',
              style: TextStyle(fontSize: 12.5, color: AppTheme.errorRed),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Your documents',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          if (docs.isEmpty)
            Text(
              'No documents yet.',
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            )
          else
            for (final d in docs)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    const Icon(Icons.description_outlined, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        partnerDocTypes[d['docType']] ?? '${d['docType']}',
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    ),
                    if (!verified)
                      TextButton(
                        onPressed: _tourismBusy
                            ? null
                            : () => _removeTourismDoc('${d['id']}'),
                        child: const Text('Remove'),
                      ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _docType,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Document type',
              isDense: true,
            ),
            items: [
              for (final e in partnerDocTypes.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: _tourismBusy
                ? null
                : (v) => setState(() => _docType = v ?? _docType),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (docs.length < 10)
                FilledButton.icon(
                  onPressed: _tourismBusy ? null : _uploadTourismDoc,
                  icon: const Icon(Icons.upload_file_outlined, size: 18),
                  label: const Text('Upload (PDF/JPG/PNG)'),
                ),
              OutlinedButton.icon(
                onPressed: _tourismBusy ||
                        docs.isEmpty ||
                        (state != 'NOT_REQUESTED' && state != 'NEEDS_CHANGES')
                    ? null
                    : _requestVerification,
                icon: const Icon(Icons.send_outlined, size: 17),
                label: const Text('Ask the organisers to verify'),
              ),
            ],
          ),
          if (docs.isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Upload at least one document first.',
              style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _tourismLocationCard() => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 20,
              color: AppTheme.crimsonPrimary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Map location and amenities',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Your pin puts you on the Tourism page map and shows guests your distance from the start line. In Google Maps, right-click your property and copy the coordinates.',
          style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _latCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Latitude',
                  hintText: '25.0302',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _lngCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Longitude',
                  hintText: '85.4207',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Property amenities',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Guests filter on these. Room-specific facilities can also be set on each package.',
          style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 8),
        AmenityPicker(
          selected: _amenities,
          onChanged: () => setState(() {}),
        ),
        if (_locationError != null) ...[
          const SizedBox(height: 8),
          Text(
            _locationError!,
            style: TextStyle(color: AppTheme.errorRed, fontSize: 13),
          ),
        ],
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _tourismBusy ? null : _saveTourismLocation,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: Text(
              _tourismBusy ? 'Saving...' : 'Save location and amenities',
            ),
          ),
        ),
      ],
    ),
  );

  void _applyData(ApiUser user, Json identity, Json profile) {
    _user = user;
    _identity = identity;
    _profile = profile;
    _ctrl['firstName']?.text = _was(identity, 'firstName').isNotEmpty
        ? _was(identity, 'firstName')
        : user.firstName;
    _ctrl['lastName']?.text = _was(identity, 'lastName').isNotEmpty
        ? _was(identity, 'lastName')
        : user.lastName;
    _ctrl['phone']?.text = _was(identity, 'phone').isNotEmpty
        ? _was(identity, 'phone')
        : (user.phone ?? '');
    for (final f in _fields) {
      _ctrl[f.key]?.text = _was(profile, f.from);
    }
    for (final k in ['proposalDeliverables', 'categoryOther', 'fssaiNumber']) {
      _ctrl[k]?.text = _was(profile, k);
    }
    _category = _was(profile, 'stallCategory');
    _size = _was(profile, 'stallSize');
    _power = profile['electricPowerRequired'] == true;
  }

  Future<void> _refreshUser() async {
    try {
      final fresh = await ApiClient().getMe();
      if (mounted) setState(() => _user = fresh);
    } catch (_) {}
  }

  Json _buildProfileBody() {
    final body = <String, dynamic>{
      'firstName': _now('firstName'),
      'lastName': _now('lastName'),
    };
    void addIfChanged(String key, String was) {
      if (_now(key) != was) body[key] = _now(key);
    }

    final phone = _now('phone');
    if (phone.isNotEmpty && phone != _was(_identity, 'phone')) {
      body['phone'] = phone;
    }
    for (final f in _fields) {
      addIfChanged(f.key, _was(_profile, f.from));
    }
    if (_sponsor && !_proposalLocked) {
      addIfChanged(
        'proposalDeliverables',
        _was(_profile, 'proposalDeliverables'),
      );
    }
    if (_vendor) {
      if (!_stallLocked) {
        if (_category != _was(_profile, 'stallCategory')) {
          body['stallCategory'] = _category;
        }
        if (_size != _was(_profile, 'stallSize')) {
          body['stallSize'] = _size;
        }
      }
      if (_category == otherVendorCategory) {
        addIfChanged('categoryOther', _was(_profile, 'categoryOther'));
      }
      addIfChanged('fssaiNumber', _was(_profile, 'fssaiNumber'));
      if (_power != (_profile['electricPowerRequired'] == true)) {
        body['electricPowerRequired'] = _power;
      }
    }
    return body;
  }

  Future<void> _saveProfile() async {
    if (!_profileForm.currentState!.validate()) {
      setState(() => _profileError = 'Please check the highlighted fields.');
      return;
    }
    setState(() {
      _savingProfile = true;
      _profileError = null;
    });
    try {
      final body = _buildProfileBody();
      if (_isGroup) {
        await ApiClient().updateGroupProfile(body);
      } else {
        await ApiClient().updatePartnerProfile(body);
      }
      if (!mounted) return;
      showSnack(context, '$_navTitle saved.');
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _profileError = errorText(e));
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _updatePassword() async {
    if (!_passwordForm.currentState!.validate()) return;
    setState(() {
      _savingPwd = true;
      _pwdError = null;
    });
    try {
      await ApiClient().changePassword(
        currentPassword: _currPwd.text,
        newPassword: _newPwd.text,
      );
      if (!mounted) return;
      _currPwd.clear();
      _newPwd.clear();
      _confirmPwd.clear();
      showSnack(
        context,
        'Password updated. Other devices have been signed out.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _pwdError = errorText(e));
    } finally {
      if (mounted) setState(() => _savingPwd = false);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Delete Organization Account?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Permanently deletes your login account and profile. This action cannot be undone.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmCtrl,
                decoration: const InputDecoration(
                  labelText: 'Type DELETE to confirm',
                ),
                onChanged: (_) => setDialog(() {}),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.errorRed,
              ),
              onPressed: confirmCtrl.text.trim().toUpperCase() == 'DELETE'
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Delete Account'),
            ),
          ],
        ),
      ),
    );
    confirmCtrl.dispose();
    if (ok != true || !mounted) return;
    try {
      await ApiClient().deleteAccount();
      if (!mounted) return;
      showSnack(context, 'Your account has been deleted.');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Widget _card({required Widget child, Color? bg, Color? borderColor}) =>
      Container(
        decoration: BoxDecoration(
          color: bg ?? AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor ?? AppTheme.borderLight),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      );

  Widget _textField(
    String key,
    String label,
    int max, {
    String was = '',
    bool keep = false,
    int lines = 1,
    String? hint,
    bool readOnly = false,
    bool digits = false,
    String? Function(String value)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: _ctrl[key],
      readOnly: readOnly,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 3,
      keyboardType: digits
          ? TextInputType.number
          : lines > 1
          ? TextInputType.multiline
          : null,
      inputFormatters: [
        if (digits) ...[
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(max),
        ],
      ],
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        helperMaxLines: 3,
        errorMaxLines: 3,
        filled: readOnly,
        fillColor: readOnly ? AppTheme.inputFill : null,
      ),
      validator: (v) {
        final value = (v ?? '').trim();
        final problem = check?.call(value);
        if (problem != null) return problem;
        if (value == was) return null;
        if (keep && value.isEmpty) return 'This cannot be empty';
        return value.length > max ? 'Use at most $max characters' : null;
      },
    ),
  );

  Widget _dropdown(
    String label,
    String value,
    List<(String, String)> options,
    ValueChanged<String> onChanged, {
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: DropdownButtonFormField<String>(
      initialValue: value.isEmpty ? null : value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        helperMaxLines: 3,
        filled: _stallLocked,
        fillColor: _stallLocked ? AppTheme.inputFill : null,
      ),
      items: [
        if (value.isNotEmpty && !options.any((o) => o.$1 == value))
          DropdownMenuItem(
            value: value,
            child: Text(value, overflow: TextOverflow.ellipsis),
          ),
        for (final (v, l) in options)
          DropdownMenuItem(
            value: v,
            child: Text(l, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _stallLocked
          ? null
          : (v) => setState(() => onChanged(v ?? value)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      endDrawer: RoleEndDrawer(role: widget.role, activeSection: 'profile'),
      appBar: AppBar(
        title: Text(_navTitle),
        actions: const [RoleDrawerButton()],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_loadError!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              color: AppTheme.crimsonPrimary,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.crimsonSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Settings & Identity',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.crimsonPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _pageHeading,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _pageSubtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_tourism) ...[
                    _tourismVerificationCard(),
                    const SizedBox(height: 16),
                    _tourismLocationCard(),
                    const SizedBox(height: 16),
                  ],
                  // 1. Profile Photo
                  ProfilePhotoCard(
                    user: _user,
                    onChanged: (_) => _refreshUser(),
                  ),
                  const SizedBox(height: 16),
                  // 2. Partner & Contact Profile
                  _card(
                    child: Form(
                      key: _profileForm,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.person_outline_rounded,
                                size: 20,
                                color: AppTheme.crimsonPrimary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _isGroup
                                      ? 'Coordinator & Organisation Profile'
                                      : 'Partner & Contact Profile',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _textField(
                            'firstName',
                            'Contact First Name *',
                            64,
                            was: _was(_identity, 'firstName'),
                            check: (v) => v.isEmpty ? 'Fill this in' : null,
                          ),
                          _textField(
                            'lastName',
                            'Contact Last Name *',
                            64,
                            was: _was(_identity, 'lastName'),
                            check: (v) => v.isEmpty ? 'Fill this in' : null,
                          ),
                          _textField(
                            'phone',
                            'Contact Mobile',
                            10,
                            was: _was(_identity, 'phone'),
                            digits: true,
                            check: (v) {
                              final had = _was(_identity, 'phone');
                              if (v.isEmpty) {
                                return had.isEmpty
                                    ? null
                                    : 'Enter a 10-digit mobile number';
                              }
                              return v == had || RegExp(r'^\d{10}$').hasMatch(v)
                                  ? null
                                  : 'Enter a 10-digit mobile number';
                            },
                          ),
                          for (final f in _fields)
                            _textField(
                              f.key,
                              f.label,
                              f.max,
                              was: _was(_profile, f.from),
                              keep: f.keep,
                              lines: f.lines,
                              hint: f.hint,
                              check: f.key == 'brandWebsite'
                                  ? (v) {
                                      final u = Uri.tryParse(v);
                                      return v.isEmpty ||
                                              v ==
                                                  _was(
                                                    _profile,
                                                    'brandWebsite',
                                                  ) ||
                                              (u != null &&
                                                  u.scheme.startsWith('http') &&
                                                  u.host.isNotEmpty)
                                          ? null
                                          : 'Enter a full link starting with https://';
                                    }
                                  : null,
                            ),
                          if (_sponsor)
                            _textField(
                              'proposalDeliverables',
                              _proposalLocked
                                  ? 'Approved proposal'
                                  : 'What you would like to deliver',
                              1000,
                              was: _was(_profile, 'proposalDeliverables'),
                              lines: 4,
                              readOnly: _proposalLocked,
                              hint: _proposalLocked
                                  ? 'Locked after approval. Contact the partnerships desk to change the agreed deliverables.'
                                  : 'The organisers review this with your application.',
                            ),
                          if (_vendor) ...[
                            _dropdown(
                              'Stall Category',
                              _category,
                              vendorCategories,
                              (v) => _category = v,
                              hint: _stallLocked
                                  ? 'Locked: your stall is allocated. Contact the expo desk to change it.'
                                  : null,
                            ),
                            if (_category == otherVendorCategory)
                              _textField(
                                'categoryOther',
                                'What you sell',
                                64,
                                was: _was(_profile, 'categoryOther'),
                                check: (v) => v.isEmpty
                                    ? 'Tell us what you will sell'
                                    : null,
                              ),
                            _dropdown(
                              'Stall Size',
                              _size,
                              vendorStallSizes,
                              (v) => _size = v,
                              hint: _stallLocked
                                  ? 'Locked: your stall is allocated. Contact the expo desk to change it.'
                                  : null,
                            ),
                            _textField(
                              'fssaiNumber',
                              _food
                                  ? 'FSSAI Number (required) *'
                                  : 'FSSAI Number (if you sell food)',
                              14,
                              was: _was(_profile, 'fssaiNumber'),
                              digits: true,
                              hint:
                                  '14 digits. Changing it asks the expo team to re-verify you.',
                              check: (v) {
                                if (v.isEmpty) {
                                  return _food
                                      ? 'Food and drink vendors need this number'
                                      : null;
                                }
                                return v == _was(_profile, 'fssaiNumber') ||
                                        RegExp(r'^\d{14}$').hasMatch(v)
                                    ? null
                                    : 'An FSSAI number has exactly 14 digits';
                              },
                            ),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: _power,
                              activeColor: AppTheme.crimsonPrimary,
                              onChanged: (v) =>
                                  setState(() => _power = v ?? false),
                              title: const Text(
                                'Electrical Power Connection Required at Expo Stall',
                                style: TextStyle(fontSize: 13.5),
                              ),
                            ),
                          ],
                          if (_profileError != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                _profileError!,
                                style: TextStyle(
                                  color: AppTheme.errorRed,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: _savingProfile ? null : _saveProfile,
                              icon: _savingProfile
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_outlined, size: 18),
                              label: Text(
                                _savingProfile ? 'Saving...' : 'Save Profile',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 3. Account Security & Password
                  _card(
                    child: Form(
                      key: _passwordForm,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 20,
                                color: AppTheme.crimsonPrimary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Account Security & Password',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Signed in as ${_user?.email ?? ''}. Update your password anytime.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _currPwd,
                            obscureText: !_showCurrPwd,
                            decoration: InputDecoration(
                              labelText: 'Current Password *',
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _showCurrPwd
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () => setState(
                                  () => _showCurrPwd = !_showCurrPwd,
                                ),
                              ),
                            ),
                            validator: (v) =>
                                (v ?? '').isEmpty ? 'Enter your current password' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _newPwd,
                            obscureText: !_showNewPwd,
                            decoration: InputDecoration(
                              labelText: 'New Password *',
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _showNewPwd
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () =>
                                    setState(() => _showNewPwd = !_showNewPwd),
                              ),
                            ),
                            validator: (v) => (v ?? '').length < 8
                                ? 'Use at least 8 characters'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _confirmPwd,
                            obscureText: !_showConfirmPwd,
                            decoration: InputDecoration(
                              labelText: 'Confirm New Password *',
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _showConfirmPwd
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                                onPressed: () => setState(
                                  () => _showConfirmPwd = !_showConfirmPwd,
                                ),
                              ),
                            ),
                            validator: (v) => v != _newPwd.text
                                ? 'Passwords do not match'
                                : null,
                          ),
                          if (_pwdError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                _pwdError!,
                                style: TextStyle(
                                  color: AppTheme.errorRed,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: _savingPwd ? null : _updatePassword,
                              icon: _savingPwd
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.key_rounded, size: 18),
                              label: Text(
                                _savingPwd ? 'Updating...' : 'Update Password',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 4. Delete Organization Account
                  _card(
                    bg: AppTheme.errorRed.withValues(alpha: 0.06),
                    borderColor: AppTheme.errorRed.withValues(alpha: 0.28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 20,
                              color: AppTheme.errorRed,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Delete Organization Account',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.errorRed,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Permanently deletes your login account and profile. This action cannot be undone.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.errorRed.withValues(alpha: 0.85),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.errorRed,
                            ),
                            onPressed: _confirmDeleteAccount,
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Delete Account'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
                ],
              ),
            ),
    );
  }
}
