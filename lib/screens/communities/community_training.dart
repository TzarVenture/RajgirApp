import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/device_location.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../chat/person_avatar.dart';

typedef _Json = Map<String, dynamic>;

List<_Json> _rows(Object? v) => [
  for (final r in (v as List? ?? const [])) (r as Map).cast<String, dynamic>(),
];
DateTime? _t(Object? iso) => DateTime.tryParse('${iso ?? ''}')?.toLocal();
String _when(Object? start, Object? end) {
  final s = _t(start), e = _t(end);
  if (s == null) return '';
  return '${DateFormat('EEE d MMM, h:mm a').format(s)}${e == null ? '' : ' to ${DateFormat('h:mm a').format(e)}'}';
}

const _days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

(String, Color) _status(String s) => switch (s) {
  'PRESENT' => ('Present', AppTheme.successGreen),
  'LATE' => ('Late', AppTheme.warningOrange),
  'ABSENT' => ('Absent', AppTheme.errorRed),
  _ => ('Not yet', AppTheme.slateMuted),
};

/// Training attendance for a member (website: community page, Training). Check in at the ground
/// while a session is open; managers also get "Manage training".
class TrainingCard extends StatefulWidget {
  final String communityId;
  final bool canManage;
  const TrainingCard({
    super.key,
    required this.communityId,
    required this.canManage,
  });

  @override
  State<TrainingCard> createState() => _TrainingCardState();
}

class _TrainingCardState extends State<TrainingCard> {
  final _api = ApiClient();
  _Json? _d;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await _api.getTraining(widget.communityId);
      if (mounted) setState(() => _d = d);
    } catch (_) {
      if (mounted) setState(() => _d = const {});
    }
  }

  Future<void> _checkIn() async {
    setState(() => _checking = true);
    final fix = await currentFix(const Duration(seconds: 15));
    if (!mounted) return;
    if (fix == null) {
      setState(() => _checking = false);
      showSnack(
        context,
        'Turn on location and allow it for the app to check in.',
        error: true,
      );
      return;
    }
    try {
      final r = await _api.trainingCheckIn(
        widget.communityId,
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracy: fix.accuracy,
      );
      if (mounted) {
        showSnack(
          context,
          r['status'] == 'LATE'
              ? 'Checked in, marked late.'
              : 'Checked in. Have a good run!',
        );
      }
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null || d.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final open = (d['open'] as Map?)?.cast<String, dynamic>();
    final next = (d['next'] as Map?)?.cast<String, dynamic>();
    final slots = _rows(d['slots']);
    final total = (d['total'] as num?)?.toInt() ?? 0;
    final attended = (d['attended'] as num?)?.toInt() ?? 0;
    final openStatus = '${open?['status'] ?? 'NOT_YET'}';
    final marked =
        open != null && openStatus != 'NOT_YET' && openStatus != 'ABSENT';
    if (slots.isEmpty &&
        open == null &&
        next == null &&
        total == 0 &&
        !widget.canManage) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Training', style: text.titleMedium)),
                if (total > 0)
                  Flexible(
                    child: StatusPill(
                      '$attended of $total attended',
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
              ],
            ),
            if (slots.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                slots
                    .map(
                      (s) =>
                          '${_days[(s['weekday'] as num).toInt()]} ${s['start']}',
                    )
                    .join(' · '),
                style: text.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            if (open != null) ...[
              Text(
                'Open now: ${_when(open['startsAt'], open['endsAt'])}',
                style: text.bodyMedium,
              ),
              const SizedBox(height: 8),
              if (open['removed'] == true)
                Text(
                  'A manager removed your attendance for this session.',
                  style: TextStyle(color: AppTheme.errorRed),
                )
              else if (marked)
                StatusPill(
                  _status(openStatus).$1,
                  color: _status(openStatus).$2,
                  icon: Icons.check_rounded,
                )
              else if (d['locationSet'] != true)
                Text(
                  'The ground location is not set yet, so check-in is off.',
                  style: text.bodySmall,
                )
              else
                FilledButton.icon(
                  onPressed: _checking ? null : _checkIn,
                  icon: const Icon(Icons.where_to_vote_rounded, size: 18),
                  label: Text(
                    _checking ? 'Checking your location…' : 'Check in',
                  ),
                ),
              if (!marked && d['radiusM'] != null && d['locationSet'] == true)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Be within ${d['radiusM']} m of the ground.',
                    style: text.bodySmall,
                  ),
                ),
            ] else if (next != null)
              Text(
                'Next session: ${_when(next['startsAt'], next['endsAt'])}. '
                'Check-in opens ${DateFormat('h:mm a').format(_t(next['opensAt']) ?? DateTime.now())}.',
                style: text.bodyMedium,
              )
            else
              Text('No upcoming sessions.', style: text.bodySmall),
            if (_rows(d['history']).isNotEmpty) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showAppSheet<void>(
                    context,
                    title: 'My training',
                    builder: (_) => _History(rows: _rows(d['history'])),
                  ),
                  child: const Text('My attendance'),
                ),
              ),
            ],
            if (widget.canManage)
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        TrainingManageScreen(communityId: widget.communityId),
                  ),
                ).then((_) => _load()),
                icon: const Icon(Icons.event_note_rounded, size: 18),
                label: const Text('Manage training'),
              ),
          ],
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  final List<_Json> rows;
  const _History({required this.rows});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.6,
    ),
    child: ListView(
      shrinkWrap: true,
      children: [
        for (final r in rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_when(r['startsAt'], r['endsAt'])),
            trailing: StatusPill(
              _status('${r['status']}').$1,
              color: _status('${r['status']}').$2,
            ),
          ),
      ],
    ),
  );
}

