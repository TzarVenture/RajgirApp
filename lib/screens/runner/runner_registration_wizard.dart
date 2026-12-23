import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import 'runner_dashboard_screen.dart';
import 'runner_payment_screen.dart';

class RunnerRegistrationWizard extends StatefulWidget {
  final String? initialDistance;
  final bool initialPickLater;
  const RunnerRegistrationWizard({
    super.key,
    this.initialDistance,
    this.initialPickLater = false,
  });

  @override
  State<RunnerRegistrationWizard> createState() =>
      _RunnerRegistrationWizardState();
}

class _RunnerRegistrationWizardState extends State<RunnerRegistrationWizard> {
  int _currentStep = 0;
  bool _isLoading = false;
  String? _errorMessage;

  // Step 1: Distance & Category
  late String _selectedDistance;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  bool _pickRaceLater = false;
  List<Map<String, dynamic>> _appeals = [];

  // Step 2: Personal Details
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dobController = TextEditingController();
  String _selectedGender = 'Male';
  final _cityController = TextEditingController();
  final _stateController = TextEditingController(text: 'Bihar');
  final _pincodeController = TextEditingController();
  final _runningClubController = TextEditingController();

  // Step 3: Bib & Medical
  final _bibNameController = TextEditingController();
  String _selectedBloodGroup = 'B+';
  String _selectedTshirtSize = 'L';
  final _emergencyNameController = TextEditingController();
  final _emergencyRelationController = TextEditingController(text: 'Parent');
  final _emergencyPhoneController = TextEditingController();
  final _medicalNotesController = TextEditingController();
  final _estimatedFinishTimeController = TextEditingController();

  // Step 4: Addons & Coupon
  final List<String> _selectedAddonIds = [];
  final _couponController = TextEditingController();
  String? _appliedCoupon;

