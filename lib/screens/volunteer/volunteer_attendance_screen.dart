import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

typedef _Json = Map<String, dynamic>;

/// My attendance (website /dashboard/volunteer/attendance): a month of shifts and check-ins, the
/// month's totals, and correction requests for a missed check-in, a forgotten check-out or a wrong time.
class VolunteerAttendanceScreen extends StatefulWidget {
  const VolunteerAttendanceScreen({super.key});

  @override
  State<VolunteerAttendanceScreen> createState() =>
      _VolunteerAttendanceScreenState();
}

class _VolunteerAttendanceScreenState extends State<VolunteerAttendanceScreen> {
  static DateTime _nowIst() =>
      DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

  final _api = ApiClient();
  late DateTime _month = DateTime(_nowIst().year, _nowIst().month);
  String? _selectedDay;
  _Json? _data;
  String? _error;
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _key => DateFormat('yyyy-MM').format(_month);

  Future<void> _load() async {
    final seq = ++_loadSeq;
    final key = _key;
    setState(() => _error = null);
    try {
      final d = await _api.getVolunteerAttendance(month: key);
      if (!mounted || seq != _loadSeq) return;
      final today =
          '${d['today'] ?? DateFormat('yyyy-MM-dd').format(_nowIst())}';
      final rows = (d['rows'] as List? ?? const []);
      final days = rows
          .whereType<Map>()
          .map((r) => '${r['day'] ?? ''}')
          .where((x) => x.isNotEmpty)
          .toSet();
      final inMonth = today.startsWith(key);
      String? nextSelected = _selectedDay;
      if (nextSelected == null || !nextSelected.startsWith(key)) {
        if (inMonth && days.contains(today)) {
          nextSelected = today;
        } else if (days.isNotEmpty) {
          final sorted = days.toList()..sort();
          nextSelected = sorted.first;
        } else if (inMonth) {
          nextSelected = today;
        } else {
          nextSelected = null;
        }
      }
      setState(() {
        _data = d;
        _selectedDay = nextSelected;
      });
    } catch (e) {
      if (mounted && seq == _loadSeq) setState(() => _error = errorText(e));
    }
  }

