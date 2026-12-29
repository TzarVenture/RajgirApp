import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/device_location.dart';
import '../../models/community_model.dart';
import '../../widgets/ui.dart';

/// Create a community, or edit one the caller owns or helps to run. Pops `true` when saved.
class CommunityFormScreen extends StatefulWidget {
  final ClubCommunity? community;
  const CommunityFormScreen({super.key, this.community});

  @override
  State<CommunityFormScreen> createState() => _CommunityFormScreenState();
}

class _CommunityFormScreenState extends State<CommunityFormScreen> {
  static final _mapsUrl = RegExp(
    r'^https://(?:(?:www\.)?google\.[a-z]{2,3}(?:\.[a-z]{2})?/maps|maps\.google\.[a-z]{2,3}(?:\.[a-z]{2})?/|maps\.app\.goo\.gl/|goo\.gl/maps/)\S*$',
    caseSensitive: false,
  );

  final _form = GlobalKey<FormState>();
  late final _c = widget.community;
  late final _name = TextEditingController(text: _c?.name);
  late final _about = TextEditingController(text: _c?.description);
  late final _city = TextEditingController(text: _c?.city);
  late final _focus = TextEditingController(text: _c?.focus);
  late final _ground = TextEditingController(text: _c?.ground?.name);
  late final _area = TextEditingController(text: _c?.ground?.area);
  late final _schedule = TextEditingController(text: _c?.ground?.schedule);
  late final _map = TextEditingController(text: _c?.ground?.mapUrl);
  late final _note = TextEditingController(text: _c?.ground?.meetingNote);
  late bool _private = _c?.visibility == 'PRIVATE';
  late bool _adminsOnly = _c?.adminsOnlyPost ?? false;
  late double? _lat = _c?.ground?.latitude;
  late double? _lng = _c?.ground?.longitude;
  late int _radius = _c?.ground?.radiusM ?? 150;
  bool _locating = false;
  Set<String> _members = {};
  List<RosterRunner>? _roster;
  bool _saving = false;
  String? _error;

  bool get _isNew => _c == null;
  bool get _ownerSettings => _isNew || _c!.isOwner;

