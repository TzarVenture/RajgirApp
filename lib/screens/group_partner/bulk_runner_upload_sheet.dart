import 'dart:convert';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xml/xml.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';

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

  @override
  State<BulkRunnerUploadSheet> createState() => _BulkRunnerUploadSheetState();
}

class _BulkRunnerUploadSheetState extends State<BulkRunnerUploadSheet> {
  String? _fileName;
  List<Map<String, dynamic>> _rows = [];
  String? _error;
  bool _busy = false;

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

  int _colIndex(String ref) {
    var idx = 0;
    for (final code in ref.codeUnits) {
      if (code >= 65 && code <= 90) {
        idx = idx * 26 + (code - 64);
      } else if (code >= 97 && code <= 122) {
        idx = idx * 26 + (code - 96);
      } else {
        break;
      }
    }
    return idx > 0 ? idx - 1 : -1;
  }

  /// Minimal .xlsx reader using archive + xml (avoids the `excel` package's xml <7 conflict with `pdf` >=3.13).
  List<List<String>> _readXlsx(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? find(String path) {
      final lower = path.toLowerCase();
      for (final f in archive) {
        if (f.name.toLowerCase() == lower) {
          return f;
        }
      }
      return null;
    }

    final shared = <String>[];
    final sst = find('xl/sharedStrings.xml');
    if (sst != null) {
      final doc = XmlDocument.parse(
        utf8.decode(sst.content as List<int>, allowMalformed: true),
      );
      for (final si in doc.findAllElements('si')) {
        shared.add(si.findAllElements('t').map((t) => t.innerText).join());
      }
    }

    ArchiveFile? sheet = find('xl/worksheets/sheet1.xml');
    if (sheet == null) {
      final sheets =
          archive
              .where(
                (f) =>
                    f.isFile &&
                    f.name.toLowerCase().startsWith('xl/worksheets/') &&
                    f.name.toLowerCase().endsWith('.xml'),
              )
              .toList()
            ..sort((a, b) => a.name.compareTo(b.name));
      if (sheets.isNotEmpty) {
        sheet = sheets.first;
      }
    }
    if (sheet == null) {
      throw const FormatException('No worksheet found in .xlsx file');
    }

    final doc = XmlDocument.parse(
      utf8.decode(sheet.content as List<int>, allowMalformed: true),
    );
    final rows = <List<String>>[];
    for (final rowEl in doc.findAllElements('row')) {
      final values = <int, String>{};
      var maxCol = -1;
      for (final c in rowEl.childElements.where((e) => e.name.local == 'c')) {
        final ref = c.getAttribute('r') ?? '';
        final col = ref.isNotEmpty ? _colIndex(ref) : maxCol + 1;
        if (col < 0) {
          continue;
        }
        if (col > maxCol) {
          maxCol = col;
        }
        final type = c.getAttribute('t');
        String val = '';
        if (type == 's') {
          final vEl = c.getElement('v');
          final i = vEl == null ? -1 : int.tryParse(vEl.innerText.trim()) ?? -1;
          if (i >= 0 && i < shared.length) {
            val = shared[i];
          }
        } else if (type == 'inlineStr') {
          val = c.findAllElements('t').map((t) => t.innerText).join();
        } else if (type == 'b') {
          final vEl = c.getElement('v');
          val = vEl?.innerText.trim() == '1' ? 'true' : 'false';
        } else {
          final vEl = c.getElement('v');
          final raw = vEl?.innerText.trim() ?? '';
          if (type == null && raw.contains('.')) {
            final d = double.tryParse(raw);
            val = (d != null && d == d.roundToDouble())
                ? d.toInt().toString()
                : raw;
          } else {
            val = raw;
          }
        }
        values[col] = val.trim();
      }
      if (maxCol >= 0) {
        rows.add([for (var i = 0; i <= maxCol; i++) values[i] ?? '']);
      }
    }
    return rows;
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
      final table = <List<String>>[];
      if (file.extension?.toLowerCase() == 'csv') {
        final text = utf8
            .decode(file.bytes!, allowMalformed: true)
            .replaceFirst('\uFEFF', '');
        for (final r in const CsvToListConverter(
          shouldParseNumbers: false,
          eol: '\n',
        ).convert(text.replaceAll('\r\n', '\n'))) {
          table.add(r.map((e) => '$e'.trim()).toList());
        }
      } else {
        table.addAll(_readXlsx(file.bytes!));
      }
      table.removeWhere((r) => r.every((c) => c.isEmpty));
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
          'bloodGroup': get(r, 'bloodGroup').isEmpty
              ? 'O+'
              : get(r, 'bloodGroup'),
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

  int get _missingPwd =>
      _rows.where((r) => (r['password'] as String).length < 8).length;

  Future<void> _submit() async {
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
      setState(
        () => _error = added > 0
            ? 'Added $added, then stopped: ${e.message}'
            : e.message,
      );
    } catch (_) {
      setState(() => _error = 'Bulk upload failed. Please try again.');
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
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Register many ${label}s at once. Each row gets its own runner login with the email and password in the sheet.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.slateMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.inputFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Columns (first row = headers)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    BulkRunnerUploadSheet.columns.join(', '),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.charcoalBody,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Dates as YYYY-MM-DD. Blank city/state/pincode/relation use your organisation defaults.',
                    style: TextStyle(fontSize: 11, color: AppTheme.slateMuted),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text: BulkRunnerUploadSheet.columns.join(','),
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Header row copied. Paste it into row 1 of your sheet.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copy header row'),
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
                style: const TextStyle(
                  color: AppTheme.errorRed,
                  fontSize: 12.5,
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
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              for (final r in _rows.take(5))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(
                    '${r['firstName']} ${r['lastName']}'.trim(),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${r['email']} · ${r['categoryDistance']}'),
                ),
              if (_rows.length > 5)
                Text(
                  '+ ${_rows.length - 5} more',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slateMuted,
                  ),
                ),
              if (_missingPwd > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '$_missingPwd row(s) have no valid password.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.stupaGoldDark,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    for (final r in _rows) {
                      if ((r['password'] as String).length < 8) {
                        r['password'] = _password();
                      }
                    }
                    _error = null;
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
