import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:xml/xml.dart';

import '../errors/api_exception.dart';

/// Reads and writes the spreadsheets staff and group managers use (.csv and .xlsx).

/// Rows of a sheet, without the empty ones. Throws an [InputProblem] when the file cannot be read.
List<List<String>> readSheet(String fileName, Uint8List bytes) {
  try {
    final table = fileName.toLowerCase().endsWith('.xlsx')
        ? _readXlsx(bytes)
        : _readCsv(utf8.decode(bytes, allowMalformed: true));
    return table..removeWhere((r) => r.every((c) => c.isEmpty));
  } catch (_) {
    throw const InputProblem(
      'This file could not be read. Save it as CSV or .xlsx and try again.',
    );
  }
}

List<List<String>> _readCsv(String text) {
  final clean = text
      .replaceFirst('\uFEFF', '')
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  final header = clean.split('\n').first;
  // Excel saves with semicolons or tabs in some languages.
  final delimiter = [',', ';', '\t'].reduce(
    (a, b) => b.allMatches(header).length > a.allMatches(header).length ? b : a,
  );
  return [
    for (final r in CsvToListConverter(
      shouldParseNumbers: false,
      eol: '\n',
      fieldDelimiter: delimiter,
    ).convert(clean))
      [for (final c in r) '$c'.trim()],
  ];
}

int _colIndex(String ref) {
  var idx = 0;
  for (final code in ref.toUpperCase().codeUnits) {
    if (code < 65 || code > 90) break;
    idx = idx * 26 + (code - 64);
  }
  return idx - 1;
}

/// Minimal .xlsx reader using archive + xml (avoids the `excel` package's xml <7 conflict with `pdf` >=3.13).
List<List<String>> _readXlsx(Uint8List bytes) {
  final files = {
    for (final f in ZipDecoder().decodeBytes(bytes))
      if (f.isFile) f.name.toLowerCase(): f,
  };
  XmlDocument parse(ArchiveFile f) => XmlDocument.parse(
    utf8.decode(f.content as List<int>, allowMalformed: true),
  );

  final sst = files['xl/sharedstrings.xml'];
  final shared = [
    if (sst != null)
      for (final si in parse(sst).findAllElements('si'))
        si.findAllElements('t').map((t) => t.innerText).join(),
  ];

  final names =
      files.keys
          .where((n) => n.startsWith('xl/worksheets/') && n.endsWith('.xml'))
          .toList()
        ..sort();
  final sheet =
      files['xl/worksheets/sheet1.xml'] ??
      (names.isEmpty ? null : files[names.first]);
  if (sheet == null) {
    throw const InputProblem('No worksheet found in .xlsx file');
  }

  String value(XmlElement c) {
    final raw = c.getElement('v')?.innerText.trim() ?? '';
    switch (c.getAttribute('t')) {
      case 's':
        final i = int.tryParse(raw) ?? -1;
        return i >= 0 && i < shared.length ? shared[i].trim() : '';
      case 'inlineStr':
        return c.findAllElements('t').map((t) => t.innerText).join().trim();
      case 'b':
        return raw == '1' ? 'true' : 'false';
      case null:
        final d = raw.contains('.') ? double.tryParse(raw) : null;
        return d != null && d == d.roundToDouble() ? '${d.toInt()}' : raw;
      default:
        return raw;
    }
  }

  final rows = <List<String>>[];
  for (final rowEl in parse(sheet).findAllElements('row')) {
    final values = <int, String>{};
    var last = -1;
    for (final c in rowEl.childElements.where((e) => e.name.local == 'c')) {
      final ref = c.getAttribute('r') ?? '';
      final col = ref.isEmpty ? last + 1 : _colIndex(ref);
      if (col < 0) continue;
      if (col > last) last = col;
      values[col] = value(c);
    }
    if (last >= 0) rows.add([for (var i = 0; i <= last; i++) values[i] ?? '']);
  }
  return rows;
}

/// A CSV that opens safely in Excel: text that looks like a formula is kept as text.
String toCsv(List<String> header, Iterable<List<Object?>> rows) {
  String cell(Object? v) {
    var t = '${v ?? ''}';
    if (v is! num && RegExp(r'^[=+\-@\t\r]').hasMatch(t)) t = "'$t";
    return '"${t.replaceAll('"', '""')}"';
  }

  return [header, ...rows].map((r) => r.map(cell).join(',')).join('\r\n');
}

String _norm(String h) => h.toLowerCase().replaceAll(RegExp('[^a-z]'), '');