  void _shift(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
      _selectedDay = null;
      _data = null;
    });
    _load();
  }

  void _goToToday() {
    final now = _nowIst();
    setState(() {
      _month = DateTime(now.year, now.month);
      _selectedDay = DateFormat('yyyy-MM-dd').format(now);
      _data = null;
    });
    _load();
  }

  static Color _stateColor(String state) => switch (state) {
    'COMPLETED' => AppTheme.successGreen,
    'ON_DUTY' => AppTheme.crimsonPrimary,
    'NO_CHECKOUT' => AppTheme.warningOrange,
    'NOT_ARRIVED' => AppTheme.stupaGoldDark,
    'MISSED' => AppTheme.errorRed,
    _ => AppTheme.slateMuted,
  };

  static String _stateLabel(String state) => switch (state) {
    'COMPLETED' => 'Done',
    'ON_DUTY' => 'On duty',
    'NO_CHECKOUT' => 'No check-out',
    'NOT_ARRIVED' => 'Not arrived',
    'MISSED' => 'Missed',
    _ => 'Upcoming',
  };

  static DateTime? _t(Object? iso) =>
      DateTime.tryParse('${iso ?? ''}')?.toLocal();
  static String _clock(Object? iso) {
    final t = _t(iso);
    return t == null ? '--' : DateFormat('h:mm a').format(t);
  }

  Future<void> _requestFix(_Json row) async {
    final records = (row['attendance'] as List? ?? const [])
        .whereType<Map>()
        .map((a) => a.cast<String, dynamic>())
        .toList();
    final record = records.isEmpty ? null : records.last;
    final start =
        _t(record?['checkInAt']) ?? _t(row['startsAt']) ?? DateTime.now();
    final end =
        _t(record?['checkOutAt']) ??
        _t(row['endsAt']) ??
        start.add(const Duration(hours: 4));
    final sent = await showAppSheet<bool>(
      context,
      title: record == null ? 'Missed check-in' : 'Fix my times',
      builder: (_) => _FixForm(
        station: '${row['station'] ?? ''}',
        checkIn: start,
        checkOut: end,
        send: (inAt, outAt, reason) => _api.requestAttendanceCorrection(
          shiftId: record == null ? row['shiftId'] as String? : null,
          attendanceId: record?['id'] as String?,
          checkInAt: inAt,
          checkOutAt: outAt,
          reason: reason,
        ),
      ),
    );
    if (sent == true) {
      if (mounted) showSnack(context, 'Sent to the volunteer desk.');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      appBar: AppBar(title: const Text('My attendance')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Previous month',
                  onPressed: () => _shift(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    DateFormat('MMMM yyyy').format(_month),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Next month',
                  onPressed: () => _shift(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_error != null)
              ErrorState(message: _error!, onRetry: _load)
            else if (d == null)
              const SkeletonList(count: 3, height: 90)
            else
              ..._content(d),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(_Json d) {
    final s = (d['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rows = (d['rows'] as List? ?? const [])
        .whereType<Map>()
        .map((r) => r.cast<String, dynamic>())
        .toList();
    final requests = (d['requests'] as List? ?? const [])
        .whereType<Map>()
        .map((r) => r.cast<String, dynamic>())
        .toList();
    final today = '${d['today'] ?? DateFormat('yyyy-MM-dd').format(_nowIst())}';
    final inMonth = today.startsWith(_key);
    final noCheckout = (s['noCheckout'] as num?)?.toInt() ?? 0;
    final byDay = <String, List<_Json>>{};
    for (final r in rows) {
      final dayKey = '${r['day'] ?? ''}';
      if (dayKey.isEmpty) continue;
      (byDay[dayKey] ??= []).add(r);
    }
    final selectedRows = _selectedDay == null
        ? const <_Json>[]
        : (byDay[_selectedDay!] ?? const <_Json>[]);

    Widget stat(String v, String l, Color c) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: AppTheme.cardDecoration,
        child: Column(
          children: [
            Text(
              v,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: c,
              ),
            ),
            Text(
              l,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
    return [
      if (!inMonth)
        Align(
          alignment: Alignment.center,
          child: TextButton.icon(
            onPressed: _goToToday,
            icon: const Icon(Icons.today_rounded, size: 16),
            label: const Text('Back to this month'),
          ),
        ),
      Row(
        children: [
          stat('${s['present'] ?? 0}', 'Present', AppTheme.successGreen),
          const SizedBox(width: 6),
          stat('${s['late'] ?? 0}', 'Late', AppTheme.warningOrange),
          const SizedBox(width: 6),
          stat('${s['absent'] ?? 0}', 'Absent', AppTheme.errorRed),
          const SizedBox(width: 6),
          stat('${s['hours'] ?? 0}', 'Hours', AppTheme.obsidianHeadings),
          const SizedBox(width: 6),
          stat('${d['totalHours'] ?? 0}', 'Total h', AppTheme.crimsonPrimary),
        ],
      ),
      if (noCheckout > 0) ...[
        const SizedBox(height: 12),
        StatusCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: AppTheme.warningOrange,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'You are still checked in after your shift ended',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Check out from your shift screen. If you forget, you are checked out at the shift end time; send a correction below if needed.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      _calendarCard(today, byDay),
      const SizedBox(height: 10),
      Wrap(
        spacing: 12,
        runSpacing: 6,
        children: [
          for (final st in const [
            'COMPLETED',
            'ON_DUTY',
            'NO_CHECKOUT',
            'NOT_ARRIVED',
            'MISSED',
            'UPCOMING',
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _stateColor(st),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  _stateLabel(st),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
        ],
      ),
      if (_selectedDay != null) ...[
        Builder(
          builder: (_) {
            final parsed = DateTime.tryParse(_selectedDay!);
            return GroupLabel(
              parsed == null
                  ? _selectedDay!
                  : DateFormat('EEEE, d MMMM').format(parsed),
            );
          },
        ),
        if (selectedRows.isEmpty)
          const EmptyState(
            icon: Icons.event_available_outlined,
            title: 'No shifts on this day',
            message:
                'Tap a highlighted day on the calendar to inspect its shifts.',
          )
        else
          for (final r in selectedRows) _row(r),
      ],
      const GroupLabel('All shifts this month'),
      if (rows.isEmpty)
        const EmptyState(
          icon: Icons.event_busy_outlined,
          title: 'Nothing this month',
          message: 'Your shifts and check-ins show here.',
        ),
      for (final r in rows) _row(r),
      if (requests.isNotEmpty) ...[
        const GroupLabel('My correction requests'),
        for (final q in requests) _request(q),
      ],
    ];
  }

  Widget _calendarCard(String today, Map<String, List<_Json>> byDay) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leadingBlanks = first.weekday - 1; // Mon = 1 -> 0 blanks
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.inputFill,
              border: Border(bottom: BorderSide(color: AppTheme.borderLight)),
            ),
            child: Row(
              children: [
                for (final w in weekdays)
                  Expanded(
                    child: Text(
                      w,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.92,
            ),
            itemBuilder: (_, idx) {
              final dayNum = idx - leadingBlanks + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return Container(
                  decoration: BoxDecoration(
                    color: AppTheme.inputFill.withValues(alpha: 0.35),
                    border: Border(
                      right: BorderSide(
                        color: AppTheme.borderLight,
                        width: 0.5,
                      ),
                      bottom: BorderSide(
                        color: AppTheme.borderLight,
                        width: 0.5,
                      ),
                    ),
                  ),
                );
              }
              final key =
                  '${_month.year}-${_month.month.toString().padLeft(2, '0')}-${dayNum.toString().padLeft(2, '0')}';
              final dayRows = byDay[key] ?? const <_Json>[];
              final isToday = key == today;
              final isSelected = key == _selectedDay;
              return InkWell(
                onTap: () => setState(() => _selectedDay = key),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.crimsonPrimary.withValues(alpha: 0.08)
                        : Colors.transparent,
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.crimsonPrimary
                          : AppTheme.borderLight,
                      width: isSelected ? 1.2 : 0.4,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isToday
                              ? AppTheme.crimsonPrimary
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$dayNum',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isToday || isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isToday
                                ? Colors.white
                                : AppTheme.obsidianHeadings,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (dayRows.isNotEmpty)
                        Wrap(
                          spacing: 2,
                          runSpacing: 2,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final r in dayRows.take(3))
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: _stateColor('${r['state'] ?? ''}'),
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _row(_Json r) {
    final state = '${r['state'] ?? ''}';
    final (label, color) = switch (state) {
      'COMPLETED' => (
        r['late'] == true ? 'Done · late' : 'Done',
        AppTheme.successGreen,
      ),
      'ON_DUTY' => ('On duty', AppTheme.crimsonPrimary),
      'NO_CHECKOUT' => ('No check-out', AppTheme.warningOrange),
      'MISSED' => ('Missed', AppTheme.errorRed),
      'NOT_ARRIVED' => ('Not arrived', AppTheme.warningOrange),
      _ => ('Upcoming', AppTheme.slateMuted),
    };
    final day = DateTime.tryParse('${r['day'] ?? ''}');
    final canFix =
        r['pendingRequest'] != true &&
        (state == 'MISSED' ||
            state == 'NOT_ARRIVED' ||
            state == 'NO_CHECKOUT' ||
            state == 'COMPLETED' ||
            (r['autoCheckedOut'] == true));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${day == null ? '' : DateFormat('EEE d MMM').format(day)} · ${r['station'] ?? ''}',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: StatusPill(label, color: color)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (r['startsAt'] != null)
                  'Shift ${_clock(r['startsAt'])} to ${_clock(r['endsAt'])}',
                if (r['role'] != null) '${r['role']}',
              ].join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 2),
            Text(
              'In ${_clock(r['checkInAt'])} · Out ${_clock(r['checkOutAt'])} · ${r['hours'] ?? 0} h'
              '${r['autoCheckedOut'] == true ? ' · checked out automatically' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (r['pendingRequest'] == true)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Correction requested',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.warningOrange,
                  ),
                ),
              )
            else if (canFix)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => _requestFix(r),
                  child: Text(
                    state == 'MISSED'
                        ? 'I was there: request check-in'
                        : 'Request a correction',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _request(_Json q) {
    final status = '${q['status'] ?? 'PENDING'}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(switch ('${q['kind']}') {
                    'MISSED_CHECK_IN' => 'Missed check-in',
                    'MISSED_CHECK_OUT' => 'Forgotten check-out',
                    _ => 'Wrong time',
                  }, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                StatusPill(
                  switch (status) {
                    'APPROVED' => 'Approved',
                    'REJECTED' => 'Not approved',
                    _ => 'Waiting',
                  },
                  color: switch (status) {
                    'APPROVED' => AppTheme.successGreen,
                    'REJECTED' => AppTheme.errorRed,
                    _ => AppTheme.warningOrange,
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${q['station'] ?? ''} · ${_clock(q['requestedCheckIn'])} to ${_clock(q['requestedCheckOut'])}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Text(
              '${q['reason'] ?? ''}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if ('${q['decisionNote'] ?? ''}'.isNotEmpty)
              Text(
                'Desk: ${q['decisionNote']}',
                style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
              ),
          ],
        ),
      ),
    );
  }
}

class _FixForm extends StatefulWidget {
  final String station;
  final DateTime checkIn, checkOut;
  final Future<void> Function(DateTime inAt, DateTime outAt, String reason)
  send;
  const _FixForm({
    required this.station,
    required this.checkIn,
    required this.checkOut,
    required this.send,
  });

  @override
  State<_FixForm> createState() => _FixFormState();
}

class _FixFormState extends State<_FixForm> {
  late DateTime _in = widget.checkIn, _out = widget.checkOut;
  final _reason = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isIn) async {
    final base = isIn ? _in : _out;
    final day = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime.now().subtract(const Duration(days: 120)),
      lastDate: DateTime.now(),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null) return;
    final v = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    setState(() => isIn ? _in = v : _out = v);
  }

  Future<void> _submit() async {
    final reason = _reason.text.trim();
    if (reason.length < 5) {
      showSnack(
        context,
        'Say what happened (at least 5 characters).',
        error: true,
      );
      return;
    }
    if (!_out.isAfter(_in)) {
      showSnack(context, 'Check-out must be after check-in.', error: true);
      return;
    }
    setState(() => _sending = true);
    final ok = await runWithSnack(
      context,
      () => widget.send(_in, _out, reason),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('EEE d MMM, h:mm a');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.station, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _pick(true),
          icon: const Icon(Icons.login_rounded, size: 18),
          label: Text('Arrived: ${fmt.format(_in)}'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _pick(false),
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: Text('Left: ${fmt.format(_out)}'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'What happened?'),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: Text(_sending ? 'Sending…' : 'Send to the volunteer desk'),
        ),
      ],
    );
  }
}
