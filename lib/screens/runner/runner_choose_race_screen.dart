import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show formatInr;
import '../../models/race_entry_rules.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'late_entry.dart';
import 'runner_payment_screen.dart';

/// Website /dashboard/runner/race: pick a race (or another one), extras and a coupon, then pay.
/// A closed race can be picked while the runner holds an approved late-entry pass.
class RunnerChooseRaceScreen extends StatefulWidget {
  final Set<String> alreadyRegisteredDistances;
  const RunnerChooseRaceScreen({
    super.key,
    this.alreadyRegisteredDistances = const {},
  });

  @override
  State<RunnerChooseRaceScreen> createState() => _RunnerChooseRaceScreenState();
}

class _RunnerChooseRaceScreenState extends State<RunnerChooseRaceScreen> {
  static const Map<String, String> _addonDescriptions = {
    'hoodie': 'Premium fleece hoodie with embroidered 2027 heritage crest.',
    'transit_patna': 'Patna Jn. to Rajgir Race Village scheduled air-conditioned coach, both ways.',
    'transit_gaya': 'Gaya to Rajgir Race Village scheduled air-conditioned coach, both ways.',
    'pasta_party':
        'Athlete nutritionist-approved pasta and carb buffet on race eve.',
  };

  final _api = ApiClient();
  final _finishTimeCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  String? _loadError;
  String? _error;
  String? _finishError;
  String? _couponError;
  String? _coupon;

