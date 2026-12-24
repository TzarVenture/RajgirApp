import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show Json;
import '../../core/utils/vendors.dart';
import '../../widgets/ui.dart';

class _Field {
  final String key;

  /// Where the current value is in the profile, when it differs from [key].
  final String from;
  final String label;
  final int max;
  final int lines;
  final String? hint;

  /// The server ignores an empty value here, so it cannot be cleared.
  final bool keep;
  const _Field(
    this.key,
    this.label,
    this.max, {
    String? from,
    this.lines = 1,
    this.hint,
    this.keep = false,
  }) : from = from ?? key;
}

const _roleFields = {
  'TEAM_CAPTAIN': [
    _Field(
      'organizationName',
      'Team or running club name',
      128,
      from: 'teamName',
      keep: true,
    ),
    _Field('city', 'City', 64, keep: true),
    _Field('notes', 'Team notes', 1000, lines: 3),
  ],
  'CORPORATE_MANAGER': [
    _Field(
      'organizationName',
      'Company name',
      128,
      from: 'companyName',
      keep: true,
    ),
    _Field('gstin', 'GSTIN', 32, hint: 'Needed for a GST invoice.'),
    _Field('billingAddress', 'Billing address', 500, lines: 3),
    // The server saves a company's `notes` as its CSR focus (128 characters).
    _Field('notes', 'CSR focus', 128, from: 'csrFocus'),
  ],
  'SCHOOL_COORDINATOR': [
    _Field(
      'organizationName',
      'School or college name',
      128,
      from: 'schoolName',
      keep: true,
    ),
    _Field('city', 'City', 64, keep: true),
    _Field('teacherInCharge', 'Teacher in charge', 128, keep: true),
    _Field('teacherDesignation', 'Teacher designation', 64, keep: true),
  ],
  'SPONSOR': [
    _Field('businessName', 'Brand name', 128, from: 'brandName', keep: true),
    _Field(
      'brandWebsite',
      'Brand website',
      255,
      hint: 'Such as https://yourbrand.com',
    ),
  ],
  'VENDOR': [_Field('businessName', 'Business name', 128, keep: true)],
  'TOURISM_PARTNER': [
    _Field('businessName', 'Business or property name', 128, keep: true),
    _Field('location', 'Location or address', 128, keep: true),
    _Field('distanceFromStartLine', 'Distance from the start line', 32),
    _Field('inventoryCapacity', 'Room or fleet capacity', 64, keep: true),
    _Field('discountOffering', 'Offer for registered runners', 128, lines: 2),
  ],
};

/// Edits the contact person and the organisation of a group manager or partner. Only what was
/// changed is sent, so older values that no longer fit the rules never block another change.
/// Pops `true` when saved.
class PortalProfileScreen extends StatefulWidget {
  final String role;
  final Json identity;
  final Json profile;
  const PortalProfileScreen({
    super.key,
    required this.role,
    required this.identity,
    required this.profile,
  });

  @override
  State<PortalProfileScreen> createState() => _PortalProfileScreenState();
}

