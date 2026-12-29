import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/sheets.dart';
import '../../models/runner_model.dart';
import '../../widgets/ui.dart';

/// Bulk roster upload from a .csv or .xlsx file (website GroupRosterManager "Upload CSV / Excel").
/// Column names match the website template; rows go to POST groups/runners/bulk in batches of 200.
class BulkRunnerUploadSheet extends StatefulWidget {
  final String memberLabel;
  final String defaultRelation;
  final String defaultCity;
  final String defaultState;
  final String defaultPincode;
  const BulkRunnerUploadSheet({
    super.key,
    required this.memberLabel,
    required this.defaultRelation,
    required this.defaultCity,
    this.defaultState = 'Bihar',
    this.defaultPincode = '803116',
  });

  static const columns = [
    'firstName',
    'lastName',
    'email',
    'phone',
    'password',
    'categoryDistance',
    'dateOfBirth',
    'gender',
    'bibName',
    'bloodGroup',
    'tshirtSize',
    'emergencyName',
    'emergencyRelation',
    'emergencyPhone',
    'medicalNotes',
    'city',
    'state',
    'pincode',
    'estimatedFinishTime',
  ];

  /// "o +ve" becomes "O+". Null when the cell is empty or not a blood group:
  /// it is never guessed, because medical staff rely on it.
  static String? bloodGroup(String cell) {
    final v = cell
        .toUpperCase()
        .replaceAll(RegExp(r'\s'), '')
        .replaceAll(RegExp(r'(\+VE|POSITIVE)$'), '+')
        .replaceAll(RegExp(r'([-−–]VE|NEGATIVE|[−–])$'), '-');
    return RegExp(r'^(A|B|AB|O)[+-]$').hasMatch(v) ? v : null;
  }

  /// Names the sheet rows without a usable blood group, or null.
  static String? bloodGroupProblem(List<Map<String, dynamic>> rows) {
    final bad = [
      for (var i = 0; i < rows.length; i++)
        if (rows[i]['bloodGroup'] == null) i + 2, // Row 1 holds the headers.
    ];
    if (bad.isEmpty) return null;
    final more = bad.length > 5 ? ' and ${bad.length - 5} more' : '';
    return 'Blood group missing or not recognised in sheet '
        '${bad.length == 1 ? 'row' : 'rows'} ${bad.take(5).join(', ')}$more. '
        'Use A+, A-, B+, B-, AB+, AB-, O+ or O-, then choose the file again.';
  }

  @override
  State<BulkRunnerUploadSheet> createState() => _BulkRunnerUploadSheetState();
}

class _BulkRunnerUploadSheetState extends State<BulkRunnerUploadSheet> {
  String? _fileName;
  List<Map<String, dynamic>> _rows = [];
  String? _error;
  bool _busy = false;
  bool _showAll = false;

  // Website accepts camelCase keys or these human headers.
  static const _aliases = {
    'firstName': ['firstname', 'first name', 'first_name'],
    'lastName': ['lastname', 'last name', 'last_name'],
    'email': ['email'],
    'phone': ['phone', 'mobile'],
    'password': ['password'],
    'categoryDistance': ['categorydistance', 'distance'],
    'dateOfBirth': ['dateofbirth', 'dob'],
    'gender': ['gender'],
    'bibName': ['bibname', 'bib name'],
    'bloodGroup': ['bloodgroup', 'blood group'],
    'tshirtSize': ['tshirtsize', 't-shirt size'],
    'emergencyName': ['emergencyname', 'emergency name'],
    'emergencyRelation': ['emergencyrelation', 'emergency relation'],
    'emergencyPhone': ['emergencyphone', 'emergency phone'],
    'medicalNotes': ['medicalnotes', 'medical notes'],
    'city': ['city'],
    'state': ['state'],
    'pincode': ['pincode'],
    'estimatedFinishTime': ['estimatedfinishtime', 'estimated finish'],
  };

  static String _password() {
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ',
        lower = 'abcdefghijkmnopqrstuvwxyz',
        digits = '23456789',
        symbols = '@#\$!';
    final r = math.Random.secure();
    String pick(String p) => p[r.nextInt(p.length)];
    return ([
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
    ]..shuffle(r)).join();
  }

  /// Excel stores dates as serial numbers when the cell is not date-formatted.
  String _date(String raw) {
    final n = int.tryParse(raw);
    if (n != null && n > 20000 && n < 80000) {
      final d = DateTime(1899, 12, 30).add(Duration(days: n));
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }
    return raw;
  }