  List<RaceCategory> _races = const [];
  List<Appeal> _appeals = const [];
  late final Set<String> _registered = {...widget.alreadyRegisteredDistances};
  int? _age;
  String? _selectedDistance;
  final Set<String> _addons = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _finishTimeCtrl.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final races = await _api.getPublicEvents();
      List<Appeal> appeals = const [];
      String? dob;
      // The page still works without these two; the server checks age and appeals again.
      try {
        appeals = await _api.getMyAppeals();
      } catch (_) {}
      try {
        final me = await _api.getRunnerMeOverview();
        _registered.addAll(me.registrations.map((r) => r.distance));
        dob = me.registration?.dateOfBirth;
        if (me.raceNotChosen) {
          dob =
              (await _api.getMyRegistration()).profile?['dateOfBirth']
                  as String?;
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _races = races;
        _appeals = appeals;
        _age = ageOnRaceDay(dob);
        if (_selected == null) {
          _selectedDistance = null;
          for (final r in races) {
            if (_canEnter(r)) {
              _selectedDistance = r.distance;
              break;
            }
          }
        }
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = errorText(
            e,
            'We could not load the races just now. Please try again in a moment.',
          );
          _loading = false;
        });
      }
    }
  }

  bool _isRegistered(RaceCategory r) => _registered.contains(r.distance);

  bool _approved(RaceCategory r) =>
      !r.isBookable && !r.isSoldOut && appealApproved(appealFor(_appeals, r));

  bool _oldEnough(RaceCategory r) => _age == null || _age! >= r.minAge;

  bool _canEnter(RaceCategory r) =>
      !_isRegistered(r) && (r.isBookable || _approved(r)) && _oldEnough(r);

  RaceCategory? get _selected {
    for (final r in _races) {
      if (r.distance == _selectedDistance && _canEnter(r)) return r;
    }
    return null;
  }

  PriceQuote? get _quote {
    final race = _selected;
    if (race == null) return null;
    return PriceQuote.calculate(
      race.distance,
      categories: _races,
      selectedAddonIds: _addons.toList(),
      couponCode: _coupon,
    );
  }

  void _applyCoupon() {
    final code = _couponCtrl.text.trim().toUpperCase();
    if (code.isEmpty || _races.isEmpty) return;
    final works =
        PriceQuote.calculate(
          _races.first.distance,
          categories: _races,
          couponCode: code,
        ).discount >
        0;
    setState(() {
      _coupon = works ? code : null;
      _couponError = works ? null : 'That code is not valid.';
    });
  }

  Future<void> _submit() async {
    final race = _selected;
    if (race == null) return;
    final finishError = finishTimeError(_finishTimeCtrl.text, race);
    setState(() {
      _finishError = finishError;
      _error = finishError;
    });
    if (finishError != null) return;

    setState(() => _submitting = true);
    try {
      final checkout = await _api.chooseRace(
        categoryDistance: race.distance,
        selectedAddons: _addons.toList(),
        couponCode: _coupon,
        estimatedFinishTime: race.isTimed ? _finishTimeCtrl.text.trim() : null,
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RunnerPaymentScreen(
            checkoutId: checkout['checkoutId'] as String?,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = errorText(
            e,
            'We could not save your race. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  static final _heading = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppTheme.obsidianHeadings,
  );
  static final _muted = TextStyle(
    fontSize: 12,
    color: AppTheme.slateMuted,
    height: 1.4,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    appBar: AppBar(title: const Text('Choose a race')),
    body: _loading
        ? const SkeletonList()
        : _loadError != null
        ? Center(
            child: SingleChildScrollView(
              child: ErrorState(message: _loadError!, onRetry: _load),
            ),
          )
        : _content(),
    bottomNavigationBar: _loading || _selected == null ? null : _payBar(),
  );

  Widget _content() {
    final race = _selected;
    final nothing = !_races.any(_canEnter);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Text(
          _registered.isEmpty
              ? 'Choose your race'
              : 'Register for another race',
          style: TextStyle(
            fontFamily: AppTheme.displayFamily,
            fontSize: 28,
            height: 1.15,
            letterSpacing: -0.2,
            fontWeight: FontWeight.w400,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Race day is ${RunnerEventInfo.raceDateDisplay}. Pick a race, then pay to confirm your place.',
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.slateMuted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        if (nothing) ...[
          _Notice(
            title: 'No race you can enter is open right now',
            text: _races.any((r) => r.isBookable && !_isRegistered(r))
                ? 'The open races have a minimum age above yours on race day. If your date of birth is wrong, ask the help desk to correct it.'
                : 'No race is open for registration at the moment. You can ask for late entry below, or we will tell you when a race opens.',
          ),
          const SizedBox(height: 16),
        ],
        if (_error != null) ...[
          _Notice(title: 'Please check', text: _error!, error: true),
          const SizedBox(height: 16),
        ],
        Text('Race', style: _heading),
        const SizedBox(height: 10),
        for (final r in _races) _raceCard(r),
        if (race != null) ...[
          if (race.isTimed) ...[
            const SizedBox(height: 12),
            CustomTextField(
              controller: _finishTimeCtrl,
              label: 'Expected finish time (optional)',
              hint: 'H:MM',
              errorText: _finishError,
              keyboardType: TextInputType.datetime,
              onChanged: (_) {
                if (_finishError != null) {
                  setState(() {
                    _finishError = null;
                    _error = null;
                  });
                }
              },
            ),
            const SizedBox(height: 4),
            Text('Cut-off ${race.cutoffLabel}.', style: _muted),
          ],
          const SizedBox(height: 20),
          Text('Extras (optional)', style: _heading),
          const SizedBox(height: 10),
          for (final a in kAvailableAddons) _addonCard(a),
          const SizedBox(height: 12),
          _summary(),
        ],
      ],
    );
  }

  Widget _raceCard(RaceCategory r) {
    final registered = _isRegistered(r);
    final approved = !registered && _approved(r);
    final allowed = _canEnter(r);
    final selected = allowed && r.distance == _selectedDistance;
    final status = registered
        ? 'Already registered'
        : approved
        ? 'Late entry approved'
        : r.unavailableLabel ??
              (_oldEnough(r) ? null : 'Minimum age ${r.minAge}');
    final label = status ?? r.fewPlacesLabel;
    final facts = [
      'Starts ${RunnerCategoryOps.formatClock(r.startTime)}',
      if (r.isTimed && r.cutoffMinutes > 0) 'cut-off ${r.cutoffLabel}',
      'age ${r.minAge}+',
    ].join(', ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            selected: selected,
            enabled: allowed,
            inMutuallyExclusiveGroup: true,
            child: StatusCard(
              padding: const EdgeInsets.all(12),
              onTap: allowed
                  ? () => setState(() {
                      _selectedDistance = r.distance;
                      _finishError = null;
                      _error = null;
                    })
                  : null,
              border: Border.all(
                color: selected
                    ? AppTheme.crimsonPrimary
                    : AppTheme.borderLight,
                width: selected ? 1.6 : 1,
              ),
              child: Opacity(
                opacity: allowed ? 1 : 0.6,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 20,
                      color: selected
                          ? AppTheme.crimsonPrimary
                          : AppTheme.coolGrey,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(r.distance, style: _heading),
                              ),
                              const SizedBox(width: 8),
                              Text(formatInr(r.fee), style: _heading),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            r.title,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.charcoalBody,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(facts, style: _muted),
                          if (label != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: approved
                                    ? AppTheme.successGreen
                                    : status == null
                                    ? AppTheme.stupaGoldDark
                                    : AppTheme.slateMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!registered && !approved && r.canAppeal(_age))
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 0, 0),
              child: LateEntryLine(
                race: r,
                appeal: appealFor(_appeals, r),
                onSent: (a) => setState(() => _appeals = [a, ..._appeals]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _addonCard(AddonItem addon) {
    final checked = _addons.contains(addon.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        padding: const EdgeInsets.all(12),
        onTap: () => setState(
          () => checked ? _addons.remove(addon.id) : _addons.add(addon.id),
        ),
        border: Border.all(
          color: checked ? AppTheme.crimsonPrimary : AppTheme.borderLight,
          width: checked ? 1.6 : 1,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              checked
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 22,
              color: checked ? AppTheme.crimsonPrimary : AppTheme.coolGrey,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    addon.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_addonDescriptions[addon.id] != null)
                    Text(_addonDescriptions[addon.id]!, style: _muted),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '+${formatInr(addon.price)}',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary() {
    final q = _quote!;
    Widget line(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
                color: AppTheme.charcoalBody,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 16 : 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
        ],
      ),
    );
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your entry', style: _heading),
          const SizedBox(height: 8),
          line(
            '${q.category.distance} ${q.category.title}',
            formatInr(q.category.fee),
          ),
          for (final a in q.addons) line(a.title, formatInr(a.price)),
          if (q.discount > 0)
            line('Coupon ${q.coupon}', '-${formatInr(q.discount)}'),
          const Divider(height: 20),
          line('Total', formatInr(q.net), bold: true),
          Text('Taxes included.', style: _muted),
          const SizedBox(height: 14),
          if (_coupon != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Coupon $_coupon applied.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.successGreen,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _coupon = null;
                    _couponCtrl.clear();
                  }),
                  child: const Text('Remove'),
                ),
              ],
            )
          else ...[
            CustomTextField(
              controller: _couponCtrl,
              label: 'Have a coupon code?',
              hint: 'Coupon code',
              errorText: _couponError,
              onChanged: (_) {
                if (_couponError != null) setState(() => _couponError = null);
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _applyCoupon, child: const Text('Apply')),
          ],
        ],
      ),
    );
  }

  Widget _payBar() => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
    decoration: BoxDecoration(
      color: AppTheme.surfaceElevated,
      border: Border(top: BorderSide(color: AppTheme.borderLight)),
    ),
    child: SafeArea(
      top: false,
      child: Row(
        children: [
          Text(
            formatInr(_quote!.net),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              child: Text(
                _submitting ? 'Saving your race' : 'Continue to payment',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  final String title, text;
  final bool error;
  const _Notice({required this.title, required this.text, this.error = false});

  @override
  Widget build(BuildContext context) => StatusCard(
    backgroundColor: error ? AppTheme.crimsonSoft : AppTheme.stupaGoldLight,
    border: Border.all(
      color: error ? AppTheme.crimsonBorder : AppTheme.stupaGoldBorder,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.charcoalBody,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}
