import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show dayKey;
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'admin_charts.dart';
import 'admin_widgets.dart';

List<Json> _rows(Object? list) => [
  for (final r in (list as List?) ?? const [])
    (r as Map).cast<String, dynamic>(),
];

Json _map(Object? map) => ((map as Map?) ?? const {}).cast<String, dynamic>();

num _num(Object? value) => (value as num?) ?? 0;

/// Money taken over a period, where it came from, and what runners pay.
class AdminRevenueTab extends StatefulWidget {
  const AdminRevenueTab({super.key});

  @override
  State<AdminRevenueTab> createState() => _AdminRevenueTabState();
}

class _AdminRevenueTabState extends State<AdminRevenueTab> {
  static const _ranges = {
    '7d': '7 days',
    '30d': '30 days',
    '90d': '90 days',
    '12m': '12 months',
    'all': 'All time',
  };
  static const _steps = {
    'daily': 'By day',
    'weekly': 'By week',
    'monthly': 'By month',
  };

  Map<String, String> _query = const {'range': '30d'};
  Json? _data;
  String? _error;
  String? _step;
  bool _loading = true;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final data = await ApiClient().getAdminPaymentAnalytics(_query);
      if (!mounted || request != _request) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted && request == _request) {
        setState(() {
          _error = errorText(e);
          _loading = false;
        });
      }
    }
  }

  void _choose(Map<String, String> query) {
    setState(() {
      _query = query;
      _step = null;
      _loading = true;
    });
    _load();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (range == null || !mounted) return;
    if (range.duration.inDays > 731) {
      showSnack(context, 'Choose at most two years.', error: true);
      return;
    }
    _choose({'from': dayKey(range.start), 'to': dayKey(range.end)});
  }

  /// "12% more than before", or nothing when there is nothing to compare with.
  String? _change(Object? percent) {
    if (percent is! num) return null;
    if (percent == 0) return 'Same as the period before';
    final p = percent.abs();
    final text = p == p.roundToDouble() ? '${p.toInt()}' : p.toStringAsFixed(1);
    return '$text% ${percent > 0 ? 'more' : 'less'} than the period before';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final r in _ranges.entries)
                ChoiceChip(
                  label: Text(r.value),
                  selected: _query['range'] == r.key,
                  onSelected: (_) => _choose({'range': r.key}),
                ),
              ChoiceChip(
                label: Text(
                  _query['from'] == null
                      ? 'Choose dates'
                      : '${formatDay(_query['from'])} to ${formatDay(_query['to'])}',
                ),
                selected: _query['from'] != null,
                onSelected: (_) => _pickDates(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const SkeletonList(count: 4)
          else if (_error != null)
            ErrorState(message: _error!, onRetry: _load)
          else if (data != null)
            ..._report(data),
        ],
      ),
    );
  }

  List<Widget> _report(Json data) {
    final text = Theme.of(context).textTheme;
    final range = _map(data['range']);
    final totals = _map(data['totals']);
    final change = _map(data['change']);
    final series = _map(data['series']);
    final registrations = _map(data['registrations']);
    final stats = _map(data['stats']);
    final days = asInt(range['days']);
    final steps = {
      for (final s in _steps.entries)
        if (series[s.key] is List) s.key: s.value,
    };
    final usual = days <= 31
        ? 'daily'
        : days <= 120
        ? 'weekly'
        : 'monthly';
    final step =
        _step ??
        (steps.containsKey(usual) ? usual : steps.keys.firstOrNull ?? usual);
    final points = _rows(series[step]);
    final changed = _change(change['captured']);
    String money(Object? v) => formatInr(_num(v));

    Widget section(String title, String? note, Widget child) => Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: text.titleLarge),
          if (note != null) Text(note, style: text.bodySmall),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );

    Widget facts(Map<String, String> rows) => StatusCard(
      child: Column(
        children: [
          for (final r in rows.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              // A long amount moves below its label instead of breaking.
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Text(r.key),
                    Text(
                      r.value,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    return [
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Received', style: text.bodySmall),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(totals['captured']), style: text.headlineLarge),
            ),
            Text(
              adminFacts([
                '${asInt(totals['capturedCount'])} payments',
                changed,
              ]),
              style: text.bodySmall,
            ),
          ],
        ),
      ),
      section(
        'Over time',
        'Money received. Tap a bar for its amount.',
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (steps.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final s in steps.entries)
                        ChoiceChip(
                          label: Text(s.value),
                          selected: s.key == step,
                          onSelected: (_) => setState(() => _step = s.key),
                        ),
                    ],
                  ),
                ),
              TimeBars(
                key: ValueKey('$_query $step'),
                points: [
                  for (final p in points)
                    (
                      label: '${p['label'] ?? formatDay(p['start'])}',
                      value: _num(p['revenue']),
                      note: adminFacts([
                        '${asInt(p['count'])} payments',
                        if (_num(p['refunded']) > 0)
                          '${money(p['refunded'])} refunded',
                      ]),
                    ),
                ],
                format: formatInr,
              ),
            ],
          ),
        ),
      ),
      section(
        'What it is made of',
        null,
        facts({
          'Kept by the organisers, before GST': money(
            totals['organiserRevenueExGst'],
          ),
          'GST to pay': money(totals['gst']),
          'Passed on to tourism partners': money(totals['partnerPassThrough']),
          'Refunded':
              '${money(totals['refunded'])} (${asInt(totals['refundedCount'])}, '
              '${_num(totals['refundRatePct']).toStringAsFixed(1)}%)',
          'Not paid yet':
              '${money(totals['pending'])} (${asInt(totals['pendingCount'])})',
        }),
      ),
      for (final (title, key) in const [
        ('Where it came from', 'bySource'),
        ('How people paid', 'byMethod'),
        ('By race', 'byCategory'),
        ('By payment status', 'byStatus'),
      ])
        if (_rows(data[key]).isNotEmpty)
          section(
            title,
            null,
            RankedBars(
              rows: [
                for (final r in _rows(data[key]))
                  (
                    label: '${r['label'] ?? adminLabel(r['status'])}',
                    value: _num(r['amount']),
                    note: r['count'] == null
                        ? null
                        : '${asInt(r['count'])} payments',
                  ),
              ],
              format: formatInr,
            ),
          ),
      section(
        'Registrations',
        null,
        facts({
          'Runners registered': '${asInt(registrations['count'])}',
          'Paid in total': money(registrations['net']),
          'Average per runner': money(registrations['averageNet']),
          'From add-ons': money(registrations['addOns']),
          'Given as discounts': money(registrations['discounts']),
        }),
      ),
      if (_rows(registrations['byCategory']).isNotEmpty)
        section(
          'Runners by race',
          null,
          RankedBars(
            rows: [
              for (final r in _rows(registrations['byCategory']))
                (
                  label: adminFacts([r['label'], r['title']]),
                  value: _num(r['count']),
                  note: money(r['net']),
                ),
            ],
            format: (v) => '${v.toInt()}',
          ),
        ),
      if (asInt(stats['count']) > 0)
        section(
          'Size of a payment',
          'Median: half of the payments are smaller and half are larger. '
              'It is less affected by a few large payments than the average.',
          facts({
            'Average': money(stats['mean']),
            'Median': money(stats['median']),
            if (((stats['modes'] as List?) ?? const []).isNotEmpty)
              'Most common':
                  '${(stats['modes'] as List).take(3).map((m) => formatInr(m as num)).join(', ')} '
                  '(${asInt(stats['modeCount'])} times)',
            'Smallest and largest':
                '${money(stats['min'])} to ${money(stats['max'])}',
            'Middle half': '${money(stats['p25'])} to ${money(stats['p75'])}',
            '9 in 10 are below': money(stats['p90']),
            'Typical distance from the average': money(stats['stdDev']),
          }),
        ),
    ];
  }
}

