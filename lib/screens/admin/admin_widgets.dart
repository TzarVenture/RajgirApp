import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/sheets.dart';
import '../../core/utils/tourism.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

export '../../core/api/admin_api.dart';
export '../../core/utils/tourism.dart'
    show Json, formatDay, formatInr, formatInstant;

/// "IN_PROGRESS" -> "In progress".
String adminLabel(Object? code) {
  final t = '${code ?? ''}'.replaceAll('_', ' ').toLowerCase().trim();
  return t.isEmpty ? '' : '${t[0].toUpperCase()}${t.substring(1)}';
}

/// Joins the parts that have a value: "a · b".
String adminFacts(List<Object?> parts) =>
    parts.where((p) => p != null && '$p'.trim().isNotEmpty).join(' · ');

Color adminStatusColor(Object? status) =>
    switch ('${status ?? ''}'.toUpperCase()) {
      'APPROVED' ||
      'ACTIVE' ||
      'CAPTURED' ||
      'RESOLVED' ||
      'SENT' ||
      'STALL_ALLOCATED' ||
      'ALLOCATED' ||
      'PAID' ||
      'CONFIRMED' ||
      'CHECKED_IN' ||
      'PUBLISHED' ||
      'VERIFIED' ||
      'FINISHED' ||
      'USED' => AppTheme.successGreen,
      'REJECTED' ||
      'SUSPENDED' ||
      'DELETED' ||
      'FROZEN' ||
      'OPEN_SOS' ||
      'REFUND_DUE' => AppTheme.errorRed,
      'DISMISSED' ||
      'DRAFT' ||
      'DISABLED' ||
      'HIDDEN' ||
      'REFUNDED' ||
      'CANCELLED' ||
      'DECLINED' ||
      'EXPIRED' => AppTheme.slateMuted,
      _ => AppTheme.warningOrange,
    };

typedef AdminAction = ({String label, VoidCallback onTap, bool primary});

AdminAction adminAction(
  String label,
  VoidCallback onTap, {
  bool primary = false,
}) => (label: label, onTap: onTap, primary: primary);

/// One record in an admin queue: status, title, facts, text and what can be done with it.
class AdminCard extends StatelessWidget {
  final String title;
  final String? status;
  final Color? statusColor;
  final String facts;
  final String body;
  final List<AdminAction> actions;

