import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/registration_kit.dart';
import 'volunteer_dashboard_screen.dart';

// Same options and defaults as the website (frontend/src/app/(site)/register/volunteer/VolunteerRegisterForm.tsx).
const _tshirtSizes = ['S', 'M', 'L', 'XL', 'XXL'];
const _availabilitySlots = [
  'Pre-Race Setup',
  'Race Day Morning',
  'Race Day Afternoon',
  'Post-Race Teardown',
];
const _volunteerRoles = [
  'Water Stations',
  'Course Marshals',
  'Baggage Drop',
  'Medal Distribution',
  'Information Desk',
];

class VolunteerRegistrationScreen extends StatefulWidget {
  const VolunteerRegistrationScreen({super.key});

  @override
  State<VolunteerRegistrationScreen> createState() =>
      _VolunteerRegistrationScreenState();
}

class _VolunteerRegistrationScreenState
    extends State<VolunteerRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();
  final _languagesController = TextEditingController(text: 'Hindi, English');
  final _dietaryController = TextEditingController();

  ApiUser? _user;
  bool _loadingUser = true;
  String _tshirt = 'M';
  String _role = _volunteerRoles.first;
  final List<String> _availability = ['Race Day Morning'];
  bool _medicalCertified = false;
  bool _waiverAgreed = false;

  bool _isLoading = false;
  bool _done = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  /// Name, email and mobile come from the signed-in account: show the cached copy at once,
  /// then refresh it from the API (and redirect if the account already has a role).
  Future<void> _loadAccount() async {
    final cached = await SessionStorage.getCachedUser();
    if (mounted && cached != null) setState(() => _user = cached);

    final blocked = await RegistrationGuard.enforceScreenAccess(
      context,
      matchesTarget: (r) => r == ApiRole.VOLUNTEER,
      attemptedRoleLabel: 'Volunteer',
      dashboardBuilder: (_) => const VolunteerDashboardScreen(),
    );
    if (blocked || !mounted) return;
    try {
      final fresh = await ApiClient().getMe();
      if (mounted) setState(() => _user = fresh);
    } catch (_) {}
    if (mounted) setState(() => _loadingUser = false);
  }

  @override
  void dispose() {
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();
    _languagesController.dispose();
    _dietaryController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) {
      setState(() => _errorMessage = 'Please fill in the highlighted fields.');
      return;
    }
    if (_availability.isEmpty) {
      setState(
        () => _errorMessage = 'Please select at least one availability slot.',
      );
      return;
    }
    if (!_waiverAgreed) {
      setState(
        () =>
            _errorMessage = 'You must agree to the volunteer liability waiver.',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ApiClient().registerVolunteer({
        // Name, email and mobile are taken from the signed-in account by the backend.
        'tShirtSize': _tshirt,
        'emergencyContactName': _emergencyNameController.text.trim(),
        'emergencyContactPhone': _emergencyPhoneController.text.trim(),
        'availability': _availability,
        'rolePreference': _role,
        if (_languagesController.text.trim().isNotEmpty)
          'languagesSpoken': _languagesController.text.trim(),
        if (_dietaryController.text.trim().isNotEmpty)
          'dietaryRestrictions': _dietaryController.text.trim(),
        'medicalCertification': _medicalCertified,
        'waiverAgreed': true,
      });
      try {
        await ApiClient().getMe(); // refresh cached role
      } catch (_) {}
      if (mounted) setState(() => _done = true);
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(
        () => _errorMessage = 'Could not submit your application. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(title: const Text('Volunteer Registration')),
        body: RegSuccessView(
          name: _user?.fullName ?? '',
          roleLabel: 'Volunteer',
          needsReview: true,
          onDashboard: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const VolunteerDashboardScreen()),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Volunteer Registration')),
      bottomNavigationBar: _submitBar(),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(),
                const SizedBox(height: 18),
                if (_errorMessage != null) ...[
                  _errorBanner(_errorMessage!),
                  const SizedBox(height: 14),
                ],
                _accountCard(),
                const SizedBox(height: 14),
                _Section(
                  icon: Icons.phone_outlined,
                  title: 'Contact and emergency',
                  subtitle:
                      'Who we can reach, and who to call if something happens.',
                  child: Column(
                    children: [
                      CustomTextField(
                        controller: _emergencyNameController,
                        label: 'Emergency contact name *',
                        hint: 'e.g. Ramesh Sharma',
                        textInputAction: TextInputAction.next,
                        validator: (v) => (v ?? '').trim().length < 2
                            ? 'Enter the contact name'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _emergencyPhoneController,
                        label: 'Emergency contact phone *',
                        hint: '10-digit mobile number',
                        keyboardType: TextInputType.phone,
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (!RegExp(r'^\d{10}$').hasMatch(t)) {
                            return 'Enter a 10-digit mobile number';
                          }
                          if (t == _user?.phone) {
                            return 'Use someone other than yourself';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _Section(
                  icon: Icons.volunteer_activism_outlined,
                  title: 'Your role',
                  subtitle: 'Tell us where you would like to help.',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Label('Role preference *'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final r in _volunteerRoles)
                            _Choice(
                              label: r,
                              selected: _role == r,
                              onTap: () => setState(() => _role = r),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const _Label('Official T-shirt size *'),
                      Row(
                        children: [
                          for (final s in _tshirtSizes)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: s == _tshirtSizes.last ? 0 : 8,
                                ),
                                child: _Choice(
                                  label: s,
                                  selected: _tshirt == s,
                                  center: true,
                                  onTap: () => setState(() => _tshirt = s),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _Section(
                  icon: Icons.calendar_month_outlined,
                  title: 'Availability',
                  subtitle: 'Choose every slot you can cover.',
                  child: GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 3.1,
                    children: [
                      for (final slot in _availabilitySlots)
                        _Choice(
                          label: slot,
                          selected: _availability.contains(slot),
                          trailingCheck: true,
                          onTap: () => setState(() {
                            _availability.contains(slot)
                                ? _availability.remove(slot)
                                : _availability.add(slot);
                          }),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _Section(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'A little more about you',
                  child: Column(
                    children: [
                      CustomTextField(
                        controller: _languagesController,
                        label: 'Languages spoken',
                        hint: 'e.g. Hindi, English, Magahi',
                        validator: (v) => (v ?? '').trim().length > 128
                            ? 'Max 128 characters'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _dietaryController,
                        label: 'Dietary restrictions',
                        hint: 'e.g. Vegetarian / Jain',
                        textInputAction: TextInputAction.done,
                        validator: (v) => (v ?? '').trim().length > 128
                            ? 'Max 128 characters'
                            : null,
                      ),
                      const SizedBox(height: 8),
                      _CheckRow(
                        value: _medicalCertified,
                        label: 'I have basic first-aid / CPR training or a medical certification',
                        onChanged: (v) => setState(() => _medicalCertified = v),
                      ),
                      _CheckRow(
                        value: _waiverAgreed,
                        label: 'I agree to the volunteer liability waiver and code of conduct for the Rajgir Marathon.',
                        onChanged: (v) => setState(() => _waiverAgreed = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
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
                'Rajgir, Bihar · 2027',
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
        Text(
          'VOLUNTEER REGISTRATION',
          style: GoogleFonts.barlowCondensed(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Be the heartbeat of the marathon. Support runners across water stations, route marshalling, '
          'medal distribution and emergency response.',
          style: TextStyle(
            fontSize: 13.5,
            color: AppTheme.slateMuted,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _accountCard() {
    final u = _user;
    Widget item(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ),
        ],
      ),
    );
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 18,
                color: Color(0xFF15803D),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Volunteer account',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                ),
              ),
              const Icon(
                Icons.lock_outline_rounded,
                size: 13,
                color: AppTheme.slateMuted,
              ),
              const SizedBox(width: 4),
              const Text(
                'From your account',
                style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
              ),
            ],
          ),
          const Divider(height: 18),
          if (u == null && _loadingUser)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: LinearProgressIndicator(minHeight: 3),
            )
          else if (u == null)
            const Text(
              'We could not load your account. Pull back and try again after signing in.',
              style: TextStyle(fontSize: 13, color: AppTheme.errorRed),
            )
          else ...[
            item(
              'Name',
              u.fullName.isNotEmpty
                  ? u.fullName
                  : '${u.firstName} ${u.lastName}'.trim(),
            ),
            item('Email', u.email.isNotEmpty ? u.email : '-'),
            item('Mobile', (u.phone ?? '').isNotEmpty ? '+91 ${u.phone}' : '-'),
            const SizedBox(height: 10),
            const Text(
              'You can correct your name and mobile later from your profile.',
              style: TextStyle(fontSize: 11.5, color: AppTheme.coolGrey),
            ),
          ],
        ],
      ),
    );
  }

  Widget _errorBanner(String msg) {
    return Container(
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
              msg,
              style: const TextStyle(
                color: AppTheme.crimsonPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _submitBar() {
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
          child: SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _isLoading || _user == null ? null : _handleSubmit,
              style: ElevatedButton.styleFrom(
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
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Submit volunteer application'),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ building blocks

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  const _Section({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.crimsonSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: AppTheme.crimsonPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 26),
          child,
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppTheme.charcoalBody,
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool center;
  final bool trailingCheck;
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.center = false,
    this.trailingCheck = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.crimsonPrimary : AppTheme.charcoalBody;
    return Material(
      color: selected ? const Color(0xFFFEE2E2) : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppTheme.crimsonPrimary : AppTheme.borderLight,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: center ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: center
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              Flexible(
                fit: trailingCheck ? FlexFit.tight : FlexFit.loose,
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              if (trailingCheck && selected)
                const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 16,
                  color: AppTheme.crimsonPrimary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  const _CheckRow({
    required this.value,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: value,
                onChanged: (v) => onChanged(v ?? false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppTheme.charcoalBody,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