const _methods = {
  'MANUAL': 'Recorded by hand',
  'UPI': 'UPI',
  'BANK_TRANSFER': 'Bank transfer',
  'CASH': 'Cash',
  'CARD': 'Card',
  'CHEQUE': 'Cheque',
};

/// The payments ledger.
class AdminPaymentsTab extends StatefulWidget {
  const AdminPaymentsTab({super.key});

  @override
  State<AdminPaymentsTab> createState() => _AdminPaymentsTabState();
}

class _AdminPaymentsTabState extends AdminState<AdminPaymentsTab> {
  static bool _is(Json r, String status) =>
      '${r['status'] ?? 'PENDING'}' == status;

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Payments',
        load: () => api.getAdminPayments(limit: 500),
        empty: 'No payments yet',
        note: 'A record of payments, 500 newest. Changing a status here does not move any money.',
        searchHint: 'Name, email, registration or reference',
        search: (r) => [
          r['payerName'],
          r['payerEmail'],
          r['registrationNumber'],
          r['referenceCode'],
        ],
        filters: {
          'All': (_) => true,
          'Received': (r) => _is(r, 'CAPTURED'),
          'Not received': (r) => !_is(r, 'CAPTURED') && !_is(r, 'REFUNDED'),
          'Refunded': (r) => _is(r, 'REFUNDED'),
        },
        header: (rows) => AdminFigures([
          (
            label: 'Received',
            value: formatInr(
              rows
                  .where((r) => _is(r, 'CAPTURED'))
                  .fold<num>(0, (sum, r) => sum + _num(r['amount'])),
            ),
            onTap: null,
          ),
          (
            label: 'Not received yet',
            value:
                '${rows.where((r) => !_is(r, 'CAPTURED') && !_is(r, 'REFUNDED')).length}',
            onTap: null,
          ),
        ]),
        actions: [adminAction('Record a payment', _create, primary: true)],
        export: (
          name: 'payments',
          header: const [
            'Date',
            'Name',
            'Email',
            'Registration number',
            'Distance',
            'Amount',
            'Method',
            'Status',
            'Reference',
            'Notes',
          ],
          row: (r) => [
            formatInstant(r['createdAt']),
            r['payerName'],
            r['payerEmail'],
            r['registrationNumber'],
            r['distance'],
            r['amount'],
            r['method'],
            r['status'],
            r['referenceCode'],
            r['notes'],
          ],
        ),
        card: _payment,
      ),
    ],
  );

  Widget _payment(Json r) {
    final status = '${r['status'] ?? 'PENDING'}';
    void mark(String next, String verb) => confirmRun(
      'Mark as $verb?',
      'This only changes the record. It does not move any money.',
      'Mark as $verb',
      () => api.updateAdminPaymentStatus('${r['id']}', next),
      'Payment marked as $verb.',
    );
    return AdminCard(
      title:
          '${formatInr(_num(r['amount']))} from ${r['payerName'] ?? r['payerEmail'] ?? 'unknown'}',
      status: status,
      facts: adminFacts([
        adminLabel(r['method']),
        r['distance'],
        r['registrationNumber'],
        r['payerEmail'],
        r['referenceCode'],
        formatInstant(r['createdAt']),
      ]),
      body: '${r['notes'] ?? ''}',
      actions: [
        if (status != 'CAPTURED' && status != 'REFUNDED')
          adminAction('Mark as received', () => mark('CAPTURED', 'received')),
        if (status == 'CAPTURED')
          adminAction('Mark as refunded', () => mark('REFUNDED', 'refunded')),
      ],
    );
  }

  void _create() => form(
    'Record a payment',
    AdminForm(
      submit: 'Record payment',
      intro: 'For money that reached the organisers outside the app.',
      fields: const [
        AdminField('payerName', 'Paid by', max: 120),
        AdminField('payerEmail', 'Email', max: 160, email: true),
        AdminField.number('amount', 'Amount (₹)', 1, 10000000),
        AdminField.choice('method', 'How', _methods, initial: 'MANUAL'),
        AdminField(
          'registrationNumber',
          'Registration number (optional)',
          min: 0,
          max: 64,
        ),
        AdminField('distance', 'Distance (optional)', min: 0, max: 32),
        AdminField('referenceCode', 'Reference (optional)', min: 0, max: 80),
        AdminField('notes', 'Notes (optional)', min: 0, max: 300, lines: 2),
      ],
      save: api.createAdminPayment,
    ),
    'Payment recorded.',
  );
}

