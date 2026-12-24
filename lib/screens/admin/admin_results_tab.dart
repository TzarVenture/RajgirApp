import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/sheets.dart';
import '../../widgets/ui.dart';
import 'admin_widgets.dart';

Json _map(Object? v) => ((v as Map?) ?? const {}).cast<String, dynamic>();

const _statuses = {
  'FINISHED': 'Finished',
  'DNF': 'Did not finish',
  'DNS': 'Did not start',
  'DSQ': 'Disqualified',
};

/// Results of each race: bring in the timing sheet, work out ranks, publish.
class AdminResultsTab extends StatefulWidget {
  const AdminResultsTab({super.key});

  @override
  State<AdminResultsTab> createState() => _AdminResultsTabState();
}

class _AdminResultsTabState extends AdminState<AdminResultsTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Results',
        load: api.getAdminResultRaces,
        empty: 'No races yet',
        note: 'Import the timing sheet, check it, then publish. Runners see nothing before that.',
        actions: [adminAction('Save an example sheet', _template)],
        card: _race,
      ),
    ],
  );

  void _template() =>
      saveAdminCsv(context, 'results-example', resultTemplateHeader, const [
        ['1001', '', 'FINISHED', '1:42:10', '1:41:55', '', '', '', ''],
        ['', 'RM27-HM-000123', 'DNF', '', '', '', '', '', ''],
      ]);

  Widget _race(Json r) {
    final id = '${r['id']}';
    final results = _map(r['results']);
    final release = _map(r['release']);
    final live = release['status'] == 'PUBLISHED';
    final total = asInt(results['total']);
    return AdminCard(
      title: '${r['distance']} · ${r['title']}',
      status: live ? 'Published' : 'Not published',
      statusColor: adminStatusColor(live ? 'PUBLISHED' : 'DRAFT'),
      facts: adminFacts([
        '$total results for ${asInt(r['paidRunners'])} runners',
        '${asInt(results['finished'])} finished',
        '${asInt(results['dnf'])} did not finish',
        '${asInt(results['dns'])} did not start',
        '${asInt(results['dsq'])} disqualified',
        if (live) 'since ${formatInstant(release['publishedAt'])}',
      ]),
      body: '${release['note'] ?? ''}',
      actions: [
        adminAction('Import', () => _import(r), primary: total == 0),
        adminAction('Open results', () async {
          await Navigator.push<void>(
            context,
            MaterialPageRoute(builder: (_) => _RaceResultsScreen(race: r)),
          );
          await list.currentState?.reload();
        }),
        if (total > 0) ...[
          adminAction(
            'Work out ranks',
            () => confirmRun(
              'Work out ranks from the times?',
              'Overall, gender and age-group ranks are replaced.',
              'Work out ranks',
              () async {
                final done = await api.rankAdminResults(id);
                return '${asInt(done['ranked'])} finishers ranked.';
              },
              '',
            ),
          ),
          if (live)
            adminAction(
              'Take offline',
              () => confirmRun(
                'Take these results offline?',
                'Runners and visitors can no longer see them. Nothing is deleted.',
                'Take offline',
                () => api.releaseAdminResults(id, publish: false),
                'Results are offline.',
              ),
            )
          else
            adminAction('Publish', () => _publish(r), primary: true),
        ],
      ],
    );
  }

  void _publish(Json r) {
    final first = _map(r['release'])['publishedAt'] == null;
    form(
      'Publish ${r['distance']} results',
      AdminForm(
        submit: 'Publish',
        intro: 'Everyone can see and search these results.',
        fields: [
          AdminField(
            'note',
            'Note above the results (optional)',
            min: 0,
            max: 300,
            lines: 2,
            initial: _map(r['release'])['note'],
            hint: 'For example: Provisional until 25 November.',
          ),
          if (first)
            const AdminField.toggle(
              'notify',
              'Tell the runners of this race',
              initial: true,
            ),
        ],
        save: (v) => api.releaseAdminResults(
          '${r['id']}',
          publish: true,
          note: '${v['note']}',
          notify: v['notify'] == true,
        ),
      ),
      'Results are published.',
    );
  }

  void _import(Json r) => form(
    'Import ${r['distance']} results',
    AdminForm(
      submit: 'Check the file',
      intro: 'CSV or Excel, with a bib or registration_number column. Nothing is saved until you confirm.',
      fields: const [
        AdminField.file(
          'file',
          'Timing sheet',
          extensions: ['csv', 'xlsx'],
          maxMb: 5,
        ),
        AdminField.toggle(
          'ranks',
          'Work out ranks from the times',
          initial: true,
          hint: 'Turn this off to keep the ranks in the sheet.',
        ),
      ],
      save: (v) async {
        final file = v['file'] as PlatformFile;
        final rows = resultRows(readSheet(file.name, file.bytes!));
        if (rows.isEmpty) {
          throw const InputProblem('The file has no results.');
        }
        if (rows.length > 10000) {
          throw const InputProblem('Import at most 10,000 rows at a time.');
        }
        final id = '${r['id']}';
        final ranks = v['ranks'] == true;
        final check = await api.importAdminResults(
          id,
          rows,
          check: true,
          ranks: ranks,
        );
        final sum = _map(check['summary']);
        final problems = [
          for (final p in (check['problems'] as List?) ?? const [])
            'Row ${(p as Map)['row']}: ${p['message']}',
        ];
        final valid = asInt(sum['valid']);
        if (!mounted) return null;
        final go = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(
              problems.isEmpty
                  ? 'Ready to import'
                  : '${asInt(sum['problems'])} problems found',
            ),
            content: Text(
              [
                '${asInt(sum['create'])} new results, ${asInt(sum['update'])} updated.',
                if (problems.isNotEmpty) ...[
                  'Fix these rows in the file and import it again:',
                  ...problems.take(50),
                ],
              ].join('\n'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              if (valid > 0 && problems.isEmpty)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text('Import $valid'),
                ),
            ],
          ),
        );
        if (go != true) {
          throw const InputProblem('Nothing was imported.');
        }
        final done = await api.importAdminResults(
          id,
          rows,
          check: false,
          ranks: ranks,
        );
        if (done['saved'] != true) {
          throw const InputProblem(
            'The results could not be saved. Check the file again.',
          );
        }
        return '${asInt(_map(done['summary'])['valid'])} results imported.';
      },
    ),
    'Results imported.',
  );
}