class _PortalProfileScreenState extends State<PortalProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final List<_Field> _fields = _roleFields[widget.role] ?? const [];
  late final _ctrl = <String, TextEditingController>{
    for (final k in ['firstName', 'lastName', 'phone'])
      k: TextEditingController(text: _was(widget.identity, k)),
    for (final f in _fields)
      f.key: TextEditingController(text: _was(widget.profile, f.from)),
    for (final k in ['proposalDeliverables', 'categoryOther', 'fssaiNumber'])
      k: TextEditingController(text: _was(widget.profile, k)),
  };
  late String _category = _was(widget.profile, 'stallCategory');
  late String _size = _was(widget.profile, 'stallSize');
  late bool _power = widget.profile['electricPowerRequired'] == true;
  bool _saving = false;
  String? _error;

  bool get _vendor => widget.role == 'VENDOR';
  bool get _sponsor => widget.role == 'SPONSOR';
  bool get _isGroup => _fields.any((f) => f.key == 'organizationName');
  bool get _proposalLocked => widget.profile['status'] == 'approved';
  bool get _stallLocked =>
      _was(widget.profile, 'stallNumber').isNotEmpty ||
      widget.profile['status'] == 'stall_allocated';
  bool get _food => isFoodVendor(_category, _size);

  static String _was(Json map, String key) => '${map[key] ?? ''}'.trim();
  String _now(String key) => _ctrl[key]!.text.trim();

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// The body for PATCH groups/profile or partners/profile.
  Json _body() {
    final body = <String, dynamic>{
      'firstName': _now('firstName'),
      'lastName': _now('lastName'),
    };
    void add(String key, String was) {
      if (_now(key) != was) body[key] = _now(key);
    }

    final phone = _now('phone');
    if (phone.isNotEmpty && phone != _was(widget.identity, 'phone')) {
      body['phone'] = phone;
    }
    for (final f in _fields) {
      add(f.key, _was(widget.profile, f.from));
    }
    if (_sponsor && !_proposalLocked) {
      add('proposalDeliverables', _was(widget.profile, 'proposalDeliverables'));
    }
    if (_vendor) {
      if (!_stallLocked) {
        if (_category != _was(widget.profile, 'stallCategory')) {
          body['stallCategory'] = _category;
        }
        if (_size != _was(widget.profile, 'stallSize')) {
          body['stallSize'] = _size;
        }
      }
      if (_category == otherVendorCategory) {
        add('categoryOther', _was(widget.profile, 'categoryOther'));
      }
      add('fssaiNumber', _was(widget.profile, 'fssaiNumber'));
      if (_power != (widget.profile['electricPowerRequired'] == true)) {
        body['electricPowerRequired'] = _power;
      }
    }
    return body;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) {
      setState(() => _error = 'Check the highlighted fields.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final body = _body();
      _isGroup
          ? await ApiClient().updateGroupProfile(body)
          : await ApiClient().updatePartnerProfile(body);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e);
        });
      }
    }
  }

  Widget _text(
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
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: _ctrl[key],
      readOnly: readOnly,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 4,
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
        alignLabelWithHint: true,
        fillColor: readOnly ? AppTheme.inputFill : null,
        filled: readOnly ? true : null,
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

  Widget _choice(
    String label,
    String value,
    List<(String, String)> options,
    ValueChanged<String> onChanged, {
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: DropdownButtonFormField<String>(
      initialValue: value.isEmpty ? null : value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        helperText: hint,
        helperMaxLines: 3,
      ),
      items: [
        // Older profiles can hold a value that is no longer offered.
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
    final text = Theme.of(context).textTheme;
    String? name(String v) => v.isEmpty ? 'Fill this in' : null;
    return Scaffold(
      backgroundColor: AppTheme.surfaceElevated,
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Contact person', style: text.titleMedium),
              const SizedBox(height: 16),
              _text(
                'firstName',
                'First name',
                64,
                was: _was(widget.identity, 'firstName'),
                check: name,
              ),
              _text(
                'lastName',
                'Last name',
                64,
                was: _was(widget.identity, 'lastName'),
                check: name,
              ),
              _text(
                'phone',
                'Mobile (10 digits)',
                10,
                was: _was(widget.identity, 'phone'),
                digits: true,
                check: (v) =>
                    v == _was(widget.identity, 'phone') ||
                        RegExp(r'^\d{10}$').hasMatch(v)
                    ? null
                    : 'Enter a 10-digit mobile number',
              ),
              const SizedBox(height: 8),
              Text('Organisation', style: text.titleMedium),
              const SizedBox(height: 16),
              for (final f in _fields)
                _text(
                  f.key,
                  f.label,
                  f.max,
                  was: _was(widget.profile, f.from),
                  keep: f.keep,
                  lines: f.lines,
                  hint: f.hint,
                  check: f.key == 'brandWebsite'
                      ? (v) {
                          final u = Uri.tryParse(v);
                          return v.isEmpty ||
                                  v == _was(widget.profile, 'brandWebsite') ||
                                  (u != null &&
                                      u.scheme.startsWith('http') &&
                                      u.host.isNotEmpty)
                              ? null
                              : 'Enter a full link starting with https://';
                        }
                      : null,
                ),
              if (_sponsor)
                _text(
                  'proposalDeliverables',
                  _proposalLocked
                      ? 'Approved proposal'
                      : 'What you would like to deliver',
                  1000,
                  was: _was(widget.profile, 'proposalDeliverables'),
                  lines: 4,
                  readOnly: _proposalLocked,
                  hint: _proposalLocked
                      ? 'Locked after approval. Contact the partnerships desk to change the agreed deliverables.'
                      : 'The organisers review this with your application.',
                ),
              if (_vendor) ..._vendorFields(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(color: AppTheme.errorRed),
                  ),
                ),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving...' : 'Save'),
              ),
              SizedBox(height: MediaQuery.paddingOf(context).bottom),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _vendorFields() => [
    _choice(
      'Stall category',
      _category,
      vendorCategories,
      (v) => _category = v,
      hint: _stallLocked
          ? 'Locked: your stall is allocated. Contact the expo desk to change it.'
          : null,
    ),
    if (_category == otherVendorCategory)
      _text(
        'categoryOther',
        'What you sell',
        64,
        was: _was(widget.profile, 'categoryOther'),
        check: (v) => v.isEmpty ? 'Tell us what you will sell' : null,
      ),
    _choice('Stall size', _size, vendorStallSizes, (v) => _size = v),
    _text(
      'fssaiNumber',
      _food ? 'FSSAI number (required)' : 'FSSAI number (if you sell food)',
      14,
      was: _was(widget.profile, 'fssaiNumber'),
      digits: true,
      hint: '14 digits. Changing it asks the expo team to verify you again.',
      check: (v) {
        if (v.isEmpty) {
          return _food ? 'Food and drink vendors need this number' : null;
        }
        return v == _was(widget.profile, 'fssaiNumber') ||
                RegExp(r'^\d{14}$').hasMatch(v)
            ? null
            : 'An FSSAI number has exactly 14 digits';
      },
    ),
    CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: _power,
      onChanged: (v) => setState(() => _power = v ?? false),
      title: const Text('Electrical power connection needed at the stall'),
    ),
    const SizedBox(height: 16),
  ];
}