/// Lists to hand to the expo desk and suppliers.
class AdminReportsTab extends StatefulWidget {
  const AdminReportsTab({super.key});

  @override
  State<AdminReportsTab> createState() => _AdminReportsTabState();
}

class _AdminReportsTabState extends State<AdminReportsTab> {
  static const _sizes = ['XXS', 'XS', 'S', 'M', 'L', 'XL', 'XXL', '3XL', '4XL'];
  late Future<List<Json>> _runners = ApiClient().getAdminRunners();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _runners,
    builder: (context, snap) {
      if (snap.hasError) {
        return ErrorState(
          message: errorText(snap.error!),
          onRetry: () =>
              setState(() => _runners = ApiClient().getAdminRunners()),
        );
      }
      final all = snap.data;
      if (all == null) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: SkeletonList(count: 3),
        );
      }
      final shirts = <String, int>{};
      for (final r in all) {
        final size = '${r['tshirtSize'] ?? 'Not given'}';
        shirts[size] = (shirts[size] ?? 0) + 1;
      }
      int place(String size) {
        final i = _sizes.indexOf(size);
        return i < 0 ? _sizes.length : i;
      }

      final sizes = shirts.keys.toList()
        ..sort((a, b) => place(a).compareTo(place(b)));
      final waiting = all.where((r) => r['kitCollectedAt'] == null).toList();
      const header = [
        'Registration number',
        'Name',
        'Bib',
        'Distance',
        'T-shirt',
        'Phone',
        'Email',
      ];
      List<Object?> row(Json r) => [
        r['registrationNumber'],
        r['fullName'],
        r['bibNumber'],
        r['distance'],
        r['tshirtSize'],
        r['phone'],
        r['email'],
      ];
      Widget report(String title, String facts, VoidCallback save) => AdminCard(
        title: title,
        facts: facts,
        actions: [adminAction('Save as CSV', save, primary: true)],
      );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          report(
            'Runner list',
            '${all.length} runners with bib, distance and contact',
            () => saveAdminCsv(context, 'runner-list', header, all.map(row)),
          ),
          report(
            'Kits still to collect',
            '${waiting.length} runners',
            () => saveAdminCsv(
              context,
              'kits-to-collect',
              header,
              waiting.map(row),
            ),
          ),
          report(
            'T-shirt sizes',
            'Totals per size, for the supplier',
            () => saveAdminCsv(context, 't-shirt-sizes', const [
              'Size',
              'Runners',
            ], sizes.map((s) => [s, shirts[s]])),
          ),
          if (sizes.isNotEmpty) ...[
            const SizedBox(height: 12),
            RankedBars(
              rows: [
                for (final s in sizes)
                  (label: s, value: shirts[s]!, note: null),
              ],
              format: (v) => '$v',
            ),
          ],
        ],
      );
    },
  );
}