  // Step 5: Waiver
  bool _waiverAgreed = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDistance;
    _pickRaceLater = widget.initialPickLater;
    _selectedDistance =
        (initial != null && _categories.any((c) => c.distance == initial))
        ? initial
        : _categories.first.distance;
    _prefillFromUser();
    _loadEvents();
    _loadAppeals();
  }

  Future<void> _loadEvents() async {
    try {
      final live = await ApiClient().getPublicEvents();
      if (mounted && live.isNotEmpty) {
        setState(() {
          _categories = live;
          if (!_categories.any((c) => c.distance == _selectedDistance)) {
            _selectedDistance = _categories.first.distance;
          }
          // A closed / full race is never pre-selected: pick the first open one, else "choose later".
          final current = _categories.where(
            (c) => c.distance == _selectedDistance,
          );
          if (current.isNotEmpty && !_selectable(current.first)) {
            final open = _categories.where(_selectable);
            if (open.isNotEmpty) {
              _selectedDistance = open.first.distance;
            } else {
              _pickRaceLater = true;
            }
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _prefillFromUser() async {
    try {
      final user = await ApiClient().getMe();
      if (!mounted) return;
      if (user.role != null && user.role != ApiRole.RUNNER) {
        await RegistrationGuard.showAlreadyRegisteredDialog(
          context,
          user: user,
          attemptedRoleLabel: 'Runner',
        );
        if (mounted) Navigator.of(context).pop();
        return;
      }
      if (user.role == ApiRole.RUNNER) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()),
        );
        return;
      }
      final names = user.fullName.split(' ');
      _firstNameController.text = user.firstName.isNotEmpty
          ? user.firstName
          : names.first;
      _lastNameController.text = user.lastName.isNotEmpty
          ? user.lastName
          : (names.length > 1 ? names.sublist(1).join(' ') : '');
      _emailController.text = user.email;
      if (user.phone != null) _phoneController.text = user.phone!;
      final bib = (user.firstName.isNotEmpty ? user.firstName : user.fullName)
          .toUpperCase();
      _bibNameController.text = bib.length > 20 ? bib.substring(0, 20) : bib;
    } catch (_) {}
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _runningClubController.dispose();
    _bibNameController.dispose();
    _emergencyNameController.dispose();
    _emergencyRelationController.dispose();
    _emergencyPhoneController.dispose();
    _medicalNotesController.dispose();
    _estimatedFinishTimeController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  PriceQuote get _quote => PriceQuote.calculate(
    _selectedDistance,
    categories: _categories,
    selectedAddonIds: _selectedAddonIds,
    couponCode: _appliedCoupon,
  );

  Future<void> _selectDateOfBirth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(1998, 1, 1),
      firstDate: DateTime(1930),
      lastDate: DateTime(2022),
    );
    if (picked != null) {
      setState(() {
        _dobController.text =
            "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      });
    }
  }

  bool _validateCurrentStep() {
    setState(() => _errorMessage = null);
    if (_currentStep == 0) {
      final cat = _currentCategory;
      if (!_pickRaceLater && (cat == null || !_selectable(cat))) {
        setState(
          () => _errorMessage =
              'Choose an open race category, or choose your race later.',
        );
        return false;
      }
      final eft = _estimatedFinishTimeController.text.trim();
      if (cat != null &&
          cat.isTimed &&
          eft.isNotEmpty &&
          !RegExp(r'^\d{1,2}:[0-5]\d$').hasMatch(eft)) {
        setState(
          () => _errorMessage =
              'Expected finish time must look like H:MM, e.g. 3:30.',
        );
        return false;
      }
      return true;
    } else if (_currentStep == 1) {
      String? err;
      final cat = _currentCategory;
      final bib = _bibNameController.text.trim();
      if (_dobController.text.trim().isEmpty) {
        err = 'Please select your date of birth.';
      } else if (cat != null && _age != null && _age! < cat.minAge) {
        err =
            '${cat.distance} needs a minimum age of ${cat.minAge} on race day.';
      } else if (bib.isEmpty || bib.length > 16) {
        err = 'Enter the name on your bib (up to 16 characters).';
      }
      if (err != null) {
        setState(() => _errorMessage = err);
        return false;
      }
    } else if (_currentStep == 2) {
      String? err;
      final phone = _emergencyPhoneController.text.trim();
      if (_emergencyNameController.text.trim().length < 2) {
        err = 'Enter your emergency contact name.';
      } else if (!RegExp(r'^\d{10}$').hasMatch(phone)) {
        err = 'Enter a 10-digit emergency mobile number.';
      } else if (phone == _phoneController.text.trim()) {
        err = 'Your emergency contact must be someone other than you.';
      }
      if (err != null) {
        setState(() => _errorMessage = err);
        return false;
      }
    } else if (_currentStep == 3) {
      String? err;
      if (_cityController.text.trim().length < 2 ||
          _stateController.text.trim().length < 2) {
        err = 'Please enter your city and state.';
      } else if (!RegExp(r'^\d{6}$').hasMatch(_pincodeController.text.trim())) {
        err = 'Pincode must be 6 digits.';
      }
      if (err != null) {
        setState(() => _errorMessage = err);
        return false;
      }
    } else if (_currentStep == 4 && !_waiverAgreed) {
      setState(
        () => _errorMessage = 'You must agree to the event waiver to register.',
      );
      return false;
    }
    return true;
  }

  Future<void> _submitRegistration() async {
    if (!_waiverAgreed) {
      setState(
        () => _errorMessage = 'You must agree to the race waiver and terms.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final payload = {
        // Name, email and mobile are taken from the signed-in account by the backend.
        if (_pickRaceLater)
          'raceLater': true
        else
          'categoryDistance': _selectedDistance,
        'dateOfBirth': _dobController.text.trim(),
        'gender': _selectedGender,
        'bibName': _bibNameController.text.trim().toUpperCase(),
        'bloodGroup': _selectedBloodGroup,
        'tshirtSize': _selectedTshirtSize,
        'emergencyName': _emergencyNameController.text.trim(),
        'emergencyRelation': _emergencyRelationController.text.trim(),
        'emergencyPhone': _emergencyPhoneController.text.trim(),
        if (_medicalNotesController.text.trim().isNotEmpty)
          'medicalNotes': _medicalNotesController.text.trim(),
        'city': _cityController.text.trim(),
        'state': _stateController.text.trim(),
        'pincode': _pincodeController.text.trim(),
        'country': 'India',
        if (_runningClubController.text.trim().isNotEmpty)
          'runningClub': _runningClubController.text.trim(),
        if (!_pickRaceLater &&
            (_currentCategory?.isTimed ?? false) &&
            _estimatedFinishTimeController.text.trim().isNotEmpty)
          'estimatedFinishTime': _estimatedFinishTimeController.text.trim(),
        if (!_pickRaceLater) 'selectedAddons': _selectedAddonIds,
        if (!_pickRaceLater && _appliedCoupon != null)
          'couponCode': _appliedCoupon,
        'waiverAgreed': true,
      };

      final res = await ApiClient().registerRunner(payload);
      if (!mounted) return;

      if (_pickRaceLater || res['raceChosen'] == false) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()),
        );
        return;
      }

      final paymentStatus = res['paymentStatus'] as String? ?? 'PENDING';

      if (paymentStatus != 'CONFIRMED') {
        final fullReg = await ApiClient().getRunnerMe();
        if (!mounted) return;
        if (fullReg != null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => RunnerPaymentScreen(registration: fullReg),
            ),
          );
          return;
        }
      }

      // Navigate to Runner Dashboard
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const RunnerDashboardScreen()),
      );
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(
        () =>
            _errorMessage = 'Registration submission failed. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ---------------------------------------------------------------- race category helpers
  // Presentation copy mirrors the website (frontend/src/lib/raceCategory.ts); facts come from the API.
  static const List<String> _stepLabels = [
    'Race',
    'Runner & Bib',
    'Emergency',
    'Logistics',
    'Review',
  ];
  static const Map<String, (String, List<String>)> _copy = {
    '42.2': (
      'Flagship AIMS Timed',
      [
        'RFID Timing Chip on Bib',
        'Official Dry-Fit Race Jersey',
        'Heavy Finisher Alloy Medal',
      ],
    ),
    '21.1': (
      'Popular Timed',
      [
        'RFID Timing Chip on Bib',
        'Official Dry-Fit Race Jersey',
        'Heavy Finisher Alloy Medal',
      ],
    ),
    '10': (
      'Speed Timed Run',
      [
        'RFID Electronic Timing Bib',
        'Official Technical Running Tee',
        'Finisher Souvenir Medal',
      ],
    ),
    '5': (
      'Non-Timed / Community',
      [
        'Official Event T-Shirt',
        'Finisher Souvenir Medal',
        'Participation E-Certificate',
      ],
    ),
    '3': (
      'Open for All Ages',
      ['Event Participation Tee', 'Fun Run Medal', 'Heritage Breakfast Box'],
    ),
  };

  String _kmKey(String d) {
    final v = double.tryParse(d.replaceAll(RegExp(r'[^0-9.]'), ''));
    if (v == null) return d;
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  double _km(String d) {
    final v = double.tryParse(d.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
    if ((v - 42.2).abs() < 0.06) return 42.195;
    if ((v - 21.1).abs() < 0.06) return 21.0975;
    return v;
  }

  String _badgeFor(RaceCategory c) =>
      _copy[_kmKey(c.distance)]?.$1 ?? (c.isTimed ? 'Chip Timed' : 'Non-Timed');

  List<String> _inclusionsFor(RaceCategory c) {
    if (c.perks.isNotEmpty) return c.perks.take(3).toList();
    return _copy[_kmKey(c.distance)]?.$2 ??
        (c.isTimed
            ? const [
                'RFID Timing Chip on Bib',
                'Official Race T-Shirt',
                'Finisher Medal',
              ]
            : const [
                'Official Event T-Shirt',
                'Finisher Medal',
                'Participation E-Certificate',
              ]);
  }

  String _cutoff(int minutes) {
    final h = minutes ~/ 60, m = minutes % 60;
    if (h == 0) return '$m min';
    return m == 0 ? '$h h' : '$h h $m min';
  }

  String? _unavailableLabel(RaceCategory c) {
    if (c.isNotYetOpen) {
      final opens = DateTime.tryParse(c.registrationOpensAt ?? '');
      return opens == null
          ? 'Not open yet'
          : 'Opens ${DateFormat('d MMM yyyy').format(opens.toLocal())}';
    }
    if (c.isClosed) return 'Registration closed';
    if (c.isSoldOut) return 'Sold out';
    return null;
  }

  Map<String, dynamic>? _appealFor(RaceCategory c) {
    for (final a in _appeals) {
      if (a['categoryId'] == c.id) return a;
    }
    return null;
  }

  bool _appealApproved(Map<String, dynamic>? a) {
    if (a == null || a['status'] != 'APPROVED') return false;
    final exp = DateTime.tryParse('${a['expiresAt'] ?? ''}');
    return exp != null && exp.isAfter(DateTime.now());
  }

  bool _selectable(RaceCategory c) =>
      _unavailableLabel(c) == null || _appealApproved(_appealFor(c));

  RaceCategory? get _currentCategory {
    if (_pickRaceLater) return null;
    for (final c in _categories) {
      if (c.distance == _selectedDistance) return c;
    }
    return null;
  }

  void _chooseRace(RaceCategory c) {
    if (!_selectable(c)) return;
    setState(() {
      _pickRaceLater = false;
      _selectedDistance = c.distance;
      _errorMessage = null;
    });
  }

  Future<void> _loadAppeals() async {
    try {
      final list = await ApiClient().getMyAppeals();
      if (mounted) setState(() => _appeals = list);
    } catch (_) {}
  }

  Future<void> _requestLateEntry(RaceCategory cat) async {
    final reasonCtrl = TextEditingController();
    String? err;
    bool saving = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Request late entry · ${cat.distance}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Registration for ${cat.title} is closed. Tell the organisers why you need a place; '
                'if they approve, you can select this race for a limited time.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.slateMuted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: reasonCtrl,
                label: 'Reason',
                hint: 'e.g. I missed the deadline while travelling',
                maxLines: 4,
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(
                  err!,
                  style: const TextStyle(
                    color: AppTheme.errorRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              CustomButton(
                text: 'Send Request',
                isLoading: saving,
                width: double.infinity,
                onPressed: () async {
                  if (reasonCtrl.text.trim().length < 10) {
                    setSheet(
                      () => err = 'Please write at least 10 characters.',
                    );
                    return;
                  }
                  setSheet(() {
                    saving = true;
                    err = null;
                  });
                  try {
                    final appeal = await ApiClient().submitMyAppeal(
                      categoryId: cat.id ?? '',
                      reason: reasonCtrl.text,
                    );
                    if (!mounted) return;
                    setState(
                      () => _appeals = [
                        appeal,
                        ..._appeals.where((a) => a['categoryId'] != cat.id),
                      ],
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Late-entry request sent. We will let you know once it is reviewed.',
                        ),
                      ),
                    );
                  } on ApiException catch (e) {
                    setSheet(() {
                      saving = false;
                      err = e.message;
                    });
                  } catch (_) {
                    setSheet(() {
                      saving = false;
                      err = 'Could not send the request. Please try again.';
                    });
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
    reasonCtrl.dispose();
  }

  void _goBack() {
    if (_currentStep == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _currentStep--;
      _errorMessage = null;
    });
  }

  void _goNext() {
    if (!_validateCurrentStep()) return;
    if (_currentStep < 4) {
      setState(() => _currentStep++);
    } else {
      _submitRegistration();
    }
  }

  // ---------------------------------------------------------------- layout

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(
          title: const Text('Runner Registration'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _goBack,
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(64),
            child: _buildStepper(),
          ),
        ),
        bottomNavigationBar: _buildSummaryBar(),
        body: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.crimsonBorder),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppTheme.crimsonPrimary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppTheme.crimsonPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: KeyedSubtree(
                    key: ValueKey(_currentStep),
                    child: [
                      _buildStep0Category,
                      _buildStep1Personal,
                      _buildStep2BibAndMedical,
                      _buildStep3AddonsAndCoupon,
                      _buildStep4Review,
                    ][_currentStep](),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepper() {
    return Container(
      color: AppTheme.surfaceElevated,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(5, (i) {
          final done = i < _currentStep, current = i == _currentStep;
          final color = done
              ? AppTheme.successGreen
              : (current ? AppTheme.crimsonPrimary : AppTheme.borderLight);
          return Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 2,
                        color: i == 0
                            ? Colors.transparent
                            : (i <= _currentStep
                                  ? color
                                  : AppTheme.borderLight),
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: current ? 28 : 24,
                      height: current ? 28 : 24,
                      decoration: BoxDecoration(
                        color: done || current ? color : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 1.5),
                        boxShadow: current
                            ? [
                                BoxShadow(
                                  color: AppTheme.crimsonPrimary.withValues(
                                    alpha: 0.25,
                                  ),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: done
                          ? const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: Colors.white,
                            )
                          : Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: current
                                    ? Colors.white
                                    : AppTheme.slateMuted,
                              ),
                            ),
                    ),
                    Expanded(
                      child: Container(
                        height: 2,
                        color: i == 4
                            ? Colors.transparent
                            : (done
                                  ? AppTheme.successGreen
                                  : AppTheme.borderLight),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _stepLabels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                    color: current
                        ? AppTheme.obsidianHeadings
                        : AppTheme.slateMuted,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  /// Sticky bottom bar: running total (tap for full order summary + coupon) and the step action.
  Widget _buildSummaryBar() {
    final cat = _currentCategory;
    final q = _quote;
    final isLast = _currentStep == 4;
    final action = isLast
        ? (cat == null ? 'Save & Finish' : 'Confirm & Pay')
        : 'Continue';
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppTheme.borderLight)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _openOrderSummary,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat == null
                              ? 'Race: choose later'
                              : '${cat.distance} · ${cat.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.slateMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              cat == null ? 'Nothing to pay now' : '₹${q.net}',
                              style: TextStyle(
                                fontSize: cat == null ? 15 : 22,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.obsidianHeadings,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.keyboard_arrow_up_rounded,
                              size: 18,
                              color: AppTheme.slateMuted,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _goNext,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(action),
                            const SizedBox(width: 6),
                            const Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openOrderSummary() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final cat = _currentCategory;
          final q = _quote;
          Widget row(String l, String v, {bool bold = false, Color? color}) =>
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l,
                        style: TextStyle(
                          fontSize: 13,
                          color: bold
                              ? AppTheme.obsidianHeadings
                              : AppTheme.slateMuted,
                          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      v,
                      style: TextStyle(
                        fontSize: bold ? 22 : 13,
                        fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                        color: color ?? AppTheme.obsidianHeadings,
                      ),
                    ),
                  ],
                ),
              );
          void apply() {
            setState(
              () =>
                  _appliedCoupon = _couponController.text.trim().toUpperCase(),
            );
            setSheet(() {});
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Order summary',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          cat?.title ?? 'Choose your race later',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                      ),
                      if (cat != null)
                        Text(cat.distance, style: _distanceStyle(22)),
                    ],
                  ),
                  const Divider(height: 24),
                  if (cat == null)
                    const Text(
                      'Save your runner details today. Nothing to pay until you pick a race from your runner portal.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.slateMuted,
                        height: 1.45,
                      ),
                    )
                  else ...[
                    row(
                      'Base registration (${cat.distance})',
                      '₹${q.category.fee}',
                    ),
                    for (final a in q.addons) row(a.title, '₹${a.price}'),
                    if (q.discount > 0)
                      row(
                        'Coupon ${q.coupon}',
                        '−₹${q.discount}',
                        color: AppTheme.successGreen,
                      ),
                    const Divider(height: 20),
                    row('Total payable', '₹${q.net}', bold: true),
                    const Text(
                      'Includes all taxes and timing chip',
                      style: TextStyle(fontSize: 11, color: AppTheme.coolGrey),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Coupon code',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _couponController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              hintText: 'e.g. RAJGIR100',
                              isDense: true,
                            ),
                            onSubmitted: (_) => apply(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: apply,
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                    if (_appliedCoupon != null &&
                        _appliedCoupon!.isNotEmpty &&
                        q.discount == 0)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'This coupon is not valid.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.errorRed,
                          ),
                        ),
                      ),
                  ],
                  const Divider(height: 28),
                  const Text(
                    'Every registration includes',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  const Wrap(
                    spacing: 18,
                    runSpacing: 10,
                    children: [
                      _Include(Icons.timer_outlined, 'RFID bib chip'),
                      _Include(Icons.checkroom_rounded, 'Dry-fit jersey'),
                      _Include(Icons.military_tech_outlined, 'Finisher medal'),
                      _Include(Icons.description_outlined, 'E-certificate'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 14,
                          color: AppTheme.successGreen,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Secure, encrypted registration',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  TextStyle _distanceStyle(
    double size, {
    Color color = AppTheme.obsidianHeadings,
  }) => GoogleFonts.barlowCondensed(
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: 1,
    color: color,
  );

  // ---------------------------------------------------------------- step 1: race category

  Widget _buildStep0Category() {
    final anyOpen = _categories.any(_selectable);
    final cat = _currentCategory;
    final exampleFinish = cat == null
        ? '3:30'
        : () {
            final mins = (_km(cat.distance) * 6).round();
            return '${mins ~/ 60}:${(mins % 60).toString().padLeft(2, '0')}';
          }();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.stupaGoldLight,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.stupaGoldBorder),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.place_outlined,
                size: 13,
                color: AppTheme.stupaGoldDark,
              ),
              SizedBox(width: 4),
              Text(
                'Rajgir, Bihar · November 2027',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.stupaGoldDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text('CHOOSE YOUR RACE', style: _distanceStyle(30)),
        const SizedBox(height: 6),
        const Text(
          'Select your preferred challenge, or save your details now and choose your race later from your runner portal.',
          style: TextStyle(
            fontSize: 13.5,
            color: AppTheme.slateMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        if (!anyOpen) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Text(
              _categories.isEmpty
                  ? 'Races have not been announced yet. Save your runner details now and choose your race as soon as registration opens.'
                  : 'No race is open for registration right now. Save your runner details now and choose your race as soon as registration opens.',
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF1E40AF),
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        for (final c in _categories) _raceCard(c),
        _chooseLaterCard(),
        if (cat != null && cat.isTimed) ...[
          const SizedBox(height: 6),
          CustomTextField(
            controller: _estimatedFinishTimeController,
            label: 'Expected finish time (optional)',
            hint: 'H:MM',
            keyboardType: TextInputType.datetime,
          ),
          const SizedBox(height: 6),
          Text(
            'HH:MM, e.g. $exampleFinish (about 6 min/km). Cut-off ${_cutoff(cat.cutoffMinutes)}. Used to place you in a start wave.',
            style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
          ),
        ],
      ],
    );
  }

  Widget _cardShell({
    required bool selected,
    required bool enabled,
    required VoidCallback? onTap,
    required Widget child,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFFFF5F5) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? AppTheme.crimsonPrimary : AppTheme.borderLight,
          width: selected ? 1.8 : 1,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: AppTheme.crimsonPrimary.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Opacity(
            opacity: enabled ? 1 : 0.55,
            child: Padding(padding: const EdgeInsets.all(14), child: child),
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, {required bool active, Color? color}) {
    final c = color ?? (active ? AppTheme.crimsonPrimary : AppTheme.slateMuted);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c),
      ),
    );
  }

  Widget _checkLine(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.check_circle_outline_rounded,
          size: 16,
          color: Color(0xFF15803D),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppTheme.charcoalBody,
              height: 1.3,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _raceCard(RaceCategory c) {
    final appeal = _appealFor(c);
    final approved = _appealApproved(appeal);
    final unavailable = _unavailableLabel(c);
    final selectable = unavailable == null || approved;
    final selected =
        selectable && !_pickRaceLater && _selectedDistance == c.distance;
    final spots = c.spotsLeft;
    final canAppeal =
        unavailable != null &&
        (spots == null || spots > 0) &&
        !approved &&
        (c.id ?? '').isNotEmpty;
    final status = approved
        ? (selected ? 'Selected (Approved)' : 'Late entry approved')
        : unavailable ??
              (selected
                  ? 'Selected'
                  : (spots != null && spots <= 25
                        ? 'Only $spots left'
                        : 'Select category'));
    final statusColor = approved
        ? const Color(0xFF15803D)
        : !selectable
        ? AppTheme.slateMuted
        : selected
        ? AppTheme.crimsonPrimary
        : AppTheme.charcoalBody;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cardShell(
            selected: selected,
            enabled: selectable,
            onTap: selectable ? () => _chooseRace(c) : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _pill(
                      approved ? 'Late Entry Approved' : _badgeFor(c),
                      active: selected,
                      color: approved ? const Color(0xFF15803D) : null,
                    ),
                    const Spacer(),
                    Text(
                      'Min age: ${c.minAge}y',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        key: ValueKey(selected),
                        size: 20,
                        color: selected
                            ? AppTheme.crimsonPrimary
                            : AppTheme.coolGrey,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        c.distance,
                        style: _distanceStyle(
                          40,
                          color: selectable
                              ? AppTheme.obsidianHeadings
                              : AppTheme.slateMuted,
                        ),
                      ),
                    ),
                    Text(
                      '₹${c.fee}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  c.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.charcoalBody,
                  ),
                ),
                const Divider(height: 20),
                for (final inc in _inclusionsFor(c)) _checkLine(inc),
                const Divider(height: 16),
                Row(
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      size: 14,
                      color: AppTheme.slateMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Cutoff: ${_cutoff(c.cutoffMinutes)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (canAppeal)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 0, 0),
              child: appeal?['status'] == 'PENDING'
                  ? const Text(
                      'Late-entry appeal pending admin review',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309),
                      ),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Text(
                            appeal?['status'] == 'REJECTED'
                                ? 'Previous appeal declined'
                                : appeal?['status'] == 'USED'
                                ? 'Your earlier late-entry pass has been used'
                                : appeal?['status'] == 'APPROVED'
                                ? 'Your earlier approval has expired'
                                : 'Missed the deadline?',
                            style: TextStyle(
                              fontSize: 12,
                              color: appeal?['status'] == 'REJECTED'
                                  ? AppTheme.errorRed
                                  : AppTheme.slateMuted,
                            ),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => _requestLateEntry(c),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          child: Text(
                            appeal == null ? 'Request Late Entry' : 'Re-appeal',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  Widget _chooseLaterCard() {
    final selected = _pickRaceLater;
    return _cardShell(
      selected: selected,
      enabled: true,
      onTap: () => setState(() {
        _pickRaceLater = true;
        _errorMessage = null;
      }),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _pill('Decide later', active: selected),
              const Spacer(),
              Icon(
                Icons.event_repeat_rounded,
                size: 20,
                color: selected ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Choose later', style: _distanceStyle(32)),
          const SizedBox(height: 4),
          const Text(
            "I'll pick my race from my runner portal",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppTheme.charcoalBody,
            ),
          ),
          const Divider(height: 20),
          _checkLine('Save your runner details today'),
          _checkLine('Nothing to pay until you pick a race'),
          _checkLine('Places are not held until you pick a race'),
          const Divider(height: 16),
          Text(
            selected ? 'Selected' : 'Choose my race later',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: selected ? AppTheme.crimsonPrimary : AppTheme.charcoalBody,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- shared form pieces (steps 2-5)

  static const _relations = [
    'Parent',
    'Spouse',
    'Sibling',
    'Relative',
    'Friend',
    'Coach',
    'Other',
  ];
  static const _addonBlurbs = {
    'hoodie': 'Premium fleece hoodie with embroidered 2027 heritage crest.',
    'transit_patna':
        'Patna Jn. ↔ Rajgir Race Village scheduled air-conditioned coach.',
    'transit_gaya':
        'Gaya ↔ Rajgir Race Village scheduled air-conditioned coach.',
    'pasta_party':
        'Athlete nutritionist-approved pasta & carb buffet on race eve.',
  };

  Widget _stepHeader(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppTheme.crimsonSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: AppTheme.crimsonPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.slateMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel({required Widget child, Color? color}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.borderLight),
    ),
    child: child,
  );

  Widget _fieldLabel(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppTheme.charcoalBody,
      ),
    ),
  );

  Widget _segment(
    List<String> options,
    String value,
    ValueChanged<String> onChanged,
  ) {
    return Row(
      children: [
        for (final o in options)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: o == options.last ? 0 : 8),
              child: Material(
                color: value == o ? const Color(0xFFFEE2E2) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => onChanged(o)),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: value == o
                            ? AppTheme.crimsonPrimary
                            : AppTheme.borderLight,
                        width: value == o ? 1.4 : 1,
                      ),
                    ),
                    child: Text(
                      o,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: value == o
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: value == o
                            ? AppTheme.crimsonPrimary
                            : AppTheme.charcoalBody,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _dropdown(
    String value,
    List<String> items,
    ValueChanged<String> onChanged,
  ) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: items.contains(value) ? value : items.first,
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => onChanged(v));
          },
        ),
      ),
    );
  }

  int? get _age {
    final dob = DateTime.tryParse(_dobController.text.trim());
    if (dob == null) return null;
    final race = DateTime(2027, 11, 21);
    var a = race.year - dob.year;
    if (race.month < dob.month ||
        (race.month == dob.month && race.day < dob.day)) {
      a--;
    }
    return a;
  }

  // ---------------------------------------------------------------- step 2: runner & bib

  Widget _buildStep1Personal() {
    final cat = _currentCategory;
    final bib = _bibNameController.text.trim().toUpperCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeader(
          Icons.person_outline_rounded,
          'Participant and bib personalization',
          'Your custom name will be printed directly onto your official race bib timing chip.',
        ),
        _panel(
          color: AppTheme.inputFill,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Expanded(
                    child: Text(
                      'Participant (your account)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    'Registering as yourself',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final (l, v) in [
                (
                  'Name',
                  '${_firstNameController.text} ${_lastNameController.text}'
                      .trim(),
                ),
                ('Email', _emailController.text),
                (
                  'Mobile',
                  _phoneController.text.isEmpty
                      ? ''
                      : '+91 ${_phoneController.text}',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 60,
                        child: Text(
                          l,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.slateMuted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          v.isEmpty ? '-' : v,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              const Text(
                'Your name must match your photo ID; it is checked at bib collection. You can correct your name and mobile later from your runner profile.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.slateMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        CustomTextField(
          controller: _dobController,
          label: 'Date of birth *',
          hint: 'YYYY-MM-DD',
          readOnly: true,
          prefixIcon: Icons.cake_outlined,
          onTap: _selectDateOfBirth,
        ),
        if (_age != null && cat != null) ...[
          const SizedBox(height: 6),
          Text(
            _age! < cat.minAge
                ? 'You will be $_age on race day; ${cat.distance} needs a minimum age of ${cat.minAge}.'
                : 'Age on race day: $_age',
            style: TextStyle(
              fontSize: 12,
              color: _age! < cat.minAge
                  ? AppTheme.errorRed
                  : AppTheme.slateMuted,
            ),
          ),
        ],
        const SizedBox(height: 16),
        _fieldLabel('Gender *'),
        _segment(
          const ['Male', 'Female', 'Other'],
          _selectedGender,
          (v) => _selectedGender = v,
        ),
        const SizedBox(height: 16),
        CustomTextField(
          controller: _bibNameController,
          label: 'Name on race bib *',
          hint: 'e.g. RAHUL K',
          maxLength: 16,
          onChanged: (_) => setState(() {}),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${_bibNameController.text.length}/16 characters max',
            style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
          ),
        ),
        const SizedBox(height: 12),
        _fieldLabel('Blood group *'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final g in AppConstants.bloodGroups)
              ChoiceChip(
                label: Text(g),
                selected: _selectedBloodGroup == g,
                onSelected: (_) => setState(() => _selectedBloodGroup = g),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _fieldLabel('T-shirt size *')),
            TextButton(
              onPressed: _showSizeChart,
              child: const Text('Size chart'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in const ['XS', 'S', 'M', 'L', 'XL', 'XXL', '3XL'])
              ChoiceChip(
                label: Text(s),
                selected: _selectedTshirtSize == s,
                onSelected: (_) => setState(() => _selectedTshirtSize = s),
              ),
          ],
        ),
        const SizedBox(height: 20),
        _fieldLabel('Live race bib preview'),
        _bibPreview(cat?.distance ?? 'RACE', bib.isEmpty ? 'YOUR NAME' : bib),
      ],
    );
  }

  Widget _bibPreview(String distance, String name) {
    const bibColors = {
      '42.2': Color(0xFFE31B23),
      '21.1': Color(0xFF1D4ED8),
      '10': Color(0xFF15803D),
      '5': Color(0xFFF5A623),
      '3': Color(0xFF7C3AED),
    };
    final color = bibColors[_kmKey(distance)] ?? const Color(0xFF0F766E);
    final ink = _kmKey(distance) == '5'
        ? const Color(0xFF111827)
        : Colors.white;
    return AspectRatio(
      aspectRatio: 1.6,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Container(
              color: color,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Text(
                    'RAJGIR MARATHON 2027',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: ink,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    distance,
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '10329',
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 44,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        name,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: AppTheme.inputFill,
              child: const Row(
                children: [
                  Icon(
                    Icons.sensors_rounded,
                    size: 13,
                    color: AppTheme.successGreen,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'RFID verified · Timing chip',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                  Spacer(),
                  Text(
                    'RUN THROUGH HISTORY',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSizeChart() {
    const rows = [
      ('XS', '34"', '86 cm'),
      ('S', '36"', '91 cm'),
      ('M', '38"', '97 cm'),
      ('L', '40"', '102 cm'),
      ('XL', '42"', '107 cm'),
      ('XXL', '44"', '112 cm'),
      ('3XL', '46"', '117 cm'),
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'T-shirt size chart',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Chest measurement of the dry-fit race jersey.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
            ),
            const SizedBox(height: 12),
            for (final (s, inch, cm) in rows)
              InkWell(
                onTap: () {
                  setState(() => _selectedTshirtSize = s);
                  Navigator.pop(ctx);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 56,
                        child: Text(
                          s,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Chest $inch',
                          style: const TextStyle(color: AppTheme.charcoalBody),
                        ),
                      ),
                      Text(
                        cm,
                        style: const TextStyle(color: AppTheme.slateMuted),
                      ),
                      if (_selectedTshirtSize == s) ...[
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: AppTheme.crimsonPrimary,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- step 3: emergency & health

  Widget _buildStep2BibAndMedical() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeader(
          Icons.medical_services_outlined,
          'Emergency contact and medical information',
          'Required by race medical marshals for emergency assistance on the course.',
        ),
        CustomTextField(
          controller: _emergencyNameController,
          label: 'Emergency contact name *',
          hint: 'Contact person',
        ),
        const SizedBox(height: 16),
        _fieldLabel('Relationship *'),
        _dropdown(
          _relations.contains(_emergencyRelationController.text)
              ? _emergencyRelationController.text
              : 'Parent',
          _relations,
          (v) => _emergencyRelationController.text = v,
        ),
        const SizedBox(height: 16),
        CustomTextField(
          controller: _emergencyPhoneController,
          label: 'Emergency mobile (+91) *',
          hint: '10-digit mobile',
          keyboardType: TextInputType.phone,
          maxLength: 10,
        ),
        const SizedBox(height: 16),
        CustomTextField(
          controller: _medicalNotesController,
          label: 'Medical notes, drug allergies or pre-existing conditions (optional)',
          hint: 'e.g. Asthma, Penicillin allergy, Hypertension. Leave blank if none.',
          maxLines: 4,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- step 4: logistics & add-ons

  Widget _buildStep3AddonsAndCoupon() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeader(
          Icons.local_shipping_outlined,
          'Location and optional event add-ons',
          'Kit collection details and optional athlete shuttles or souvenir merchandise.',
        ),
        CustomTextField(
          controller: _cityController,
          label: 'City *',
          hint: 'e.g. Patna, Nalanda, Delhi',
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CustomTextField(
                controller: _stateController,
                label: 'State *',
                hint: 'e.g. Bihar',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomTextField(
                controller: _pincodeController,
                label: 'Pincode *',
                hint: '6-digit pincode',
                keyboardType: TextInputType.number,
                maxLength: 6,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        CustomTextField(
          controller: _runningClubController,
          label: 'Running club / corporate team (optional)',
          hint: 'e.g. Patna Striders, Bihar Police, TCS FitClub',
        ),
        if (!_pickRaceLater) ...[
          const SizedBox(height: 22),
          const Text(
            'Enhance your marathon experience (optional add-ons)',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 10),
          for (final a in kAvailableAddons)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _cardShell(
                selected: _selectedAddonIds.contains(a.id),
                enabled: true,
                onTap: () => setState(() {
                  _selectedAddonIds.contains(a.id)
                      ? _selectedAddonIds.remove(a.id)
                      : _selectedAddonIds.add(a.id);
                }),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _selectedAddonIds.contains(a.id)
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      color: _selectedAddonIds.contains(a.id)
                          ? AppTheme.crimsonPrimary
                          : AppTheme.coolGrey,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (_addonBlurbs[a.id] != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              _addonBlurbs[a.id]!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.slateMuted,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '+₹${a.price}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------- step 5: waiver & review

  Widget _buildStep4Review() {
    final cat = _currentCategory;
    Widget row(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              l,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.slateMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    const declarations = [
      'I declare that I am physically fit and have sufficiently trained for participating in the Rajgir Marathon 2027.',
      'I understand that running long distances involves inherent risk of physical injury. I hereby release the event organizers, sponsors, volunteers, and the State of Bihar from any claims resulting from my participation.',
      'I authorize the medical team to administer emergency treatment if required.',
      'I agree that the registration fee is non-transferable and non-refundable.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stepHeader(
          Icons.fact_check_outlined,
          'Waiver, declaration and final review',
          'Please review your registration details and agree to the event liability disclaimer.',
        ),
        _panel(
          child: Column(
            children: [
              row(
                'Runner',
                '${_firstNameController.text} ${_lastNameController.text} ($_selectedGender${_age != null ? ', ${_age}y' : ''})',
              ),
              const Divider(height: 1),
              row(
                'Category',
                cat == null ? 'Choose later' : '${cat.distance} (${cat.title})',
              ),
              const Divider(height: 1),
              row('Name on bib', _bibNameController.text.trim().toUpperCase()),
              const Divider(height: 1),
              row(
                'Contact',
                '${_emailController.text}${_phoneController.text.isEmpty ? '' : ' | +91 ${_phoneController.text}'}',
              ),
              const Divider(height: 1),
              row(
                'Emergency',
                '${_emergencyNameController.text} (${_emergencyRelationController.text}) | +91 ${_emergencyPhoneController.text}',
              ),
              const Divider(height: 1),
              row('Apparel size', 'Size $_selectedTshirtSize (Dry-Fit)'),
              if (cat != null &&
                  _estimatedFinishTimeController.text.trim().isNotEmpty) ...[
                const Divider(height: 1),
                row('Finish time', _estimatedFinishTimeController.text.trim()),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _panel(
          color: AppTheme.warmHeritage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Participant declaration and assumption of risk',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < declarations.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${i + 1}. ${declarations[i]}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      color: AppTheme.charcoalBody,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => setState(() => _waiverAgreed = !_waiverAgreed),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _waiverAgreed,
                    onChanged: (v) =>
                        setState(() => _waiverAgreed = v ?? false),
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'I have read, understood, and accept the event rules, terms and conditions, and medical liability waiver. *',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Include extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Include(this.icon, this.label);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppTheme.crimsonPrimary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.charcoalBody,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