  /// A small picture above the title.
  final String? image;
  const AdminCard({
    super.key,
    required this.title,
    this.status,
    this.statusColor,
    this.facts = '',
    this.body = '',
    this.actions = const [],
    this.image,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (image != null && image!.startsWith('http')) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.rMd),
              child: Image.network(
                image!,
                height: 150,
                fit: BoxFit.cover,
                cacheHeight: 420,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
              if (status != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: StatusPill(
                    adminLabel(status),
                    color: statusColor ?? adminStatusColor(status),
                  ),
                ),
              ],
            ],
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(facts, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (body.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(body, style: const TextStyle(fontSize: 14)),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in actions)
                  a.primary
                      ? ElevatedButton(onPressed: a.onTap, child: Text(a.label))
                      : OutlinedButton(
                          onPressed: a.onTap,
                          child: Text(a.label),
                        ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

/// One list inside an admin section.
class AdminSection {
  final String label;
  final Future<List<Json>> Function() load;
  final Widget Function(Json row) card;
  final String empty;

  /// Rows that still need a decision, counted on the chip.
  final bool Function(Json row)? waiting;

  /// What a search looks through. No search field without it.
  final List<Object?> Function(Json row)? search;
  final String searchHint;

  /// Ways to narrow the list. The first one is used until another is chosen.
  final Map<String, bool Function(Json row)> filters;

  /// Figures above the list, worked out from every row.
  final Widget Function(List<Json> rows)? header;
  final String? note;
  final List<AdminAction> actions;

  /// Saves the rows on screen as a spreadsheet.
  final AdminExport? export;
  const AdminSection({
    required this.label,
    required this.load,
    required this.card,
    required this.empty,
    this.waiting,
    this.search,
    this.searchHint = 'Search',
    this.filters = const {},
    this.header,
    this.note,
    this.actions = const [],
    this.export,
  });
}

typedef AdminExport = ({
  String name,
  List<String> header,
  List<Object?> Function(Json row) row,
});

/// Saves a spreadsheet where the person chooses.
Future<void> saveAdminCsv(
  BuildContext context,
  String name,
  List<String> header,
  Iterable<List<Object?>> rows,
) => runWithSnack(context, () async {
  final path = await FilePicker.platform.saveFile(
    fileName: '$name.csv',
    // The mark at the start makes Excel read names in Hindi correctly.
    bytes: Uint8List.fromList(utf8.encode('\uFEFF${toCsv(header, rows)}')),
  );
  if (path != null && context.mounted) showSnack(context, 'File saved.');
});

/// Chips that switch between lists. Each list loads by itself, so one failing does not hide the rest.
class AdminSections extends StatefulWidget {
  final List<AdminSection> sections;
  const AdminSections({super.key, required this.sections});

  @override
  State<AdminSections> createState() => AdminSectionsState();
}

class AdminSectionsState extends State<AdminSections> {
  int _index = 0;
  final Map<int, List<Json>> _rows = {};
  final Map<int, String> _errors = {};
  final Map<int, String> _filter = {};
  final Map<int, TextEditingController> _search = {};

  /// Lists that may have changed because of an action in another one.
  final Set<int> _stale = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.sections.length; i++) {
      _load(i);
    }
  }

  @override
  void dispose() {
    for (final c in _search.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load(int i) async {
    _stale.remove(i);
    try {
      final rows = await widget.sections[i].load();
      if (!mounted) return;
      setState(() {
        _rows[i] = rows;
        _errors.remove(i);
      });
    } catch (e) {
      if (mounted) setState(() => _errors[i] = errorText(e));
    }
  }

  Future<void> reload() {
    for (var i = 0; i < widget.sections.length; i++) {
      if (i != _index) _stale.add(i);
    }
    return _load(_index);
  }

  /// Runs an action once, reports the outcome and refreshes the open list. An action that returns
  /// text reports that instead of [success].
  Future<void> run(Future<Object?> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await action();
      if (!mounted) return;
      showSnack(context, result is String ? result : success);
      await reload();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _chip(int i) {
    final s = widget.sections[i];
    final n = s.waiting == null
        ? 0
        : (_rows[i] ?? const []).where(s.waiting!).length;
    return n == 0 ? s.label : '${s.label} ($n)';
  }

  List<Json> _shown(AdminSection s, List<Json> all) {
    final words = (_search[_index]?.text ?? '')
        .toLowerCase()
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    final test = s.filters.isEmpty
        ? null
        : s.filters[_filter[_index]] ?? s.filters.values.first;
    return [
      for (final r in all)
        if ((test == null || test(r)) &&
            (words.isEmpty || _matches(s.search!(r), words)))
          r,
    ];
  }

  bool _matches(List<Object?> values, List<String> words) {
    final text = values.where((v) => v != null).join(' ').toLowerCase();
    return words.every(text.contains);
  }

  Widget _head(AdminSection s, List<Json>? all, List<Json> shown) {
    final chosen = _filter[_index] ?? s.filters.keys.firstOrNull;
    final parts = [
      if (s.note != null)
        Text(s.note!, style: Theme.of(context).textTheme.bodySmall),
      if (s.header != null && all != null) s.header!(all),
      if (s.actions.isNotEmpty || (s.export != null && shown.isNotEmpty))
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final a in s.actions)
              a.primary
                  ? ElevatedButton(onPressed: a.onTap, child: Text(a.label))
                  : OutlinedButton(onPressed: a.onTap, child: Text(a.label)),
            if (s.export != null && shown.isNotEmpty)
              OutlinedButton(
                onPressed: () => saveAdminCsv(
                  context,
                  s.export!.name,
                  s.export!.header,
                  shown.map(s.export!.row),
                ),
                child: const Text('Save as CSV'),
              ),
          ],
        ),
      if (s.search != null)
        TextField(
          controller: _search.putIfAbsent(_index, TextEditingController.new),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: s.searchHint,
            prefixIcon: const Icon(Icons.search_rounded),
          ),
        ),
      if (s.filters.isNotEmpty && all != null)
        Wrap(
          spacing: 8,
          children: [
            for (final (f, n) in [
              for (final f in s.filters.entries) (f, all.where(f.value).length),
            ])
              if (n > 0 || f.key == chosen)
                ChoiceChip(
                  label: Text('${f.key} ($n)'),
                  selected: f.key == chosen,
                  onSelected: (_) => setState(() => _filter[_index] = f.key),
                ),
          ],
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in parts)
          Padding(padding: const EdgeInsets.only(bottom: 16), child: p),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final section = widget.sections[_index];
    final all = _rows[_index];
    final rows = all == null ? null : _shown(section, all);
    final error = _errors[_index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        if (widget.sections.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (var i = 0; i < widget.sections.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_chip(i)),
                      selected: i == _index,
                      onSelected: (_) {
                        setState(() => _index = i);
                        if (_stale.contains(i)) _load(i);
                      },
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: reload,
            child: error != null
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [ErrorState(message: error, onRetry: reload)],
                  )
                : ListView.builder(
                    key: PageStorageKey('admin-${section.label}'),
                    padding: const EdgeInsets.all(16),
                    itemCount: rows == null || rows.isEmpty
                        ? 2
                        : rows.length + 1,
                    itemBuilder: (_, i) {
                      if (i == 0) {
                        return _head(section, all, rows ?? const []);
                      }
                      if (rows == null) return const SkeletonList(count: 3);
                      if (rows.isEmpty) {
                        return EmptyState(
                          icon: Icons.inbox_outlined,
                          title: all!.isEmpty
                              ? section.empty
                              : 'Nothing matches',
                        );
                      }
                      return section.card(rows[i - 1]);
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// What every admin section shares: the server, its lists, and how changes are saved.
abstract class AdminState<T extends StatefulWidget> extends State<T> {
  final api = ApiClient();
  final list = GlobalKey<AdminSectionsState>();

  void run(Future<Object?> Function() action, String success) =>
      list.currentState?.run(action, success);

  /// Opens a form in a sheet and refreshes the list once it is saved.
  Future<void> form(String title, AdminForm form, String success) async {
    final saved = await showAppSheet<Object>(
      context,
      title: title,
      builder: (_) => form,
    );
    if (saved == null || !mounted) return;
    showSnack(context, saved is String ? saved : success);
    await list.currentState?.reload();
  }

  /// Asks first, then runs [action].
  Future<void> confirmRun(
    String title,
    String message,
    String confirm,
    Future<Object?> Function() action,
    String success,
  ) async {
    if (await confirmDialog(
      context,
      title: title,
      message: message,
      confirm: confirm,
    )) {
      run(action, success);
    }
  }

  /// Asks for a note, then runs [action] with it.
  Future<void> noteRun(
    String title,
    String label,
    String submit,
    Future<Object?> Function(String note) action,
    String success, {
    String? message,
    int min = 0,
    int max = 300,
    String initial = '',
  }) async {
    final note = await askText(
      context,
      title: title,
      message: message,
      label: label,
      submit: submit,
      min: min,
      max: max,
      initial: initial,
    );
    if (note != null) run(() => action(note), success);
  }
}

typedef AdminFigure = ({String label, String value, VoidCallback? onTap});

/// Figures in a grid of two (phones) or three and more columns.
class AdminFigures extends StatelessWidget {
  final List<AdminFigure> figures;
  const AdminFigures(this.figures, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (_, box) {
        final columns = box.maxWidth >= 600 ? 3 : 2;
        final width = (box.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final f in figures)
              SizedBox(
                width: width,
                child: StatusCard(
                  onTap: f.onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        f.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium,
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          f.value,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.6,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Shows every detail of a record in a sheet. Empty values are left out.
Future<void> showAdminDetails(
  BuildContext context,
  String title,
  Map<String, Object?> details,
) => showAppSheet<void>(
  context,
  title: title,
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final d in details.entries)
        if (d.value != null && '${d.value}'.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(d.key, style: Theme.of(context).textTheme.bodySmall),
                SelectableText('${d.value}'),
              ],
            ),
          ),
    ],
  ),
);

/// Opens a private document (PDF or picture) that only staff may read.
void openAdminFile(
  BuildContext context,
  String title,
  Future<Uint8List> Function() load,
) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (_) => _AdminFileScreen(title: title, load: load),
  ),
);

class _AdminFileScreen extends StatefulWidget {
  final String title;
  final Future<Uint8List> Function() load;
  const _AdminFileScreen({required this.title, required this.load});

  @override
  State<_AdminFileScreen> createState() => _AdminFileScreenState();
}

class _AdminFileScreenState extends State<_AdminFileScreen> {
  late Future<Uint8List> _bytes = widget.load();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: FutureBuilder(
      future: _bytes,
      builder: (_, snap) {
        if (snap.hasError) {
          return ErrorState(
            message: errorText(snap.error!),
            onRetry: () => setState(() => _bytes = widget.load()),
          );
        }
        final bytes = snap.data;
        if (bytes == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final pdf =
            bytes.length > 4 &&
            ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == '%PDF';
        return pdf
            ? PdfPreview(
                build: (_) => bytes,
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
              )
            : InteractiveViewer(
                maxScale: 6,
                child: Center(
                  child: Image.memory(
                    bytes,
                    errorBuilder: (_, _, _) => const EmptyState(
                      icon: Icons.broken_image_outlined,
                      title: 'This file cannot be shown here',
                    ),
                  ),
                ),
              );
      },
    ),
  );
}

/// Asks for a whole number between [min] and [max]. Returns null when cancelled.
Future<int?> askNumber(
  BuildContext context, {
  required String title,
  required String label,
  required String submit,
  required int min,
  required int max,
  int? initial,
}) async {
  int? result;
  await showAppSheet<Object>(
    context,
    title: title,
    builder: (_) => AdminForm(
      submit: submit,
      fields: [
        AdminField.number('n', label, min, max, initial: '${initial ?? ''}'),
      ],
      save: (v) async => result = v['n'] as int,
    ),
  );
  return result;
}

enum _Input { text, number, choice, toggle, date, dateTime, file }

/// A field of [AdminForm]. What it saves: text; a whole number (null when left empty); the key of a
/// choice; true or false; `YYYY-MM-DD`; an instant as ISO text; or the chosen [PlatformFile].
/// An empty date or file is null.
class AdminField {
  final String key;
  final String label;
  final Object? initial;
  final int min, max, lines;
  final bool email, secret, optional;
  final String? pattern, problem, hint;
  final Map<String, String> options;
  final List<String> extensions;

  /// Shows the field only while this holds for the other values. Hidden fields are not saved.
  final bool Function(Json values)? when;
  final _Input _input;

  const AdminField(
    this.key,
    this.label, {
    this.initial = '',
    this.min = 1,
    this.max = 200,
    this.lines = 1,
    this.email = false,
    this.secret = false,
    this.pattern,
    this.problem,
    this.hint,
    this.when,
  }) : _input = _Input.text,
       optional = min == 0,
       options = const {},
       extensions = const [];
  const AdminField.number(
    this.key,
    this.label,
    this.min,
    this.max, {
    this.initial = '',
    this.optional = false,
    this.hint,
    this.when,
  }) : _input = _Input.number,
       lines = 1,
       email = false,
       secret = false,
       pattern = null,
       problem = null,
       options = const {},
       extensions = const [];
  const AdminField._(
    this._input,
    this.key,
    this.label, {
    this.initial,
    this.optional = false,
    this.options = const {},
    this.extensions = const [],
    this.max = 0,
    this.hint,
    this.when,
  }) : min = 0,
       lines = 1,
       email = false,
       secret = false,
       pattern = null,
       problem = null;
  const AdminField.choice(
    String key,
    String label,
    Map<String, String> options, {
    required String initial,
    String? hint,
    bool Function(Json values)? when,
  }) : this._(
         _Input.choice,
         key,
         label,
         options: options,
         initial: initial,
         hint: hint,
         when: when,
       );
  const AdminField.toggle(
    String key,
    String label, {
    bool initial = false,
    String? hint,
    bool Function(Json values)? when,
  }) : this._(
         _Input.toggle,
         key,
         label,
         initial: initial,
         hint: hint,
         when: when,
       );
  const AdminField.date(
    String key,
    String label, {
    Object? initial,
    bool optional = false,
    bool Function(Json values)? when,
  }) : this._(
         _Input.date,
         key,
         label,
         initial: initial,
         optional: optional,
         when: when,
       );

  /// A day and time in India, whatever the phone is set to.
  const AdminField.dateTime(
    String key,
    String label, {
    Object? initial,
    String? hint,
    bool Function(Json values)? when,
  }) : this._(
         _Input.dateTime,
         key,
         label,
         initial: initial,
         optional: true,
         hint: hint,
         when: when,
       );

  /// [maxMb] is the largest file the server takes.
  const AdminField.file(
    String key,
    String label, {
    required List<String> extensions,
    required int maxMb,
    bool optional = false,
    bool Function(Json values)? when,
  }) : this._(
         _Input.file,
         key,
         label,
         extensions: extensions,
         max: maxMb,
         optional: optional,
         when: when,
       );

  bool get _typed => _input == _Input.text || _input == _Input.number;

  String? check(String text) {
    if (optional && text.isEmpty) return null;
    if (_input == _Input.number) {
      final n = int.tryParse(text);
      return n == null || n < min || n > max ? 'Enter $min to $max' : null;
    }
    if (text.length < min) {
      return min == 1 ? 'Fill this in' : 'Enter at least $min characters';
    }
    if (text.length > max) return 'Use at most $max characters';
    if (email && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
      return 'Enter a full email address';
    }
    if (pattern != null && !RegExp(pattern!).hasMatch(text)) return problem;
    return null;
  }
}

/// A form for a sheet. Stays open with the reason when saving fails. Pops the text [save] returned, or true.
class AdminForm extends StatefulWidget {
  final String submit;
  final String? intro;
  final List<AdminField> fields;
  final Future<Object?> Function(Json values) save;
  const AdminForm({
    super.key,
    required this.submit,
    required this.fields,
    required this.save,
    this.intro,
  });

  @override
  State<AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends State<AdminForm> {
  final _form = GlobalKey<FormState>();
  late final _text = {
    for (final f in widget.fields)
      if (f._typed)
        f.key: TextEditingController(
          text: f.initial == null ? '' : '${f.initial}',
        ),
  };
  late final Json _picked = {
    for (final f in widget.fields)
      if (!f._typed) f.key: f.initial == '' ? null : f.initial,
  };
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _typed(AdminField f) =>
      f.secret ? _text[f.key]!.text : _text[f.key]!.text.trim();

  Object? _value(AdminField f) => switch (f._input) {
    _Input.text => _typed(f),
    _Input.number => int.tryParse(_typed(f)),
    _ => _picked[f.key],
  };

  Json get _all => {for (final f in widget.fields) f.key: _value(f)};

  List<AdminField> get _visible {
    final all = _all;
    return [
      for (final f in widget.fields)
        if (f.when?.call(all) ?? true) f,
    ];
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.save({
        for (final f in _visible) f.key: _value(f),
      });
      if (mounted) {
        Navigator.pop<Object>(context, result is String ? result : true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e);
        });
      }
    }
  }

  Future<void> _pickDate(AdminField f, FormFieldState<Object?> state) async {
    final now = _picked[f.key] == null
        ? null
        : f._input == _Input.date
        ? parseDay(_picked[f.key])
        : indiaTime(_picked[f.key]);
    final day = await showDatePicker(
      context: context,
      initialDate: now ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (day == null || !mounted) return;
    if (f._input == _Input.date) {
      _set(f, state, dayKey(day));
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: now == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay.fromDateTime(now),
    );
    if (time == null) return;
    _set(
      f,
      state,
      DateTime.utc(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ).subtract(_india).toIso8601String(),
    );
  }

  Future<void> _pickFile(AdminField f, FormFieldState<Object?> state) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: f.extensions,
      withData: true,
    );
    final file = result?.files.firstOrNull;
    if (file != null) _set(f, state, file);
  }

  void _set(AdminField f, FormFieldState<Object?> state, Object? value) {
    if (!mounted) return;
    setState(() => _picked[f.key] = value);
    state.didChange(value);
    if (state.hasError) state.validate();
  }

  String? _checkPicked(AdminField f) {
    final v = _picked[f.key];
    if (v == null) {
      if (f.optional) return null;
      return f._input == _Input.file ? 'Choose a file' : 'Choose a date';
    }
    if (v is PlatformFile && v.size > f.max << 20) {
      return 'Choose a file up to ${f.max} MB';
    }
    return null;
  }

  Widget _field(AdminField f) {
    switch (f._input) {
      case _Input.text || _Input.number:
        return TextFormField(
          key: ValueKey(f.key),
          controller: _text[f.key],
          obscureText: f.secret,
          minLines: f.secret ? null : f.lines,
          maxLines: f.lines == 1 ? 1 : f.lines + 3,
          keyboardType: f._input == _Input.number
              ? TextInputType.number
              : f.email
              ? TextInputType.emailAddress
              : null,
          decoration: InputDecoration(
            labelText: f.label,
            helperText: f.hint,
            helperMaxLines: 4,
            errorMaxLines: 3,
            alignLabelWithHint: true,
          ),
          validator: (_) => f.check(_typed(f)),
        );
      case _Input.choice:
        return DropdownButtonFormField<String>(
          key: ValueKey(f.key),
          initialValue: _picked[f.key] as String? ?? '',
          isExpanded: true,
          decoration: InputDecoration(
            labelText: f.label,
            helperText: f.hint,
            helperMaxLines: 4,
          ),
          items: [
            for (final o in f.options.entries)
              DropdownMenuItem(
                value: o.key,
                child: Text(o.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _picked[f.key] = v),
        );
      case _Input.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(f.label),
          subtitle: f.hint == null ? null : Text(f.hint!),
          value: _picked[f.key] == true,
          onChanged: (v) => setState(() => _picked[f.key] = v),
        );
      case _Input.date || _Input.dateTime || _Input.file:
        final v = _picked[f.key];
        final text = switch (v) {
          null => f._input == _Input.file ? 'Choose a file' : 'Not set',
          PlatformFile() => v.name,
          _ => f._input == _Input.date ? formatDay(v) : formatInstant(v),
        };
        return FormField<Object?>(
          key: ValueKey(f.key),
          validator: (_) => _checkPicked(f),
          builder: (state) => InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => f._input == _Input.file
                ? _pickFile(f, state)
                : _pickDate(f, state),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: f.label,
                helperText: f.hint,
                helperMaxLines: 4,
                errorText: state.errorText,
                suffixIcon: v != null && f.optional
                    ? IconButton(
                        tooltip: 'Clear',
                        onPressed: () => _set(f, state, null),
                        icon: const Icon(Icons.close_rounded),
                      )
                    : Icon(
                        f._input == _Input.file
                            ? Icons.attach_file_rounded
                            : Icons.calendar_today_rounded,
                      ),
              ),
              child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.intro != null)
          Text(widget.intro!, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
        for (final f in _visible) ...[_field(f), const SizedBox(height: 16)],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: TextStyle(color: AppTheme.errorRed)),
          ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : widget.submit),
        ),
      ],
    ),
  );
}

const _india = Duration(hours: 5, minutes: 30);

/// The wall clock in India at an instant given as ISO text.
DateTime? indiaTime(Object? iso) =>
    DateTime.tryParse('${iso ?? ''}')?.toUtc().add(_india);

/// Whether an instant falls on today's date in India.
bool isTodayInIndia(Object? iso) {
  final t = indiaTime(iso);
  final now = DateTime.now().toUtc().add(_india);
  return t != null &&
      t.year == now.year &&
      t.month == now.month &&
      t.day == now.day;
}

/// The contact of an applicant or account as one map.
Json contactOf(Json row) =>
    ((row['contact'] as Map?) ?? const {}).cast<String, dynamic>();

int asInt(Object? value) => (value as num?)?.toInt() ?? 0;