/// Race categories: price, places, start time and when registration is open.
class AdminEventsTab extends StatefulWidget {
  const AdminEventsTab({super.key});

  @override
  State<AdminEventsTab> createState() => _AdminEventsTabState();
}

class _AdminEventsTabState extends AdminState<AdminEventsTab> {
  List<Json> _races = const [];

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Races',
        load: () async => _races = await api.getAdminEvents(),
        card: _event,
        empty: 'No races yet',
        actions: [adminAction('Add race', _edit, primary: true)],
      ),
    ],
  );

  /// What runners see now, and whether they can register.
  (String, bool) _state(Json e) {
    final now = DateTime.now();
    final opens = DateTime.tryParse('${e['registrationOpensAt']}');
    final closes = DateTime.tryParse('${e['registrationClosesAt']}');
    if (e['isActive'] == false) return ('Paused', false);
    if (opens != null && opens.isAfter(now)) {
      return ('Opens ${formatInstant(e['registrationOpensAt'])}', false);
    }
    if (closes != null && !closes.isAfter(now)) {
      return ('Registration closed', false);
    }
    if (asInt(e['registrationsCount']) >= asInt(e['capacity'])) {
      return ('Full', false);
    }
    return ('Open', true);
  }

  Widget _event(Json e) {
    final count = asInt(e['registrationsCount']);
    final left = asInt(e['capacity']) - count;
    final (state, open) = _state(e);
    final closes = formatInstant(e['registrationClosesAt']);
    return AdminCard(
      title: '${e['distance']} · ${e['title']}',
      status: state,
      statusColor: open ? AppTheme.successGreen : AppTheme.slateMuted,
      image: '${e['imageUrl'] ?? ''}',
      facts: adminFacts([
        formatInr(_num(e['fee'])),
        'Starts ${e['startTime']}',
        '$count of ${e['capacity']} places taken, ${left < 0 ? 0 : left} left',
        '${e['minAge']} years and over',
        if (open && closes.isNotEmpty) 'Closes $closes',
      ]),
      body: ((e['perks'] as List?) ?? const []).join(', '),
      actions: [
        // The server refuses to delete a race that has registrations.
        if (count == 0)
          adminAction(
            'Delete',
            () => confirmRun(
              'Delete ${e['distance']}?',
              'Runners will no longer see this race.',
              'Delete',
              () => api.deleteAdminEvent('${e['id']}'),
              'Race deleted.',
            ),
          ),
        adminAction('Edit', () => _edit(e)),
      ],
    );
  }

  void _edit([Json? e]) {
    Object? v(String key, [Object? fallback]) => e?[key] ?? fallback;
    final perks = (e?['perks'] as List?) ?? const [];
    form(
      e == null ? 'Add race' : 'Edit ${e['distance']}',
      AdminForm(
        submit: 'Save',
        fields: [
          AdminField(
            'distance',
            'Distance, such as 21.1 KM',
            max: 32,
            initial: v('distance'),
          ),
          AdminField('title', 'Title', max: 80, initial: v('title')),
          AdminField.number('fee', 'Fee (₹)', 0, 1000000, initial: v('fee')),
          AdminField.number(
            'capacity',
            'Places',
            1,
            1000000,
            initial: v('capacity'),
          ),
          AdminField.number(
            'minAge',
            'Youngest age',
            0,
            100,
            initial: v('minAge', 18),
          ),
          AdminField(
            'startTime',
            'Start time, such as 05:30',
            pattern: r'^([01]\d|2[0-3]):[0-5]\d$',
            problem: 'Use HH:MM in 24-hour time',
            initial: v('startTime'),
          ),
          AdminField.number(
            'cutoffMinutes',
            'Time limit in minutes',
            1,
            1440,
            initial: v('cutoffMinutes'),
          ),
          AdminField.dateTime(
            'registrationOpensAt',
            'Registration opens (India time)',
            initial: v('registrationOpensAt'),
            hint: 'Leave empty to open now.',
          ),
          AdminField.dateTime(
            'registrationClosesAt',
            'Registration closes (India time)',
            initial: v('registrationClosesAt'),
            hint: 'Leave empty to stay open until paused or full.',
          ),
          AdminField(
            'terrain',
            'Terrain (optional)',
            min: 0,
            max: 120,
            initial: v('terrain'),
          ),
          AdminField(
            'description',
            'Description (optional)',
            min: 0,
            max: 500,
            lines: 3,
            initial: v('description'),
          ),
          AdminField(
            'imageUrl',
            'Picture address (optional)',
            min: 0,
            max: 500,
            initial: v('imageUrl'),
            pattern: r'^(https://\S+|/images/\S+)?$',
            problem: 'Start with https:// or /images/',
          ),
          for (var i = 0; i < 3; i++)
            AdminField(
              'perk$i',
              'Perk ${i + 1} (optional)',
              min: 0,
              max: 160,
              initial: i < perks.length ? perks[i] : '',
            ),
          AdminField.toggle(
            'isTimed',
            'Chip timed',
            initial: e?['isTimed'] != false,
          ),
          AdminField.toggle(
            'isActive',
            'Shown to runners as open',
            initial: e?['isActive'] != false,
          ),
        ],
        save: (values) => _save(e, values),
      ),
      'Race saved.',
    );
  }

  Future<void> _save(Json? e, Json values) async {
    final opens = DateTime.tryParse('${values['registrationOpensAt']}');
    final closes = DateTime.tryParse('${values['registrationClosesAt']}');
    if (opens != null && closes != null && !closes.isAfter(opens)) {
      throw const InputProblem('Registration must close after it opens.');
    }
    final distance = '${values['distance']}';
    final renamed = distance != '${e?['distance']}';
    // The server saves by distance, so an existing one would be overwritten without a warning.
    if (renamed &&
        _races.any(
          (r) =>
              r['id'] != e?['id'] &&
              '${r['distance']}'.toLowerCase() == distance.toLowerCase(),
        )) {
      throw InputProblem('There is already a race for $distance.');
    }
    await api.upsertAdminEvent({
      for (final v in values.entries)
        if (!v.key.startsWith('perk')) v.key: v.value == '' ? null : v.value,
      if (e?['id'] != null && renamed) 'id': e!['id'],
      'perks': [
        for (var i = 0; i < 3; i++)
          if ('${values['perk$i']}'.isNotEmpty) values['perk$i'],
      ],
    });
  }
}
