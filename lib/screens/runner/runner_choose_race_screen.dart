import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import 'runner_payment_screen.dart';

/// Mobile-first version of the website's Runner -> Races page (`/dashboard/runner/race`):
/// "Register for another race" with radio cards, late-entry appeal, optional finish time,
/// optional extras, coupon toggle, and a sticky bottom checkout bar.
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
  final _api = ApiClient();
  final _finishTimeCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  bool _showCoupon = false;

  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  String? _selectedDistance;
  final Set<String> _selectedAddons = {};
  Set<String> _registeredDistances = {};

  static const Map<String, String> _addonDescriptions = {
    'hoodie': 'Premium fleece hoodie with 2027 heritage crest.',
    'transit_patna': 'Patna Jn. ↔ Rajgir Race Village AC coach.',
    'transit_gaya': 'Gaya ↔ Rajgir Race Village AC coach.',
    'pasta_party': 'Nutritionist-curated race-eve pasta buffet.',
  };

  @override
  void initState() {
    super.initState();
    _registeredDistances = Set<String>.from(widget.alreadyRegisteredDistances);
    _load();
  }

  @override
  void dispose() {
    _finishTimeCtrl.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final live = await _api.getPublicEvents();
      if (live.isNotEmpty) {
        RaceCategoryCatalog.update(live);
        _categories = live;
      }
    } catch (_) {}

    try {
      final status = await _api.getRunnerMeStatus();
      if (status.registration != null) {
        _registeredDistances.add(status.registration!.distance);
      }
    } catch (_) {}

    final firstOpen = _categories.where(_isSelectable).toList();
    if (_selectedDistance == null && firstOpen.isNotEmpty) {
      _selectedDistance = firstOpen.first.distance;
    }

    if (mounted) setState(() => _loading = false);
  }

  bool _isRegistered(RaceCategory cat) =>
      _registeredDistances.contains(cat.distance);

  bool _isSelectable(RaceCategory cat) =>
      !_isRegistered(cat) &&
      !cat.isClosed &&
      !cat.isNotYetOpen &&
      !cat.isSoldOut;

  RaceCategory? get _selectedCategory {
    if (_selectedDistance == null) return null;
    for (final c in _categories) {
      if (c.distance == _selectedDistance) return c;
    }
    return null;
  }

  PriceQuote? get _quote {
    final dist = _selectedDistance;
    if (dist == null) return null;
    return PriceQuote.calculate(
      dist,
      categories: _categories,
      selectedAddonIds: _selectedAddons.toList(),
      couponCode: _couponCtrl.text.trim(),
    );
  }

  Color _badgeBg(String distance) {
    if (distance.contains('35')) return const Color(0xFF334155);
    if (distance.contains('21')) return const Color(0xFF6366F1);
    if (distance.contains('10')) return const Color(0xFF479F96);
    if (distance.contains('5')) return const Color(0xFFD9B26F);
    return const Color(0xFF7CA264);
  }

  Future<void> _openLateEntryAppeal(RaceCategory cat) async {
    final reasonCtrl = TextEditingController();
    bool sending = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Request Late Entry (${cat.distance})',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Explain briefly why you missed the deadline. Admins will review your request.',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  controller: reasonCtrl,
                  label: 'Reason',
                  hint: 'e.g. Training injury recovered / group delayed',
                  maxLines: 3,
                ),
                const SizedBox(height: 14),
                CustomButton(
                  text: 'Submit Appeal',
                  isLoading: sending,
                  width: double.infinity,
                  onPressed: () async {
                    final reason = reasonCtrl.text.trim();
                    if (reason.length < 10) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text('Please enter at least 10 characters.'),
                        ),
                      );
                      return;
                    }
                    setSheet(() => sending = true);
                    try {
                      await _api.submitMyAppeal(
                        categoryId: cat.id ?? cat.distance,
                        reason: reason,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Late-entry appeal submitted!'),
                            backgroundColor: AppTheme.successGreen,
                          ),
                        );
                      }
                    } on ApiException catch (e) {
                      setSheet(() => sending = false);
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx)
                            .showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    } catch (_) {
                      setSheet(() => sending = false);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final dist = _selectedDistance;
    if (dist == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an open race category.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final reg = await _api.chooseRace(
        categoryDistance: dist,
        selectedAddons: _selectedAddons.toList(),
        couponCode: _couponCtrl.text.trim(),
        estimatedFinishTime: _finishTimeCtrl.text.trim(),
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RunnerPaymentScreen(registration: reg),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save your race selection. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedCat = _selectedCategory;
    final quote = _quote;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Races'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(
              Icons.dashboard_outlined,
              size: 17,
              color: AppTheme.obsidianHeadings,
            ),
            label: const Text(
              'Overview',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                const Text(
                  'Register for another race',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Race day is Sunday, 21 November 2027. Pick a race, then pay to confirm your place.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.slateMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),

                // Race Radio Cards
                const Text(
                  'Race',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 10),
                ..._categories.map(_buildRaceRadioCard),

                const SizedBox(height: 18),

                // Expected Finish Time
                Row(
                  children: [
                    const Text(
                      'Expected finish time',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        selectedCat != null
                            ? 'Optional, H:MM · Cut-off ${selectedCat.formattedCutoff}'
                            : 'Optional, H:MM',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _finishTimeCtrl,
                  label: 'Expected finish time (H:MM)',
                  hint: '2:15',
                  keyboardType: TextInputType.datetime,
                ),

                const SizedBox(height: 20),

                // Extras (Optional)
                const Row(
                  children: [
                    Text(
                      'Extras',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Optional',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...kAvailableAddons.map(_buildAddonCard),

                const SizedBox(height: 12),

                // Collapsible Coupon Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: () => setState(() => _showCoupon = !_showCoupon),
                        child: Row(
                          children: [
                            Icon(
                              _showCoupon
                                  ? Icons.keyboard_arrow_down_rounded
                                  : Icons.keyboard_arrow_right_rounded,
                              size: 20,
                              color: AppTheme.obsidianHeadings,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Have a coupon code?',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_showCoupon) ...[
                        const SizedBox(height: 10),
                        CustomTextField(
                          controller: _couponCtrl,
                          label: 'Coupon code',
                          hint: 'Enter coupon code',
                          onChanged: (_) => setState(() {}),
                        ),
                        if (quote != null && quote.discount > 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Discount applied: -₹${quote.discount}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.successGreen,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _loading
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(
                  top: BorderSide(color: AppTheme.borderLight),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 12,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          quote != null ? '₹${quote.net}' : '₹--',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.obsidianHeadings,
                            height: 1.05,
                          ),
                        ),
                        const Text(
                          'Taxes included',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: (_submitting || _selectedDistance == null)
                            ? null
                            : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.crimsonPrimary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Continue to payment',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildRaceRadioCard(RaceCategory cat) {
    final already = _isRegistered(cat);
    final selectable = _isSelectable(cat);
    final selected = _selectedDistance == cat.distance && selectable;
    final parts = cat.distance.split(' ');
    final distNum = parts.isNotEmpty ? parts.first : cat.distance;
    final distUnit = parts.length > 1 ? parts[1] : 'KM';

    String? statusTag;
    if (already) {
      statusTag = 'Already registered';
    } else if (cat.isClosed) {
      statusTag = 'Registration closed';
    } else if (cat.isNotYetOpen) {
      statusTag = 'Opens soon';
    } else if (cat.isSoldOut) {
      statusTag = 'Sold out';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: selectable
              ? () => setState(() => _selectedDistance = cat.distance)
              : null,
          child: Opacity(
            opacity: selectable ? 1.0 : 0.62,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? AppTheme.crimsonPrimary
                      : AppTheme.borderLight,
                  width: selected ? 1.8 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? AppTheme.crimsonPrimary
                            : AppTheme.coolGrey,
                        width: 1.8,
                      ),
                    ),
                    child: selected
                        ? Center(
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppTheme.crimsonPrimary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _badgeBg(cat.distance),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          distNum,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            height: 1,
                          ),
                        ),
                        Text(
                          distUnit,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Starts ${cat.formattedStartTime} · Cut-off ${cat.formattedCutoff} · Age ${cat.minAge}+',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '₹${cat.fee}',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      if (statusTag != null)
                        Text(
                          statusTag,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (cat.isClosed && !already)
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 12),
            child: Row(
              children: [
                const Text(
                  'Missed the deadline?  ',
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
                GestureDetector(
                  onTap: () => _openLateEntryAppeal(cat),
                  child: const Text(
                    'Request Late Entry',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.crimsonPrimary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAddonCard(AddonItem addon) {
    final checked = _selectedAddons.contains(addon.id);
    final desc = _addonDescriptions[addon.id];
    return GestureDetector(
      onTap: () {
        setState(() {
          if (checked) {
            _selectedAddons.remove(addon.id);
          } else {
            _selectedAddons.add(addon.id);
          }
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: checked ? AppTheme.crimsonPrimary : AppTheme.borderLight,
            width: checked ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              value: checked,
              activeColor: AppTheme.crimsonPrimary,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    _selectedAddons.add(addon.id);
                  } else {
                    _selectedAddons.remove(addon.id);
                  }
                });
              },
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    addon.title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (desc != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      desc,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '+₹${addon.price}',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