/// Column names timing companies use, mapped to the fields the server reads.
const _resultHeaders = {
  'bib': ['bib', 'bibno', 'bibnumber', 'bibnum'],
  'registrationNumber': [
    'registration',
    'registrationnumber',
    'registrationno',
    'regno',
    'regnumber',
    'registrationid',
  ],
  'status': ['status', 'resultstatus', 'finishstatus'],
  'gunTime': ['guntime', 'gun', 'grosstime', 'officialtime'],
  'netTime': ['nettime', 'chiptime', 'net', 'chip'],
  'overallRank': ['overallrank', 'overall', 'rank', 'position', 'pos', 'place'],
  'genderRank': [
    'genderrank',
    'genderpos',
    'genderposition',
    'genderplace',
    'sexrank',
  ],
  'categoryRank': [
    'categoryrank',
    'agegrouprank',
    'catrank',
    'agerank',
    'categorypos',
  ],
  'ageCategory': ['agecategory', 'agegroup', 'agecat', 'agegroupname'],
};

const resultTemplateHeader = [
  'bib',
  'registration_number',
  'status',
  'gun_time',
  'net_time',
  'overall_rank',
  'gender_rank',
  'category_rank',
  'age_category',
];

/// Rows of a timing sheet. A row without a status is a finisher when it has a time.
/// Throws a [InputProblem] whose message can be shown.
List<Map<String, String>> resultRows(List<List<String>> table) {
  if (table.length < 2) {
    throw const InputProblem(
      'The file needs a header row and at least one result.',
    );
  }
  final header = table.first.map(_norm).toList();
  final at = {
    for (final h in _resultHeaders.entries)
      h.key: header.indexWhere(h.value.contains),
  };
  if (at['bib']! < 0 && at['registrationNumber']! < 0) {
    throw const InputProblem('No bib or registration_number column found.');
  }
  return [
    for (final r in table.skip(1))
      () {
        final row = {
          for (final c in at.entries)
            if (c.value >= 0 && c.value < r.length && r[c.value].isNotEmpty)
              c.key: r[c.value],
        };
        final timed = row['gunTime'] != null || row['netTime'] != null;
        row['status'] =
            row['status']?.toUpperCase() ?? (timed ? 'FINISHED' : '');
        return row;
      }(),
  ];
}

/// Registration and bib numbers from a sheet with those two columns.
List<Map<String, String>> bibNumberRows(List<List<String>> table) {
  if (table.isEmpty) return [];
  final header = table.first.map(_norm).toList();
  final reg = header.indexWhere(_resultHeaders['registrationNumber']!.contains);
  final bib = header.indexWhere(_resultHeaders['bib']!.contains);
  if (reg < 0 || bib < 0) return [];
  return [
    for (final r in table.skip(1))
      if (r.length > reg &&
          r.length > bib &&
          r[reg].isNotEmpty &&
          r[bib].isNotEmpty)
        {
          'registrationNumber': r[reg].toUpperCase(),
          'bibNumber': r[bib].toUpperCase(),
        },
  ];
}

/// A photographer's sheet: file name first, bib numbers second, with or without a header.
List<Map<String, String>> photoBibRows(List<List<String>> table) {
  if (table.isEmpty) return [];
  final header = table.first.map(_norm).toList();
  var file = header.indexWhere(
    ['file', 'filename', 'photo', 'image', 'name'].contains,
  );
  var bibs = header.indexWhere(
    ['bib', 'bibs', 'bibnumber', 'bibnumbers'].contains,
  );
  final hasHeader = file >= 0 || bibs >= 0;
  if (file < 0) file = 0;
  if (bibs < 0) bibs = 1;
  return [
    for (final r in table.skip(hasHeader ? 1 : 0))
      if (r.length > file && r[file].isNotEmpty)
        {
          'file': r[file],
          // Without quotes, "a.jpg,101,102" spreads the bibs over several columns.
          'bibs': hasHeader
              ? (r.length > bibs ? r[bibs] : '')
              : r.skip(1).where((c) => c.isNotEmpty).join(' '),
        },
  ];
}

/// "1:42:10" or "42:10" as seconds; null when it is not a time below 24 hours.
int? parseRaceTime(String text) {
  final m = RegExp(r'^(?:(\d{1,2}):)?(\d{1,2}):(\d{2})$')
      .firstMatch(text.trim());
  if (m == null) return null;
  final h = int.parse(m[1] ?? '0');
  final min = int.parse(m[2]!);
  final s = int.parse(m[3]!);
  return h > 23 || min > 59 || s > 59 ? null : h * 3600 + min * 60 + s;
}

String formatRaceTime(Object? seconds) {
  if (seconds is! num) return '';
  final s = seconds.toInt();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${s ~/ 3600}:${two(s % 3600 ~/ 60)}:${two(s % 60)}';
}