  @override
  void dispose() {
    for (final c in [
      _name,
      _about,
      _city,
      _focus,
      _ground,
      _area,
      _schedule,
      _map,
      _note,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickMembers() async {
    try {
      _roster ??= await ApiClient().getCommunityRoster();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
      return;
    }
    if (!mounted) return;
    final picked = await pickRunners(
      context,
      _roster!,
      selected: _members,
      max: 99,
    );
    if (picked != null && mounted) setState(() => _members = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_isNew && _private && _members.isEmpty) {
      setState(
        () => _error = 'A private community needs at least one of your registered runners.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final ground = CommunityGround(
      name: _ground.text,
      area: _area.text,
      mapUrl: _map.text,
      schedule: _schedule.text,
      meetingNote: _note.text,
      latitude: _lat,
      longitude: _lng,
      radiusM: _lat == null ? null : _radius,
    );
    final visibility = _private ? 'PRIVATE' : 'PUBLIC';
    try {
      if (_isNew) {
        await ApiClient().createCommunity(
          name: _name.text,
          description: _about.text,
          city: _city.text,
          focus: _focus.text,
          ground: ground,
          visibility: visibility,
          adminsOnlyPost: _adminsOnly,
          memberIds: _members.toList(),
        );
      } else {
        await ApiClient().updateCommunity(_c!.id, {
          'name': _name.text.trim(),
          'description': _about.text.trim(),
          'city': _city.text.trim(),
          'focus': _focus.text.trim(),
          if (_c.isOwner) 'visibility': visibility,
          if (_c.isOwner) 'adminsOnlyPost': _adminsOnly,
          if (_ground.text.trim().isNotEmpty) 'ground': ground.toJson(),
        });
      }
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

  /// Stand at the ground and save the spot: training check-in works only within the radius.
  Future<void> _useHere() async {
    setState(() => _locating = true);
    final fix = await currentFix(const Duration(seconds: 15));
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (fix != null) {
        _lat = double.parse(fix.latitude.toStringAsFixed(6));
        _lng = double.parse(fix.longitude.toStringAsFixed(6));
      }
    });
    if (fix == null) {
      showSnack(
        context,
        'Turn on location and allow it for the app, then try again.',
        error: true,
      );
    } else if (fix.accuracy > 50) {
      showSnack(
        context,
        'Saved, but the signal was weak (±${fix.accuracy.round()} m). Try again in the open.',
      );
    }
  }

  Widget _checkInPoint(TextTheme text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Training check-in point', style: text.titleSmall),
        const SizedBox(height: 4),
        Text(
          _lat == null
              ? 'Not set. Members can check in to training only after you set it.'
              : 'Set at ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
          style: text.bodySmall,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _locating ? null : _useHere,
          icon: const Icon(Icons.my_location_rounded, size: 18),
          label: Text(
            _locating
                ? 'Finding you…'
                : (_lat == null
                      ? 'Use my current location'
                      : 'Update to my location'),
          ),
        ),
        if (_lat != null) ...[
          const SizedBox(height: 8),
          Text('Check-in radius: $_radius m', style: text.bodyMedium),
          Slider(
            value: _radius.toDouble().clamp(50, 1000),
            min: 50,
            max: 1000,
            divisions: 19,
            label: '$_radius m',
            onChanged: (v) => setState(() => _radius = v.round()),
          ),
        ],
      ],
    ),
  );

  Widget _field(
    TextEditingController ctrl,
    String label, {
    String? hint,
    int min = 0,
    int Function()? minNow,
    required int max,
    int lines = 1,
    TextInputType? keyboard,
    String? Function(String text)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: ctrl,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 2,
      keyboardType: keyboard,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        errorMaxLines: 2,
      ),
      validator: (v) {
        final t = (v ?? '').trim();
        final least = minNow?.call() ?? min;
        if (t.length < least) return 'Enter at least $least characters';
        if (t.length > max) return 'Use at most $max characters';
        return t.isEmpty ? null : check?.call(t);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppTheme.surfaceElevated,
      appBar: AppBar(
        title: Text(_isNew ? 'Create community' : 'Edit community'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(_name, 'Community name', min: 3, max: 80),
            _field(_city, 'City', min: 2, max: 64),
            _field(
              _focus,
              'Focus (optional)',
              hint: 'Marathon training',
              max: 64,
            ),
            _field(_about, 'About the community', min: 10, max: 500, lines: 3),
            const SizedBox(height: 8),
            Text('Where your group runs', style: text.titleMedium),
            const SizedBox(height: 16),
            _field(
              _ground,
              'Ground name',
              hint: 'Rajgir Sports Complex',
              // Without a name the server cannot save the other details of the ground.
              minNow: () =>
                  _isNew ||
                      _c!.ground != null ||
                      [
                        _ground,
                        _area,
                        _schedule,
                        _map,
                        _note,
                      ].any((c) => c.text.trim().isNotEmpty)
                  ? 2
                  : 0,
              max: 80,
            ),
            _field(_area, 'Area or landmark (optional)', max: 120),
            _field(
              _schedule,
              'Run days and time (optional)',
              hint: 'Sun 6:00 AM, Wed 6:30 AM',
              max: 80,
            ),
            _field(
              _map,
              'Google Maps link (optional)',
              max: 500,
              keyboard: TextInputType.url,
              check: (t) =>
                  _mapsUrl.hasMatch(t) ? null : 'Paste a Google Maps link',
            ),
            _field(_note, 'Meeting point (optional)', max: 200),
            _checkInPoint(text),
            if (_ownerSettings) ...[
              const SizedBox(height: 8),
              Text('Who can join and post', style: text.titleMedium),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Private'),
                subtitle: const Text(
                  'Hidden from Explore. Only you add people, from your own runners.',
                ),
                value: _private,
                onChanged: (v) => setState(() => _private = v),
              ),
              if (_private &&
                  _c?.visibility == 'PUBLIC' &&
                  _c!.pendingRequests > 0)
                Text(
                  'Making it private declines the ${_c.pendingRequests} open join request${_c.pendingRequests == 1 ? '' : 's'}.',
                  style: TextStyle(color: AppTheme.warningOrange),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Only admins can post'),
                subtitle: const Text('Members can read the group chat.'),
                value: _adminsOnly,
                onChanged: (v) => setState(() => _adminsOnly = v),
              ),
            ],
            if (_isNew) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickMembers,
                icon: const Icon(Icons.person_add_alt_outlined, size: 18),
                label: Text(
                  _members.isEmpty
                      ? 'Add your runners${_private ? '' : ' (optional)'}'
                      : '${_members.length} runner${_members.length == 1 ? '' : 's'} selected',
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: TextStyle(color: AppTheme.errorRed)),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving
                    ? 'Saving...'
                    : (_isNew ? 'Create community' : 'Save changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets the owner tick some of [runners]. Returns the chosen ids, or null when closed.
Future<Set<String>?> pickRunners(
  BuildContext context,
  List<RosterRunner> runners, {
  Set<String> selected = const {},
  required int max,
}) => Navigator.of(context).push<Set<String>>(
  MaterialPageRoute(
    builder: (_) =>
        _RunnerPicker(runners: runners, selected: selected, max: max),
  ),
);

class _RunnerPicker extends StatefulWidget {
  final List<RosterRunner> runners;
  final Set<String> selected;
  final int max;
  const _RunnerPicker({
    required this.runners,
    required this.selected,
    required this.max,
  });

  @override
  State<_RunnerPicker> createState() => _RunnerPickerState();
}

class _RunnerPickerState extends State<_RunnerPicker> {
  late final _picked = {...widget.selected};
  String _query = '';

  /// null shows every race; '' the runners without one.
  String? _race;

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final races = {for (final r in widget.runners) r.distance ?? ''}.toList()
      ..sort();
    final rows = widget.runners
        .where(
          (r) =>
              (_race == null || (r.distance ?? '') == _race) &&
              '${r.name} ${r.email} ${r.registrationNumber ?? ''}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
    final ids = rows.map((r) => r.id).toSet();
    final allOn = ids.isNotEmpty && _picked.containsAll(ids);
    final full = _picked.length >= widget.max;
    return Scaffold(
      backgroundColor: AppTheme.surfaceElevated,
      appBar: AppBar(title: const Text('Your runners')),
      body: widget.runners.isEmpty
          ? const Center(
              child: SingleChildScrollView(
                child: EmptyState(
                  icon: Icons.directions_run_rounded,
                  title: 'No runners to add',
                  message: 'Register runners from your team dashboard first. They then appear here.',
                ),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v.trim()),
                    decoration: const InputDecoration(
                      hintText: 'Search by name, email or number',
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                    ),
                  ),
                ),
                if (races.length > 1)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        for (final race in [null, ...races])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                race == null
                                    ? 'All races'
                                    : race.isEmpty
                                    ? 'No race yet'
                                    : race,
                              ),
                              selected: _race == race,
                              onSelected: (_) => setState(() => _race = race),
                            ),
                          ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      children: [
                        TextButton(
                          onPressed: ids.isEmpty || (full && !allOn)
                              ? null
                              : () => setState(() {
                                  if (allOn) {
                                    _picked.removeAll(ids);
                                  } else {
                                    // Never more than the free places.
                                    _picked.addAll(
                                      ids
                                          .difference(_picked)
                                          .take(widget.max - _picked.length),
                                    );
                                  }
                                }),
                          child: Text(
                            '${allOn ? 'Unselect' : 'Select'} ${rows.length == widget.runners.length ? 'all' : 'these'} (${rows.length})',
                          ),
                        ),
                        if (_picked.isNotEmpty)
                          TextButton(
                            onPressed: () => setState(_picked.clear),
                            child: const Text('Clear all'),
                          ),
                      ],
                    ),
                  ),
                ),
                if (full)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text('That is every free place.'),
                  ),
                Expanded(
                  child: ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) {
                      final r = rows[i];
                      final on = _picked.contains(r.id);
                      final sub = [r.distance, r.registrationNumber, r.email]
                          .whereType<String>()
                          .where((v) => v.isNotEmpty)
                          .join(' · ');
                      return CheckboxListTile(
                        value: on,
                        onChanged: !on && full
                            ? null
                            : (v) => setState(
                                () => v == true
                                    ? _picked.add(r.id)
                                    : _picked.remove(r.id),
                              ),
                        title: Text(r.name),
                        subtitle: sub.isEmpty ? null : Text(sub),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, _picked),
                        child: Text('Use ${_picked.length} selected'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Number + reason form for asking the organisers for a higher limit.
Future<({int number, String reason})?> askForLimit(
  BuildContext context, {
  required String title,
  required String numberLabel,
  required int above,
  required int max,
  int? initialNumber,
  String initialReason = '',
}) => showAppSheet<({int number, String reason})>(
  context,
  title: title,
  builder: (_) => _LimitForm(
    numberLabel: numberLabel,
    above: above,
    max: max,
    initialNumber: initialNumber,
    initialReason: initialReason,
  ),
);

class _LimitForm extends StatefulWidget {
  final String numberLabel, initialReason;
  final int above, max;
  final int? initialNumber;
  const _LimitForm({
    required this.numberLabel,
    required this.above,
    required this.max,
    this.initialNumber,
    required this.initialReason,
  });

  @override
  State<_LimitForm> createState() => _LimitFormState();
}

class _LimitFormState extends State<_LimitForm> {
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(
    text: widget.initialNumber?.toString() ?? '',
  );
  late final _reason = TextEditingController(text: widget.initialReason);

  @override
  void dispose() {
    _number.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your limit is ${widget.above} now.'),
        const SizedBox(height: 16),
        TextFormField(
          controller: _number,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: widget.numberLabel),
          validator: (v) {
            final n = int.tryParse((v ?? '').trim());
            return n == null || n <= widget.above || n > widget.max
                ? 'Enter ${widget.above + 1} to ${widget.max}'
                : null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _reason,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Why do you need it?',
            alignLabelWithHint: true,
          ),
          validator: (v) => (v ?? '').trim().length < 10
              ? 'Write at least 10 characters'
              : null,
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(context, (
              number: int.parse(_number.text.trim()),
              reason: _reason.text.trim(),
            ));
          },
          child: const Text('Send request'),
        ),
      ],
    ),
  );
}