  Future<void> _pick() async {
    setState(() => _error = null);
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'xlsx'],
      withData: true,
    );
    final file = res?.files.single;
    if (file == null || file.bytes == null) return;
    try {
      final table = readSheet(file.name, file.bytes!);
      if (table.length < 2) {
        setState(() {
          _fileName = file.name;
          _rows = [];
          _error = 'The uploaded file contains 0 rows.';
        });
        return;
      }
      final header = table.first.map((h) => h.toLowerCase().trim()).toList();
      int col(String key) => header.indexWhere(
        (h) => _aliases[key]!.contains(h) || h == key.toLowerCase(),
      );
      final idx = {for (final k in _aliases.keys) k: col(k)};
      String get(List<String> r, String k) {
        final i = idx[k]!;
        return i >= 0 && i < r.length ? r[i].trim() : '';
      }

      final rows = <Map<String, dynamic>>[];
      for (final r in table.skip(1)) {
        final fn = get(r, 'firstName');
        final bib = get(r, 'bibName').isEmpty ? fn : get(r, 'bibName');
        rows.add({
          'firstName': fn,
          'lastName': get(r, 'lastName'),
          'email': get(r, 'email').toLowerCase(),
          'phone': get(r, 'phone'),
          'password': get(r, 'password'),
          'categoryDistance': get(r, 'categoryDistance'),
          'dateOfBirth': _date(get(r, 'dateOfBirth')),
          'gender': get(r, 'gender').isEmpty ? 'Male' : get(r, 'gender'),
          'bibName': bib.toUpperCase().substring(0, math.min(20, bib.length)),
          'bloodGroup': BulkRunnerUploadSheet.bloodGroup(get(r, 'bloodGroup')),
          'tshirtSize':
              (get(r, 'tshirtSize').isEmpty ? 'M' : get(r, 'tshirtSize'))
                  .toUpperCase(),
          'emergencyName': get(r, 'emergencyName'),
          'emergencyRelation': get(r, 'emergencyRelation').isEmpty
              ? widget.defaultRelation
              : get(r, 'emergencyRelation'),
          'emergencyPhone': get(r, 'emergencyPhone'),
          if (get(r, 'medicalNotes').isNotEmpty)
            'medicalNotes': get(r, 'medicalNotes'),
          'city': get(r, 'city').isEmpty ? widget.defaultCity : get(r, 'city'),
          'state': get(r, 'state').isEmpty
              ? widget.defaultState
              : get(r, 'state'),
          'pincode': get(r, 'pincode').isEmpty
              ? widget.defaultPincode
              : get(r, 'pincode'),
          if (get(r, 'estimatedFinishTime').isNotEmpty)
            'estimatedFinishTime': get(r, 'estimatedFinishTime'),
        });
      }
      setState(() {
        _fileName = file.name;
        _rows = rows;
        _showAll = false;
        _error = BulkRunnerUploadSheet.bloodGroupProblem(rows);
      });
    } catch (_) {
      setState(() {
        _fileName = file.name;
        _rows = [];
        _error =
            'Could not read file. Please upload a valid .xlsx or .csv file.';
      });
    }
  }

  Future<void> _saveTemplate() async {
    final races = RaceCategoryCatalog.current;
    final csv = toCsv(BulkRunnerUploadSheet.columns, [
      [
        'Aarav',
        'Kumar',
        'aarav.kumar@example.com',
        '9876543210',
        _password(),
        races.isEmpty ? '10 KM' : races.first.distance,
        '2004-05-14',
        'Male',
        'AARAV K',
        'O+',
        'M',
        'Sunita Devi',
        widget.defaultRelation,
        '9876543211',
        '',
        widget.defaultCity,
        widget.defaultState,
        widget.defaultPincode,
        '',
      ],
    ]);
    try {
      final path = await FilePicker.platform.saveFile(
        fileName: 'rajgir-runner-template.csv',
        type: FileType.custom,
        allowedExtensions: const ['csv'],
        // The mark lets Excel read names in any script.
        bytes: utf8.encode('\uFEFF$csv'),
      );
      if (path != null && mounted) {
        showSnack(context, 'Template saved. Replace the example row.');
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = 'The template could not be saved on this phone.',
        );
      }
    }
  }

  int get _missingPwd =>
      _rows.where((r) => (r['password'] as String).length < 8).length;

  Future<void> _submit() async {
    final blood = BulkRunnerUploadSheet.bloodGroupProblem(_rows);
    if (blood != null) {
      setState(() => _error = blood);
      return;
    }
    if (_missingPwd > 0) {
      setState(
        () => _error =
            '$_missingPwd row(s) are missing a valid password (min 8 chars). Fill them in your sheet or tap "Auto-fill empty passwords".',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    var added = 0;
    try {
      for (var i = 0; i < _rows.length; i += 200) {
        final res = await ApiClient().bulkAddManagedRunners(
          _rows.sublist(i, math.min(i + 200, _rows.length)),
        );
        added += (res['count'] as num?)?.toInt() ?? 0;
      }
      if (mounted) Navigator.pop(context, added);
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _error = added > 0
              ? 'Added $added, then stopped: ${e.message}'
              : e.message,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Bulk upload failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.memberLabel.toLowerCase();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Upload CSV / Excel',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Register many ${label}s at once. Each row gets its own runner login with the email and password in the sheet.',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.slateMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.inputFill,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Columns (first row = headers)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    BulkRunnerUploadSheet.columns.join(', '),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.charcoalBody,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Dates as YYYY-MM-DD. Blank city/state/pincode/relation use your organisation defaults.',
                    style: TextStyle(fontSize: 11, color: AppTheme.slateMuted),
                  ),
                  TextButton.icon(
                    onPressed: _saveTemplate,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Save a template'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.upload_file_rounded),
              label: Text(_fileName ?? 'Choose .csv or .xlsx file'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  color: AppTheme.errorRed,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_rows.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                '${_rows.length} row(s) ready',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              for (final r in _showAll ? _rows : _rows.take(5))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(
                    '${r['firstName']} ${r['lastName']}'.trim(),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${r['email']} · ${r['categoryDistance']}${(r['password'] as String).length < 8 ? ' · No valid password' : ''}',
                  ),
                ),
              if (_rows.length > 5 && !_showAll)
                TextButton(
                  onPressed: () => setState(() => _showAll = true),
                  child: Text('Show all ${_rows.length}'),
                ),
              if (_missingPwd > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '$_missingPwd row(s) have no valid password.',
                  style: TextStyle(fontSize: 13, color: AppTheme.stupaGoldDark),
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    for (final r in _rows) {
                      if ((r['password'] as String).length < 8) {
                        r['password'] = _password();
                      }
                    }
                    _error = BulkRunnerUploadSheet.bloodGroupProblem(_rows);
                  }),
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                  label: const Text('Auto-fill empty passwords'),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Text('Register ${_rows.length} $label(s)'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
