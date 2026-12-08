import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import 'runner_payment_screen.dart';

/// Allows a runner who registered with "Choose my race later" (`raceLater: true`)
/// to select a race category from the Runner Hub (`POST /runners/me/race`),
/// then proceeds to Razorpay payment.
class ChooseRaceScreen extends StatefulWidget {
  final RunnerDraft draft;
  const ChooseRaceScreen({super.key, required this.draft});

  @override
  State<ChooseRaceScreen> createState() => _ChooseRaceScreenState();
}

class _ChooseRaceScreenState extends State<ChooseRaceScreen> {
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  String? _selectedDistance;
  final List<String> _selectedAddonIds = [];
  final _couponController = TextEditingController();
  final _estimatedFinishController = TextEditingController();
  String? _appliedCoupon;
  bool _loadingEvents = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pickDefaultOpen();
    _loadEvents();
  }

  void _pickDefaultOpen() {
    final open = _categories.where((c) => c.isOpenForRegistration).toList();
    if (open.isNotEmpty) {
      _selectedDistance = open.first.distance;
    } else {
      _selectedDistance = null;
    }
  }

  Future<void> _loadEvents() async {
    try {
      final live = await ApiClient().getPublicEvents();
      if (mounted && live.isNotEmpty) {
        setState(() {
          _categories = live;
          final currentOk = _selectedDistance != null &&
              _categories.any((c) => c.distance == _selectedDistance && c.isOpenForRegistration);
          if (!currentOk) _pickDefaultOpen();
        });
      }
    } catch (_) {
      // Keep cached catalog
    } finally {
      if (mounted) setState(() => _loadingEvents = false);
    }
  }

  @override
  void dispose() {
    _couponController.dispose();
    _estimatedFinishController.dispose();
    super.dispose();
  }

  RaceCategory? get _selectedCategory {
    if (_selectedDistance == null) return null;
    return _categories.where((c) => c.distance == _selectedDistance).firstOrNull;
  }

  PriceQuote? get _quote {
    final dist = _selectedDistance;
    if (dist == null) return null;
    return PriceQuote.calculate(
      dist,
      categories: _categories,
      selectedAddonIds: _selectedAddonIds,
      couponCode: _appliedCoupon,
    );
  }

  Future<void> _submit() async {
    final dist = _selectedDistance;
    if (dist == null) {
      setState(() => _error = 'No open race category is selected.');
      return;
    }
    final eft = _estimatedFinishController.text.trim();
    if (eft.isNotEmpty && !RegExp(r'^\d{1,2}:[0-5]\d$').hasMatch(eft)) {
      setState(() => _error = 'Expected finish time must look like HH:MM.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final res = await ApiClient().chooseRace(
        categoryDistance: dist,
        selectedAddons: _selectedAddonIds,
        couponCode: _appliedCoupon,
        estimatedFinishTime: eft.isNotEmpty ? eft : null,
      );
      if (!mounted) return;
      final paymentStatus = res['paymentStatus'] as String? ?? 'PENDING';
      if (paymentStatus != 'CONFIRMED') {
        final fullReg = await ApiClient().getRunnerMe();
        if (!mounted) return;
        if (fullReg != null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => RunnerPaymentScreen(registration: fullReg)),
          );
          return;
        }
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not lock in your race. Please try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final quote = _quote;
    final selectedCat = _selectedCategory;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Choose Your Race')),
      body: _loadingEvents && _categories.isEmpty
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusCard(
                    backgroundColor: AppTheme.crimsonSoft,
                    border: Border.all(color: AppTheme.crimsonBorder),
                    child: Row(
                      children: [
                        const Icon(Icons.flag_rounded, color: AppTheme.crimsonPrimary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Your runner details for ${widget.draft.fullName} (Bib: ${widget.draft.bibName}) are saved. Pick your race distance below to reserve your spot.',
                            style: const TextStyle(fontSize: 13, color: AppTheme.charcoalBody, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.crimsonSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.crimsonBorder),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppTheme.crimsonPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text(
                    'Available Race Categories',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  const SizedBox(height: 10),
                  ..._categories.map((cat) {
                    final isOpen = cat.isOpenForRegistration;
                    final isSelected = _selectedDistance == cat.distance;
                    String? note;
                    if (cat.registrationState == 'NOT_YET_OPEN') {
                      note = cat.registrationOpensAt != null
                          ? 'Opens ${DateFormat('d MMM, h:mm a').format(cat.registrationOpensAt!.toLocal())}'
                          : 'Opens Soon';
                    } else if (cat.registrationState == 'CLOSED') {
                      note = 'Closed';
                    } else if (cat.isSoldOut) {
                      note = 'Sold Out';
                    }
                    return Opacity(
                      opacity: isOpen ? 1.0 : 0.55,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: StatusCard(
                          onTap: isOpen ? () => setState(() => _selectedDistance = cat.distance) : null,
                          backgroundColor: isSelected ? AppTheme.crimsonSoft : AppTheme.surfaceElevated,
                          border: Border.all(
                            color: isSelected ? AppTheme.crimsonPrimary : AppTheme.borderLight,
                            width: isSelected ? 1.8 : 1.0,
                          ),
                          child: Row(
                            children: [
                              Radio<String>(
                                value: cat.distance,
                                groupValue: _selectedDistance,
                                activeColor: AppTheme.crimsonPrimary,
                                onChanged: isOpen ? (v) => setState(() => _selectedDistance = v) : null,
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${cat.distance} • ${cat.title}',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected ? AppTheme.crimsonPrimary : AppTheme.obsidianHeadings,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text('₹${cat.fee}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                                        MetricBadge(label: 'Min Age ${cat.minAge}', variant: BadgeVariant.neutral),
                                        if (note != null)
                                          MetricBadge(label: note, variant: BadgeVariant.warning)
                                        else if (cat.spotsLeft != null)
                                          MetricBadge(label: '${cat.spotsLeft} left', variant: BadgeVariant.success),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  if (selectedCat != null && selectedCat.isTimed) ...[
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _estimatedFinishController,
                      label: 'Expected Finish Time (Optional)',
                      hint: 'HH:MM (e.g. 01:55)',
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text(
                    'Optional Add-Ons',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  const SizedBox(height: 8),
                  ...kAvailableAddons.map((addon) {
                    final checked = _selectedAddonIds.contains(addon.id);
                    return CheckboxListTile(
                      value: checked,
                      activeColor: AppTheme.crimsonPrimary,
                      contentPadding: EdgeInsets.zero,
                      title: Text(addon.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      subtitle: Text('+₹${addon.price}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings)),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selectedAddonIds.add(addon.id);
                          } else {
                            _selectedAddonIds.remove(addon.id);
                          }
                        });
                      },
                    );
                  }),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: _couponController,
                          label: 'Coupon Code',
                          hint: 'e.g. EARLYBIRD',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: ElevatedButton(
                          onPressed: () => setState(() => _appliedCoupon = _couponController.text.trim().toUpperCase()),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.obsidianHeadings,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                          child: const Text('Apply'),
                        ),
                      ),
                    ],
                  ),
                  if (quote != null) ...[
                    const SizedBox(height: 18),
                    StatusCard(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Payable', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          Text(
                            '₹${quote.net}',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.crimsonPrimary),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  CustomButton(
                    text: quote != null ? 'Confirm Race & Pay (₹${quote.net})' : 'Select an Open Race',
                    width: double.infinity,
                    isLoading: _submitting,
                    onPressed: _selectedDistance != null ? _submit : null,
                  ),
                ],
              ),
            ),
    );
  }
}
