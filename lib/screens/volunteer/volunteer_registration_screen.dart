import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/status_card.dart';
import 'volunteer_dashboard_screen.dart';

class VolunteerRegistrationScreen extends StatefulWidget {
  const VolunteerRegistrationScreen({super.key});

  @override
  State<VolunteerRegistrationScreen> createState() => _VolunteerRegistrationScreenState();
}

class _VolunteerRegistrationScreenState extends State<VolunteerRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _languagesController = TextEditingController(text: 'Hindi, English');
  final _dietaryController = TextEditingController();

  String _selectedTshirt = 'L';
  String _selectedRolePreference = AppConstants.volunteerRolePreferences[0];
  final List<String> _selectedAvailability = [AppConstants.volunteerAvailabilitySlots[2]];
  bool _medicalCertified = false;
  bool _waiverAgreed = true;

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    final blocked = await RegistrationGuard.enforceScreenAccess(
      context,
      matchesTarget: (r) => r == ApiRole.VOLUNTEER,
      attemptedRoleLabel: 'Volunteer',
      dashboardBuilder: (_) => const VolunteerDashboardScreen(),
    );
    if (blocked || !mounted) return;
    try {
      final user = await ApiClient().getMe();
      if (mounted) {
        _fullNameController.text = user.fullName;
        _emailController.text = user.email;
        if (user.phone != null) _phoneController.text = user.phone!;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    _languagesController.dispose();
    _dietaryController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_waiverAgreed) {
      setState(() => _errorMessage = 'Please agree to volunteer terms and code of conduct.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final payload = {
        // Name, email and mobile come from the signed-in account (backend rejects them here).
        'tShirtSize': _selectedTshirt,
        'emergencyContactName': _emergencyNameController.text.trim(),
        'emergencyContactPhone': _emergencyPhoneController.text.trim(),
        'availability': _selectedAvailability,
        'rolePreference': _selectedRolePreference,
        if (_languagesController.text.trim().isNotEmpty)
          'languagesSpoken': _languagesController.text.trim(),
        if (_dietaryController.text.trim().isNotEmpty)
          'dietaryRestrictions': _dietaryController.text.trim(),
        'medicalCertification': _medicalCertified,
        'waiverAgreed': true,
      };

      await ApiClient().registerVolunteer(payload);

      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const VolunteerDashboardScreen()),
      );
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(() => _errorMessage = 'Registration failed. Please check connection and details.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Volunteer Application'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusCard(
                  backgroundColor: AppTheme.warmHeritage,
                  border: Border.all(color: AppTheme.stupaGoldBorder),
                  child: const Row(
                    children: [
                      Icon(Icons.volunteer_activism_rounded, color: AppTheme.stupaGoldDark, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Join the Rajgir Marathon Race Crew. Volunteers receive official crew apparel, accreditation pass, meals, and certificates of distinction.',
                          style: TextStyle(fontSize: 13, height: 1.4, color: AppTheme.charcoalBody),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.crimsonBorder),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: AppTheme.crimsonPrimary, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                const Text(
                  'Personal Information',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  controller: _fullNameController,
                  label: 'Full Name',
                  readOnly: true,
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
                  label: 'Mobile Phone Number',
                  readOnly: true,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Name, email and mobile come from your account.',
                  style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
                const SizedBox(height: 20),

                const Text(
                  'Role Preference & Deployment',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Preferred Station / Function', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Container(
                      height: 54,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: _selectedRolePreference,
                          items: AppConstants.volunteerRolePreferences
                              .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedRolePreference = val);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                const Text('Availability Slots', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                ...AppConstants.volunteerAvailabilitySlots.map((slot) {
                  final isChecked = _selectedAvailability.contains(slot);
                  return CheckboxListTile(
                    value: isChecked,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeColor: AppTheme.crimsonPrimary,
                    title: Text(slot, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedAvailability.add(slot);
                        } else {
                          _selectedAvailability.remove(slot);
                        }
                      });
                    },
                  );
                }),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Crew Shirt Size', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Container(
                            height: 54,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: _selectedTshirt,
                                items: AppConstants.tshirtSizes
                                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedTshirt = val);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomTextField(
                        controller: _languagesController,
                        label: 'Languages',
                        hint: 'e.g. Hindi, English',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                const Text(
                  'Emergency & Safety Details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 12),
                CustomTextField(
                  controller: _emergencyNameController,
                  label: 'Emergency Contact Name',
                  hint: 'e.g. Sunita Sharma',
                  validator: (v) => v == null || v.isEmpty ? 'Required for on-field safety' : null,
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  controller: _emergencyPhoneController,
                  label: 'Emergency Contact Phone',
                  hint: '10-digit emergency contact',
                  keyboardType: TextInputType.phone,
                  validator: (v) => v == null || v.length < 10 ? 'Required' : null,
                ),
                const SizedBox(height: 14),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _medicalCertified,
                  activeColor: AppTheme.crimsonPrimary,
                  title: const Text(
                    'Certified in First-Aid / CPR or Paramedic',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  onChanged: (val) => setState(() => _medicalCertified = val),
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Checkbox(
                      value: _waiverAgreed,
                      activeColor: AppTheme.crimsonPrimary,
                      onChanged: (v) => setState(() => _waiverAgreed = v ?? true),
                    ),
                    const Expanded(
                      child: Text(
                        'I commit to following race coordinator instructions, volunteer protocols, and code of conduct.',
                        style: TextStyle(fontSize: 12, color: AppTheme.charcoalBody),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                CustomButton(
                  text: 'Submit Volunteer Application',
                  isLoading: _isLoading,
                  width: double.infinity,
                  onPressed: _handleSubmit,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
