import 'package:flutter/material.dart';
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
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import 'runner_dashboard_screen.dart';
import 'runner_payment_screen.dart';

class RunnerRegistrationWizard extends StatefulWidget {
  final String? initialDistance;
  const RunnerRegistrationWizard({super.key, this.initialDistance});

  @override
  State<RunnerRegistrationWizard> createState() => _RunnerRegistrationWizardState();
}

class _RunnerRegistrationWizardState extends State<RunnerRegistrationWizard> {
  int _currentStep = 0;
  bool _isLoading = false;
  String? _errorMessage;

  // Step 1: Distance & Category
  late String _selectedDistance;
  bool _raceLater = false;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;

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
  bool _waiverAgreed = true;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDistance;
    final openCats = _categories.where((c) => c.isOpenForRegistration).toList();
    if (initial != null && openCats.any((c) => c.distance == initial)) {
      _selectedDistance = initial;
    } else if (openCats.isNotEmpty) {
      _selectedDistance = openCats.first.distance;
    } else {
      _selectedDistance = _categories.first.distance;
      _raceLater = true;
    }
    _prefillFromUser();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    try {
      final live = await ApiClient().getPublicEvents();
      if (mounted && live.isNotEmpty) {
        setState(() {
          _categories = live;
          final currentIsOpen = _categories.any((c) => c.distance == _selectedDistance && c.isOpenForRegistration);
          if (!currentIsOpen) {
            final openCats = _categories.where((c) => c.isOpenForRegistration).toList();
            if (openCats.isNotEmpty) {
              _selectedDistance = openCats.first.distance;
            } else {
              _raceLater = true;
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
        _firstNameController.text = user.firstName.isNotEmpty ? user.firstName : names.first;
        _lastNameController.text =
            user.lastName.isNotEmpty ? user.lastName : (names.length > 1 ? names.sublist(1).join(' ') : '');
        _emailController.text = user.email;
        if (user.phone != null) _phoneController.text = user.phone!;
        final bib = (user.firstName.isNotEmpty ? user.firstName : user.fullName).toUpperCase();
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
      if (!_raceLater) {
        final selected = _categories.where((c) => c.distance == _selectedDistance).firstOrNull;
        if (selected != null && !selected.isOpenForRegistration) {
          setState(() => _errorMessage = 'This race category is not open for registration right now. Pick another or choose your race later.');
          return false;
        }
      }
      return true;
    } else if (_currentStep == 1) {
      if (_dobController.text.trim().isEmpty) {
        setState(() => _errorMessage = 'Please select your Date of Birth.');
        return false;
      }
      if (_cityController.text.trim().isEmpty || _pincodeController.text.trim().isEmpty) {
        setState(() => _errorMessage = 'Please enter your city and pincode.');
        return false;
      }
      if (!RegExp(r'^\d{6}$').hasMatch(_pincodeController.text.trim())) {
        setState(() => _errorMessage = 'Pincode must be 6 digits.');
        return false;
      }
    } else if (_currentStep == 2) {
      final bib = _bibNameController.text.trim();
      if (bib.isEmpty || bib.length > 20) {
        setState(() => _errorMessage = 'Please enter a Bib Name (up to 20 characters).');
        return false;
      }
      if (_emergencyNameController.text.trim().isEmpty ||
          !RegExp(r'^\d{10}$').hasMatch(_emergencyPhoneController.text.trim())) {
        setState(() => _errorMessage = 'Please provide emergency contact name and a 10-digit mobile number.');
        return false;
      }
      final eft = _estimatedFinishTimeController.text.trim();
      if (eft.isNotEmpty && !RegExp(r'^\d{1,2}:[0-5]\d$').hasMatch(eft)) {
        setState(() => _errorMessage = 'Expected finish time must look like HH:MM.');
        return false;
      }
    }
    return true;
  }

  Future<void> _submitRegistration() async {
    if (!_waiverAgreed) {
      setState(() => _errorMessage = 'You must agree to the race waiver and terms.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final payload = <String, dynamic>{
        // Name, email and mobile are taken from the signed-in account by the backend.
        if (_raceLater) 'raceLater': true else 'categoryDistance': _selectedDistance,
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
        if (!_raceLater && _estimatedFinishTimeController.text.trim().isNotEmpty)
          'estimatedFinishTime': _estimatedFinishTimeController.text.trim(),
        if (!_raceLater) 'selectedAddons': _selectedAddonIds,
        if (!_raceLater && _appliedCoupon != null) 'couponCode': _appliedCoupon,
        'waiverAgreed': true,
      };

      final res = await ApiClient().registerRunner(payload);
      final isRaceLater = res['raceLater'] as bool? ?? _raceLater;
      final paymentStatus = res['paymentStatus'] as String? ?? 'PENDING';

      if (!mounted) return;

      if (!isRaceLater && paymentStatus != 'CONFIRMED') {
        final fullReg = await ApiClient().getRunnerMe();
        if (!mounted) return;
        if (fullReg != null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => RunnerPaymentScreen(registration: fullReg)),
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
      setState(() => _errorMessage = 'Registration submission failed. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Runner Registration'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: AppTheme.surfaceElevated,
            child: Row(
              children: List.generate(5, (index) {
                final isDone = index < _currentStep;
                final isCurrent = index == _currentStep;
                return Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: isDone
                              ? AppTheme.successGreen
                              : isCurrent
                                  ? AppTheme.crimsonPrimary
                                  : AppTheme.borderLight,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: isDone
                              ? const Icon(Icons.check, size: 14, color: Colors.white)
                              : Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isCurrent ? Colors.white : AppTheme.slateMuted,
                                  ),
                                ),
                        ),
                      ),
                      if (index < 4)
                        Expanded(
                          child: Container(
                            height: 2,
                            color: isDone ? AppTheme.successGreen : AppTheme.borderLight,
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.crimsonSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.crimsonBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: AppTheme.crimsonPrimary, size: 20),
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

              // Dynamic Step View
              if (_currentStep == 0) _buildStep0Category(),
              if (_currentStep == 1) _buildStep1Personal(),
              if (_currentStep == 2) _buildStep2BibAndMedical(),
              if (_currentStep == 3) _buildStep3AddonsAndCoupon(),
              if (_currentStep == 4) _buildStep4Review(),

              const SizedBox(height: 28),

              // Bottom Navigation Controls
              Row(
                children: [
                  if (_currentStep > 0) ...[
                    Expanded(
                      flex: 1,
                      child: CustomButton(
                        text: 'Back',
                        variant: ButtonVariant.outline,
                        onPressed: () {
                          setState(() {
                            if (_raceLater && _currentStep == 4) {
                              _currentStep = 2;
                            } else {
                              _currentStep--;
                            }
                            _errorMessage = null;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 2,
                    child: CustomButton(
                      text: _currentStep == 4
                          ? (_raceLater ? 'Save Details & Continue' : 'Confirm & Register (₹${_quote.net})')
                          : 'Continue',
                      isLoading: _isLoading,
                      onPressed: () {
                        if (_validateCurrentStep()) {
                          if (_currentStep < 4) {
                            setState(() {
                              if (_raceLater && _currentStep == 2) {
                                _currentStep = 4;
                              } else {
                                _currentStep++;
                              }
                            });
                          } else {
                            _submitRegistration();
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep0Category() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Your Race Category',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choose the distance matching your endurance target for the Rajgir Heritage course.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 16),
        ..._categories.map((cat) {
          final isOpen = cat.isOpenForRegistration;
          final isSelected = !_raceLater && _selectedDistance == cat.distance;
          String? statusNote;
          if (cat.registrationState == 'NOT_YET_OPEN') {
            statusNote = cat.registrationOpensAt != null
                ? 'Opens ${DateFormat('d MMM, h:mm a').format(cat.registrationOpensAt!.toLocal())}'
                : 'Opens Soon';
          } else if (cat.registrationState == 'CLOSED') {
            statusNote = 'Closed';
          } else if (cat.isSoldOut) {
            statusNote = 'Sold Out';
          }
          return Opacity(
            opacity: isOpen ? 1.0 : 0.55,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              child: StatusCard(
                onTap: isOpen
                    ? () => setState(() {
                          _raceLater = false;
                          _selectedDistance = cat.distance;
                        })
                    : null,
                backgroundColor: isSelected ? AppTheme.crimsonSoft : AppTheme.surfaceElevated,
                border: Border.all(
                  color: isSelected ? AppTheme.crimsonPrimary : AppTheme.borderLight,
                  width: isSelected ? 1.8 : 1.0,
                ),
                child: Row(
                  children: [
                    Radio<String>(
                      value: cat.distance,
                      groupValue: _raceLater ? null : _selectedDistance,
                      activeColor: AppTheme.crimsonPrimary,
                      onChanged: isOpen
                          ? (val) {
                              if (val != null) {
                                setState(() {
                                  _raceLater = false;
                                  _selectedDistance = val;
                                });
                              }
                            }
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isSelected ? AppTheme.crimsonPrimary : AppTheme.obsidianHeadings,
                            ),
                          ),
                          Text(
                            cat.description,
                            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '₹${cat.fee}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.obsidianHeadings,
                                ),
                              ),
                              MetricBadge(
                                label: 'Min Age: ${cat.minAge}',
                                variant: BadgeVariant.neutral,
                              ),
                              if (statusNote != null)
                                MetricBadge(
                                  label: statusNote,
                                  variant: BadgeVariant.warning,
                                )
                              else if (cat.spotsLeft != null)
                                MetricBadge(
                                  label: '${cat.spotsLeft} left',
                                  variant: BadgeVariant.success,
                                ),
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
        const SizedBox(height: 4),
        StatusCard(
          onTap: () => setState(() => _raceLater = true),
          backgroundColor: _raceLater ? AppTheme.crimsonSoft : AppTheme.surfaceElevated,
          border: Border.all(
            color: _raceLater ? AppTheme.crimsonPrimary : AppTheme.borderLight,
            width: _raceLater ? 1.8 : 1.0,
          ),
          child: Row(
            children: [
              Radio<bool>(
                value: true,
                groupValue: _raceLater,
                activeColor: AppTheme.crimsonPrimary,
                onChanged: (val) {
                  if (val == true) setState(() => _raceLater = true);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose my race later',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _raceLater ? AppTheme.crimsonPrimary : AppTheme.obsidianHeadings,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Save your personal & medical details now. Pick your distance and pay later from your Runner Hub.',
                      style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep1Personal() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Athlete Personal Details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 6),
        const Text(
          'Accurate information is required for official race results and emergency response.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: CustomTextField(
                controller: _firstNameController,
                label: 'First Name',
                readOnly: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomTextField(
                controller: _lastNameController,
                label: 'Last Name',
                readOnly: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _emailController,
          label: 'Email Address',
          readOnly: true,
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _phoneController,
          label: 'Mobile Number',
          readOnly: true,
        ),
        const SizedBox(height: 6),
        const Text(
          'Name, email and mobile come from your account.',
          style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: CustomTextField(
                controller: _dobController,
                label: 'Date of Birth',
                hint: 'YYYY-MM-DD',
                readOnly: true,
                onTap: _selectDateOfBirth,
                suffixIcon: const Icon(Icons.calendar_today_rounded, size: 18, color: AppTheme.coolGrey),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Gender', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedGender,
                        items: ['Male', 'Female', 'Other']
                            .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedGender = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: CustomTextField(
                controller: _cityController,
                label: 'City',
                hint: 'e.g. Patna',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomTextField(
                controller: _pincodeController,
                label: 'Pincode',
                hint: '6-digit code',
                keyboardType: TextInputType.number,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _runningClubController,
          label: 'Running Club / Team (Optional)',
          hint: 'e.g. Patna Runners Club',
        ),
      ],
    );
  }

  Widget _buildStep2BibAndMedical() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Bib & Emergency Medical',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 6),
        const Text(
          'Your Bib Name will be printed on the official chest number for the timing chip.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 18),
        CustomTextField(
          controller: _bibNameController,
          label: 'Bib Name (Printed on Chest Bib)',
          hint: 'MAX 16 CHARS (e.g. RAHUL S)',
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Blood Group', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedBloodGroup,
                        items: AppConstants.bloodGroups
                            .map((bg) => DropdownMenuItem(value: bg, child: Text(bg)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedBloodGroup = val);
                        },
                      ),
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
                  const Text('T-Shirt Size', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedTshirtSize,
                        items: AppConstants.tshirtSizes
                            .map((size) => DropdownMenuItem(value: size, child: Text(size)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedTshirtSize = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'Emergency Contact Info',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: CustomTextField(
                controller: _emergencyNameController,
                label: 'Contact Name',
                hint: 'e.g. Ramesh Sharma',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomTextField(
                controller: _emergencyRelationController,
                label: 'Relationship',
                hint: 'Parent / Spouse',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _emergencyPhoneController,
          label: 'Emergency Phone Number',
          hint: '10-digit emergency number',
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _medicalNotesController,
          label: 'Medical Notes / Allergies (Optional)',
          hint: 'e.g. Asthmatic, Penicillin allergy, None',
        ),
      ],
    );
  }

  Widget _buildStep3AddonsAndCoupon() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Official Race Add-ons',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 6),
        const Text(
          'Enhance your marathon weekend with commemorative apparel, transport, and race-eve buffet.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 16),
        ...kAvailableAddons.map((addon) {
          final isChecked = _selectedAddonIds.contains(addon.id);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: StatusCard(
              padding: const EdgeInsets.all(14),
              backgroundColor: isChecked ? AppTheme.warmHeritage : AppTheme.surfaceElevated,
              border: Border.all(
                color: isChecked ? AppTheme.stupaGold : AppTheme.borderLight,
                width: isChecked ? 1.5 : 1.0,
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: isChecked,
                    activeColor: AppTheme.stupaGold,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedAddonIds.add(addon.id);
                        } else {
                          _selectedAddonIds.remove(addon.id);
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      addon.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                  ),
                  Text(
                    '+₹${addon.price}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 20),
        const Text(
          'Discount Coupon',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: CustomTextField(
                controller: _couponController,
                label: 'Coupon Code',
                hint: 'e.g. RAJGIR100 or EARLYBIRD',
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: ElevatedButton(
                onPressed: () {
                  setState(() {
                    _appliedCoupon = _couponController.text.trim().toUpperCase();
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.obsidianHeadings,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                child: const Text('Apply'),
              ),
            ),
          ],
        ),
        if (_quote.discount > 0) ...[
          const SizedBox(height: 8),
          Text(
            '✓ Coupon ${_quote.coupon} applied: Saved ₹${_quote.discount}!',
            style: const TextStyle(color: AppTheme.successGreen, fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ],
      ],
    );
  }

  Widget _buildStep4Review() {
    final quote = _quote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Review Your Registration',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
        ),
        const SizedBox(height: 6),
        const Text(
          'Confirm your race details before submitting to the backend registry.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 18),

        StatusCard(
          child: Column(
            children: [
              _buildReviewRow('Category', _raceLater ? 'Choose later from Runner Hub' : quote.category.title),
              _buildReviewRow('Distance', _raceLater ? 'Pending selection' : quote.category.distance),
              _buildReviewRow('Athlete', '${_firstNameController.text} ${_lastNameController.text}'),
              _buildReviewRow('Bib Name', _bibNameController.text.toUpperCase()),
              _buildReviewRow('Blood Group', _selectedBloodGroup),
              _buildReviewRow('T-Shirt Size', _selectedTshirtSize),
              _buildReviewRow('City', '${_cityController.text}, ${_stateController.text}'),
              const Divider(height: 24),
              if (_raceLater)
                _buildReviewRow('Total Due Now', '₹0 (pay when you pick your race)',
                    isBold: true, valueColor: AppTheme.successGreen)
              else ...[
                _buildReviewRow('Base Registration Fee', '₹${quote.category.fee}'),
                if (quote.addons.isNotEmpty)
                  ...quote.addons.map((a) => _buildReviewRow('+ ${a.title}', '₹${a.price}')),
                if (quote.discount > 0)
                  _buildReviewRow('Coupon Discount (${quote.coupon})', '-₹${quote.discount}',
                      valueColor: AppTheme.successGreen),
                const Divider(height: 24),
                _buildReviewRow('Total Amount', '₹${quote.net}',
                    isBold: true, valueColor: AppTheme.crimsonPrimary),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        Row(
          children: [
            Checkbox(
              value: _waiverAgreed,
              activeColor: AppTheme.crimsonPrimary,
              onChanged: (val) => setState(() => _waiverAgreed = val ?? true),
            ),
            const Expanded(
              child: Text(
                'I accept the official Rajgir Marathon waiver, terms of participation, and medical liability release.',
                style: TextStyle(fontSize: 12, color: AppTheme.charcoalBody),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReviewRow(String label, String value, {bool isBold = false, Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
                color: isBold ? AppTheme.obsidianHeadings : AppTheme.slateMuted,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
              color: valueColor ?? AppTheme.obsidianHeadings,
            ),
          ),
        ],
      ),
    );
  }
}
