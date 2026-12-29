import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

/// Tasks the volunteer desk gave this volunteer, their station or their shifts. Loads itself.
class VolunteerTasksCard extends StatefulWidget {
  const VolunteerTasksCard({super.key});

  @override
  State<VolunteerTasksCard> createState() => _VolunteerTasksCardState();
}

class _VolunteerTasksCardState extends State<VolunteerTasksCard> {
  final _api = ApiClient();
  List<Map<String, dynamic>>? _tasks;
  final Set<String> _saving = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await _api.getVolunteerTasks();
      if (mounted) setState(() => _tasks = t);
    } catch (_) {
      if (mounted) setState(() => _tasks = const []);
    }
  }

  Future<void> _toggle(Map<String, dynamic> t, bool done) async {
    final id = '${t['id']}';
    setState(() {
      _saving.add(id);
      t['status'] = done ? 'DONE' : 'PENDING';
    });
    final ok = await runWithSnack(
      context,
      () => _api.setVolunteerTaskDone(id, done),
    );
    if (!ok && mounted) setState(() => t['status'] = done ? 'PENDING' : 'DONE');
    if (mounted) setState(() => _saving.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _tasks;
    if (tasks == null || tasks.isEmpty) return const SizedBox.shrink();
    final open = tasks.where((t) => t['status'] != 'DONE').length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'My tasks',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                StatusPill(
                  open == 0 ? 'All done' : '$open to do',
                  color: open == 0
                      ? AppTheme.successGreen
                      : AppTheme.warningOrange,
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final t in tasks) _row(t),
          ],
        ),
      ),
    );
  }

  Widget _row(Map<String, dynamic> t) {
    final done = t['status'] == 'DONE';
    final locked = t['closedByStaff'] == true;
    final station = (t['station'] as Map?)?['name'];
    final due = DateTime.tryParse('${t['dueAt'] ?? ''}')?.toLocal();
    final priority = '${t['priority'] ?? ''}';
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: done,
      onChanged: locked || _saving.contains('${t['id']}')
          ? null
          : (v) => _toggle(t, v ?? false),
      title: Text(
        '${t['title'] ?? ''}',
        style: TextStyle(
          fontWeight: FontWeight.w600,
          decoration: done ? TextDecoration.lineThrough : null,
          color: done ? AppTheme.slateMuted : AppTheme.obsidianHeadings,
        ),
      ),
      subtitle: Text(
        [
          if ('${t['description'] ?? ''}'.isNotEmpty) '${t['description']}',
          [
            if (station != null) '$station',
            if (due != null) 'due ${DateFormat('d MMM, h:mm a').format(due)}',
            if (priority == 'HIGH' || priority == 'URGENT')
              priority.toLowerCase(),
            if (locked) 'closed by the desk',
          ].join(' · '),
        ].where((s) => s.isNotEmpty).join('\n'),
      ),
    );
  }
}