/// Owner and admins: weekly days, one-off sessions, the register and each member's totals.
class TrainingManageScreen extends StatefulWidget {
  final String communityId;
  const TrainingManageScreen({super.key, required this.communityId});

  @override
  State<TrainingManageScreen> createState() => _TrainingManageScreenState();
}

class _TrainingManageScreenState extends State<TrainingManageScreen> {
  final _api = ApiClient();
  _Json? _r;
  String? _error;
  int _range = 30;

  String get _id => widget.communityId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _api.getTrainingReport(_id, days: _range);
      if (mounted) setState(() => (_r = r, _error = null));
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    if (await runWithSnack(context, action, success: done)) await _load();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Training'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Schedule'),
            Tab(text: 'Register'),
            Tab(text: 'Members'),
          ],
        ),
      ),
      body: _error != null
          ? Center(
              child: SingleChildScrollView(
                child: ErrorState(message: _error!, onRetry: _load),
              ),
            )
          : _r == null
          ? const SkeletonList()
          : TabBarView(children: [_schedule(), _register(), _members()]),
    ),
  );

  Widget _list(List<Widget> children) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: children,
    ),
  );

  // ---------------------------------------------------------------- schedule
  Widget _schedule() {
    final slots = _rows(_r!['slots']);
    final now = DateTime.now();
    final upcoming = _rows(_r!['sessions'])
        .where((s) => (_t(s['endsAt']) ?? now).isAfter(now))
        .toList()
        .reversed
        .toList();
    return _list([
      const GroupLabel('Every week'),
      if (slots.isEmpty)
        Text(
          'No weekly days yet.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      for (final s in slots)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.repeat_rounded),
          title: Text(
            '${_days[(s['weekday'] as num).toInt()]} ${s['start']} to ${s['end']}',
          ),
        ),
      OutlinedButton.icon(
        onPressed: () async {
          final saved = await showAppSheet<List<_Json>>(
            context,
            title: 'Weekly days',
            builder: (_) => _SlotsForm(slots: slots),
          );
          if (saved != null) {
            await _run(
              () => _api.setTrainingSchedule(_id, saved),
              'Weekly days saved.',
            );
          }
        },
        icon: const Icon(Icons.edit_calendar_rounded, size: 18),
        label: Text(slots.isEmpty ? 'Set weekly days' : 'Change weekly days'),
      ),
      const GroupLabel('Coming up'),
      if (upcoming.isEmpty)
        Text(
          'Nothing in the next two weeks.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      for (final s in upcoming)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            s['extra'] == true ? Icons.event_rounded : Icons.repeat_rounded,
          ),
          title: Text(
            _when(s['startsAt'], s['endsAt']),
            style: s['cancelled'] == true
                ? const TextStyle(decoration: TextDecoration.lineThrough)
                : null,
          ),
          subtitle: Text(
            [
              if (s['extra'] == true) 'One-off',
              if (s['cancelled'] == true) 'Cancelled',
            ].join(' · '),
          ),
          trailing: PopupMenuButton<String>(
            onSelected: (v) => _sessionAction(v, s),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'cancel',
                child: Text(
                  s['cancelled'] == true ? 'Restore' : 'Cancel session',
                ),
              ),
              if (s['extra'] == true)
                const PopupMenuItem(value: 'edit', child: Text('Change time')),
              if (s['extra'] == true)
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ),
      FilledButton.icon(
        onPressed: () => _editSession(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add a one-off session'),
      ),
    ]);
  }

  Future<void> _sessionAction(String v, _Json s) async {
    final sid = '${s['id']}';
    switch (v) {
      case 'cancel':
        final cancel = s['cancelled'] != true;
        await _run(
          () => _api.cancelTrainingSession(_id, sid, cancel),
          cancel ? 'Session cancelled.' : 'Session restored.',
        );
      case 'edit':
        await _editSession(s);
      case 'delete':
        if (await confirmDialog(
          context,
          title: 'Delete this session?',
          message: _when(s['startsAt'], s['endsAt']),
          confirm: 'Delete',
        )) {
          await _run(
            () => _api.deleteTrainingSession(_id, sid),
            'Session deleted.',
          );
        }
    }
  }

  Future<void> _editSession([_Json? s]) async {
    final body = await showAppSheet<_Json>(
      context,
      title: s == null ? 'One-off session' : 'Change time',
      builder: (_) =>
          _SessionForm(start: _t(s?['startsAt']), end: _t(s?['endsAt'])),
    );
    if (body == null) return;
    await _run(
      () => _api.saveTrainingSession(_id, body, sessionId: s?['id'] as String?),
      s == null ? 'Session added.' : 'Session changed.',
    );
  }

  // ---------------------------------------------------------------- register
  Map<String, _Json> get _people => {
    for (final m in _rows(_r!['members'])) '${m['userId']}': m,
  };

  Widget _register() {
    final now = DateTime.now();
    final past = _rows(_r!['sessions'])
        .where(
          (s) =>
              s['cancelled'] != true &&
              (_t(s['startsAt']) ?? now).isBefore(now),
        )
        .toList();
    return _list([
      _rangePicker(),
      if (past.isEmpty)
        const EmptyState(
          icon: Icons.fact_check_outlined,
          title: 'No sessions yet',
          message: 'Held sessions show here.',
        ),
      for (final s in past)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  _when(s['startsAt'], s['endsAt']),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${_rows(s['marks']).where((m) => m['status'] == 'PRESENT' || m['status'] == 'LATE').length}'
                  ' of ${_rows(s['marks']).length} present',
                ),
                children: [for (final m in _rows(s['marks'])) _markRow(s, m)],
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _markRow(_Json s, _Json m) {
    final person = _people['${m['userId']}'];
    final (label, color) = _status('${m['status']}');
    final here = m['status'] == 'PRESENT' || m['status'] == 'LATE';
    final name = '${person?['name'] ?? 'Member'}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: PersonAvatar(
        name: name,
        url: person?['avatarUrl'] as String?,
        radius: 16,
      ),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (m['markedAt'] != null)
            DateFormat('h:mm a').format(_t(m['markedAt'])!),
          if (m['byManager'] == true) 'by a manager',
          if ((m['note'] ?? '').toString().isNotEmpty) '${m['note']}',
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusPill(label, color: color),
          IconButton(
            tooltip: here ? 'Remove attendance' : 'Mark present',
            icon: Icon(
              here
                  ? Icons.person_remove_outlined
                  : Icons.person_add_alt_1_outlined,
              size: 20,
            ),
            onPressed: () async {
              final reason = await askText(
                context,
                title: here ? 'Remove $name?' : 'Mark $name present?',
                label: 'Reason',
                hint: here ? 'Was not at the ground' : 'Phone had no signal',
                submit: here ? 'Remove' : 'Mark present',
                min: 3,
                max: 200,
              );
              if (reason == null) return;
              await _run(
                () => _api.markTrainingAttendance(
                  _id,
                  '${s['id']}',
                  '${m['userId']}',
                  present: !here,
                  reason: reason,
                ),
                here ? 'Attendance removed.' : 'Marked present.',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _rangePicker() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SegmentedButton<int>(
      segments: const [
        ButtonSegment(value: 7, label: Text('7 days')),
        ButtonSegment(value: 30, label: Text('30 days')),
        ButtonSegment(value: 90, label: Text('90 days')),
      ],
      selected: {_range},
      onSelectionChanged: (v) {
        setState(() => (_range = v.first, _r = null));
        _load();
      },
    ),
  );

  // ---------------------------------------------------------------- members
  Widget _members() {
    final members = _rows(_r!['members'])
      ..sort(
        (a, b) => ((b['attended'] as num?) ?? 0).compareTo(
          (a['attended'] as num?) ?? 0,
        ),
      );
    return _list([
      _rangePicker(),
      if (members.isEmpty)
        const EmptyState(icon: Icons.groups_outlined, title: 'No members yet'),
      for (final m in members)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: PersonAvatar(
            name: '${m['name']}',
            url: m['avatarUrl'] as String?,
            radius: 18,
          ),
          title: Text(
            '${m['name']}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${m['attended']} of ${m['total']} sessions${(m['late'] ?? 0) > 0 ? ' · ${m['late']} late' : ''}',
          ),
          trailing: Text(
            (m['total'] ?? 0) == 0
                ? '-'
                : '${((m['attended'] as num) * 100 / (m['total'] as num)).round()}%',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
    ]);
  }
}

String _hm(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
TimeOfDay _tod(String hm) {
  final p = hm.split(':');
  return TimeOfDay(
    hour: int.tryParse(p.first) ?? 6,
    minute: int.tryParse(p.last) ?? 0,
  );
}

/// Weekly slots editor; pops the full list to save.
class _SlotsForm extends StatefulWidget {
  final List<_Json> slots;
  const _SlotsForm({required this.slots});

  @override
  State<_SlotsForm> createState() => _SlotsFormState();
}

class _SlotsFormState extends State<_SlotsForm> {
  late final List<_Json> _slots = [
    for (final s in widget.slots) {...s},
  ];

  Future<void> _time(_Json s, String key) async {
    final t = await showTimePicker(
      context: context,
      initialTime: _tod('${s[key]}'),
    );
    if (t != null) setState(() => s[key] = _hm(t));
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final s in _slots)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              DropdownButton<int>(
                value: (s['weekday'] as num).toInt(),
                items: [
                  for (var i = 0; i < 7; i++)
                    DropdownMenuItem(value: i, child: Text(_days[i])),
                ],
                onChanged: (v) => setState(() => s['weekday'] = v),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  onPressed: () => _time(s, 'start'),
                  child: Text('${s['start']}'),
                ),
              ),
              const Text('to'),
              Expanded(
                child: TextButton(
                  onPressed: () => _time(s, 'end'),
                  child: Text('${s['end']}'),
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                onPressed: () => setState(() => _slots.remove(s)),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      if (_slots.length < 14)
        OutlinedButton.icon(
          onPressed: () => setState(
            () => _slots.add({'weekday': 0, 'start': '06:00', 'end': '07:30'}),
          ),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add a day'),
        ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: () {
          if (_slots.any(
            (s) => '${s['end']}'.compareTo('${s['start']}') <= 0,
          )) {
            showSnack(
              context,
              'Each session must end after it starts.',
              error: true,
            );
            return;
          }
          Navigator.pop(context, [
            for (final s in _slots)
              {
                'weekday': s['weekday'],
                'start': s['start'],
                'end': s['end'],
                if (s['opensBeforeMin'] != null)
                  'opensBeforeMin': s['opensBeforeMin'],
                if (s['closesBeforeEndMin'] != null)
                  'closesBeforeEndMin': s['closesBeforeEndMin'],
              },
          ]);
        },
        child: const Text('Save weekly days'),
      ),
    ],
  );
}

/// One-off session: a date and start/end time; pops the request body.
class _SessionForm extends StatefulWidget {
  final DateTime? start, end;
  const _SessionForm({this.start, this.end});

  @override
  State<_SessionForm> createState() => _SessionFormState();
}

class _SessionFormState extends State<_SessionForm> {
  late DateTime _day =
      widget.start ?? DateTime.now().add(const Duration(days: 1));
  late TimeOfDay _start = widget.start == null
      ? const TimeOfDay(hour: 6, minute: 0)
      : TimeOfDay.fromDateTime(widget.start!);
  late TimeOfDay _end = widget.end == null
      ? const TimeOfDay(hour: 7, minute: 30)
      : TimeOfDay.fromDateTime(widget.end!);

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: _day,
            firstDate: DateTime.now(),
            lastDate: DateTime.now().add(const Duration(days: 90)),
          );
          if (d != null) setState(() => _day = d);
        },
        icon: const Icon(Icons.calendar_today_rounded, size: 18),
        label: Text(DateFormat('EEE d MMM yyyy').format(_day)),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _start,
                );
                if (t != null) setState(() => _start = t);
              },
              child: Text('Starts ${_start.format(context)}'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: _end,
                );
                if (t != null) setState(() => _end = t);
              },
              child: Text('Ends ${_end.format(context)}'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: () {
          if (_hm(_end).compareTo(_hm(_start)) <= 0) {
            showSnack(
              context,
              'The session must end after it starts.',
              error: true,
            );
            return;
          }
          Navigator.pop(context, {
            'date': DateFormat('yyyy-MM-dd').format(_day),
            'start': _hm(_start),
            'end': _hm(_end),
          });
        },
        child: const Text('Save session'),
      ),
    ],
  );
}