/// The results of one race, searched on the server because there can be thousands.
class _RaceResultsScreen extends StatefulWidget {
  final Json race;
  const _RaceResultsScreen({required this.race});

  @override
  State<_RaceResultsScreen> createState() => _RaceResultsScreenState();
}

class _RaceResultsScreenState extends State<_RaceResultsScreen> {
  final _api = ApiClient();
  final _search = TextEditingController();
  String _status = '';
  List<Json> _rows = [];
  int _total = 0, _page = 0, _request = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final request = ++_request;
    setState(() => _loading = true);
    try {
      final data = await _api.getAdminResults(
        '${widget.race['id']}',
        q: _search.text.trim(),
        status: _status,
        page: more ? _page + 1 : 1,
      );
      if (!mounted || request != _request) return;
      setState(() {
        final rows = [
          for (final r in (data['results'] as List?) ?? const []) _map(r),
        ];
        _rows = more ? [..._rows, ...rows] : rows;
        _page = more ? _page + 1 : 1;
        _total = asInt(data['total']);
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = errorText(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${widget.race['distance']} results')),
    body: ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _rows.length + 2,
      itemBuilder: (_, i) {
        if (i == 0) return _head();
        if (i <= _rows.length) return _card(_rows[i - 1]);
        if (_loading) return const SkeletonList(count: 2);
        if (_error != null) {
          return ErrorState(message: _error!, onRetry: _load);
        }
        if (_rows.isEmpty) {
          return const EmptyState(
            icon: Icons.timer_outlined,
            title: 'No results here yet',
          );
        }
        return _rows.length < _total
            ? OutlinedButton(
                onPressed: () => _load(more: true),
                child: const Text('Show more'),
              )
            : const SizedBox.shrink();
      },
    ),
  );

  Widget _head() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _load(),
        decoration: InputDecoration(
          hintText: 'Name, bib or registration',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(
            tooltip: 'Search',
            onPressed: _load,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: [
          for (final s in {'': 'All', ..._statuses}.entries)
            ChoiceChip(
              label: Text(s.value),
              selected: _status == s.key,
              onSelected: (_) {
                _status = s.key;
                _load();
              },
            ),
        ],
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton(
          onPressed: _edit,
          child: const Text('Add one result'),
        ),
      ),
      const SizedBox(height: 12),
      if (_total > 0) ...[
        Text('$_total results', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),
      ],
    ],
  );

  Widget _card(Json r) {
    final rank = r['overallRank'];
    return AdminCard(
      title: '${r['name'] ?? r['registrationNumber']}',
      status: _statuses[r['status']] ?? '${r['status']}',
      statusColor: adminStatusColor(
        r['status'] == 'FINISHED' ? 'FINISHED' : 'DISABLED',
      ),
      facts: adminFacts([
        if (r['bibNumber'] != null) 'Bib ${r['bibNumber']}',
        if (r['netTimeSeconds'] != null)
          'Net ${formatRaceTime(r['netTimeSeconds'])}',
        if (r['gunTimeSeconds'] != null)
          'Gun ${formatRaceTime(r['gunTimeSeconds'])}',
        if (rank != null) 'Overall $rank',
        if (r['genderRank'] != null) 'Gender ${r['genderRank']}',
        if (r['categoryRank'] != null)
          '${r['ageCategory'] ?? 'Age group'} ${r['categoryRank']}',
        r['registrationNumber'],
      ]),
      actions: [
        adminAction('Delete', () async {
          if (!await confirmDialog(
            context,
            title: 'Delete this result?',
            message: 'You can import or add it again.',
            confirm: 'Delete',
          )) {
            return;
          }
          if (!mounted) return;
          if (await runWithSnack(
            context,
            () => _api.deleteAdminResult('${r['registrationNumber']}'),
            success: 'Result deleted.',
          )) {
            await _load();
          }
        }),
        adminAction('Edit', () => _edit(r)),
      ],
    );
  }

  Future<void> _edit([Json? r]) async {
    bool finished(Json v) => v['status'] == 'FINISHED';
    AdminField time(String key, String label) => AdminField(
      key,
      label,
      min: 0,
      max: 8,
      initial: formatRaceTime(r?['${key}Seconds']),
      hint: 'H:MM:SS',
      when: finished,
    );
    AdminField rank(String key, String label) => AdminField.number(
      key,
      '$label (optional)',
      1,
      100000,
      optional: true,
      initial: r?[key],
      when: finished,
    );
    final saved = await showAppSheet<Object>(
      context,
      title: r == null ? 'Add a result' : '${r['name'] ?? 'Edit result'}',
      builder: (_) => AdminForm(
        submit: 'Save',
        fields: [
          if (r == null)
            const AdminField('reg', 'Registration number', max: 64),
          AdminField.choice(
            'status',
            'Result',
            _statuses,
            initial: '${r?['status'] ?? 'FINISHED'}',
          ),
          time('netTime', 'Net (chip) time'),
          time('gunTime', 'Gun time (optional)'),
          rank('overallRank', 'Overall rank'),
          rank('genderRank', 'Gender rank'),
          rank('categoryRank', 'Age-group rank'),
          AdminField(
            'ageCategory',
            'Age group (optional)',
            min: 0,
            max: 24,
            initial: r?['ageCategory'],
          ),
        ],
        save: (v) {
          int? seconds(String key) {
            final text = '${v[key] ?? ''}';
            if (text.isEmpty) return null;
            return parseRaceTime(text) ??
                (throw const InputProblem(
                  'Enter times as H:MM:SS, such as 1:41:55.',
                ));
          }

          final net = seconds('netTime'), gun = seconds('gunTime');
          if (finished(v) && net == null && gun == null) {
            throw const InputProblem('A finisher needs a time.');
          }
          return _api.saveAdminResult(
            '${r?['registrationNumber'] ?? '${v['reg']}'.toUpperCase()}',
            {
              'status': v['status'],
              'netTimeSeconds': net,
              'gunTimeSeconds': gun,
              'overallRank': v['overallRank'],
              'genderRank': v['genderRank'],
              'categoryRank': v['categoryRank'],
              'ageCategory': '${v['ageCategory']}'.isEmpty
                  ? null
                  : v['ageCategory'],
            },
          );
        },
      ),
    );
    if (saved == null || !mounted) return;
    showSnack(context, 'Result saved.');
    await _load();
  }
}
