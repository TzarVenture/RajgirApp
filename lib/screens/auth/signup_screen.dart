import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../main_shell.dart';
import 'role_chooser_screen.dart';
import 'login_screen.dart';

/// The ten digits of an Indian mobile number typed in any usual way (+91, 0, spaces, dashes),
/// or null when it is not one.
String? normalizeMobile(String text) {
  var digits = text.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  } else if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits.length == 10 ? digits : null;
}

class SignupScreen extends StatefulWidget {
  final VoidCallback? onSignupSuccess;
  final String? intendedRoleLabel;
  const SignupScreen({super.key, this.onSignupSuccess, this.intendedRoleLabel});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  bool _accountCreated = false;
  bool _needsEmailVerification = false;
  Timer? _availabilityTimer;
  String? _emailTakenMsg;
  String? _mobileTakenMsg;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(_scheduleAvailabilityCheck);
    _mobileController.addListener(_scheduleAvailabilityCheck);
  }

  void _scheduleAvailabilityCheck() {
    _availabilityTimer?.cancel();
    final email = _emailController.text.trim();
    final mobile = normalizeMobile(_mobileController.text);
    if (_emailTakenMsg != null || _mobileTakenMsg != null) {
      setState(() {
        _emailTakenMsg = null;
        _mobileTakenMsg = null;
      });
    }
    if (!email.contains('@') || !email.contains('.') || mobile == null) {
      return;
    }
    _availabilityTimer = Timer(const Duration(milliseconds: 650), () async {
      try {
        final res = await ApiClient().checkAvailability(
          email: email,
          mobile: mobile,
        );
        if (!mounted) return;
        if (_emailController.text.trim() == email &&
            normalizeMobile(_mobileController.text) == mobile) {
          setState(() {
            _emailTakenMsg = (res['emailTaken'] as bool? ?? false)
                ? 'This email is already registered.'
                : null;
            _mobileTakenMsg = (res['mobileTaken'] as bool? ?? false)
                ? 'This mobile number is already registered.'
                : null;
          });
        }
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _availabilityTimer?.cancel();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleSignup() async {
    if (!_formKey.currentState!.validate()) return;
    final mobile = normalizeMobile(_mobileController.text)!;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Pre-check duplicate email/mobile before submitting signup
      try {
        final avail = await ApiClient().checkAvailability(
          email: _emailController.text.trim(),
          mobile: mobile,
        );
        final emailTaken = avail['emailTaken'] as bool? ?? false;
        final mobileTaken = avail['mobileTaken'] as bool? ?? false;
        if (emailTaken || mobileTaken) {
          if (mounted) {
            setState(() {
              _emailTakenMsg = emailTaken
                  ? 'This email is already registered.'
                  : null;
              _mobileTakenMsg = mobileTaken
                  ? 'This mobile number is already registered.'
                  : null;
              _errorMessage = emailTaken && mobileTaken
                  ? 'An account with this email and mobile number already exists. Try signing in instead.'
                  : emailTaken
                  ? 'An account with this email already exists. Try signing in instead.'
                  : 'An account with this mobile number already exists. Try signing in instead.';
              _isLoading = false;
            });
          }
          return;
        }
      } catch (_) {
        // If pre-check fails (e.g. throttle), proceed to signup which validates authoritatively.
      }

      final res = await ApiClient().signup(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        email: _emailController.text.trim(),
        mobile: mobile,
        password: _passwordController.text,
      );

      if (!mounted) return;
      setState(() {
        _accountCreated = true;
        _needsEmailVerification = res['needsVerification'] as bool? ?? false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not create account. Please check details.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_accountCreated) {
      return Scaffold(
        backgroundColor: AppTheme.surfaceElevated,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: AppTheme.successSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: AppTheme.successGreen,
                      size: 48,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Account created',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _needsEmailVerification
                        ? 'We have sent a verification email to ${_emailController.text.trim()}. Open the link in it: it finishes on the Rajgir Marathon website. Then come back to this app and sign in.'
                        : 'Your Rajgir Marathon profile has been established successfully.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppTheme.slateMuted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 36),
                  CustomButton(
                    text: _needsEmailVerification
                        ? (widget.intendedRoleLabel != null
                              ? 'Sign In for ${widget.intendedRoleLabel} Registration'
                              : 'Sign In After Verifying')
                        : (widget.intendedRoleLabel != null
                              ? 'Continue to ${widget.intendedRoleLabel} Registration'
                              : 'Choose How You Take Part'),
                    width: double.infinity,
                    onPressed: () {
                      if (!_needsEmailVerification &&
                          widget.onSignupSuccess != null) {
                        widget.onSignupSuccess!();
                      } else if (_needsEmailVerification) {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => LoginScreen(
                              onLoginSuccess: widget.onSignupSuccess,
                              intendedRoleLabel: widget.intendedRoleLabel,
                              initialIdentifier: _emailController.text.trim(),
                            ),
                          ),
                        );
                      } else {
                        // Same as the website: after creating the account, choose a role to register as.
                        final nav = Navigator.of(context);
                        nav.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const MainShellScreen(),
                          ),
                          (route) => false,
                        );
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => const RoleChooserScreen(),
                          ),
                        );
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

    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Athletic Heritage Hero Header
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(
                  20,
                  MediaQuery.of(context).padding.top + (canPop ? 8 : 24),
                  20,
                  28,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF15151B),
                  image: const DecorationImage(
                    image: AssetImage('assets/images/tile-runners.jpg'),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      Color(0xC2140A0C),
                      BlendMode.darken,
                    ),
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(32),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (canPop) ...[
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceElevated,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppTheme.stupaGold.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Image.asset(
                            'assets/images/rajgir_new_logo.png',
                            cacheWidth: 200,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.directions_run_rounded,
                              color: AppTheme.crimsonPrimary,
                              size: 30,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.crimsonPrimary.withValues(
                                    alpha: 0.25,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  'RAJGIR MARATHON 2027',
                                  style: TextStyle(
                                    color: AppTheme.stupaGold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Create Account',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFamily,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w400,
                                  color: Colors.white,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Just the basics. You will add the rest on the registration form.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.intendedRoleLabel != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.warmHeritage,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.stupaGoldBorder),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 18,
                                color: AppTheme.stupaGoldDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${widget.intendedRoleLabel} Sign-Up · Step 1: Create your account',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.obsidianHeadings,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Elevated Form Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_errorMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.crimsonSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppTheme.crimsonBorder,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.error_outline_rounded,
                                      color: AppTheme.crimsonPrimary,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _errorMessage!,
                                        style: TextStyle(
                                          color: AppTheme.crimsonPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: CustomTextField(
                                    controller: _firstNameController,
                                    label: 'First Name',
                                    hint: 'e.g. Rahul',
                                    prefixIcon: Icons.badge_outlined,
                                    validator: (val) {
                                      final v = val?.trim() ?? '';
                                      if (v.isEmpty) return 'Enter first name';
                                      if (v.length > 64) {
                                        return 'Max 64 characters';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: CustomTextField(
                                    controller: _lastNameController,
                                    label: 'Last Name',
                                    hint: 'e.g. Sharma',
                                    validator: (val) {
                                      final v = val?.trim() ?? '';
                                      if (v.isEmpty) return 'Enter last name';
                                      if (v.length > 64) {
                                        return 'Max 64 characters';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            CustomTextField(
                              controller: _emailController,
                              label: 'Email Address',
                              hint: 'e.g. runner@example.com',
                              prefixIcon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                              validator: (val) {
                                if (val == null ||
                                    !val.contains('@') ||
                                    !val.contains('.')) {
                                  return 'Enter a valid email address';
                                }
                                return null;
                              },
                            ),
                            if (_emailTakenMsg != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _emailTakenMsg!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.errorRed,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),

                            CustomTextField(
                              controller: _mobileController,
                              label: 'Mobile Number',
                              hint: '10-digit mobile number',
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              validator: (val) {
                                return normalizeMobile(val ?? '') == null
                                    ? 'Enter a valid 10-digit mobile number.'
                                    : null;
                              },
                            ),
                            if (_mobileTakenMsg != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _mobileTakenMsg!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.errorRed,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),

                            CustomTextField(
                              controller: _passwordController,
                              label: 'Password',
                              hint: 'Minimum 8 characters',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.next,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: AppTheme.coolGrey,
                                  size: 20,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                              ),
                              validator: (val) {
                                if (val == null ||
                                    val.length < 8 ||
                                    val.length > 72) {
                                  return 'Password must be 8 to 72 characters long';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            CustomTextField(
                              controller: _confirmController,
                              label: 'Confirm password',
                              hint: 'Re-enter your password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              validator: (val) =>
                                  val != _passwordController.text
                                  ? 'Passwords do not match'
                                  : null,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'By creating an account you agree to receive race updates by email and SMS.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                            const SizedBox(height: 18),

                            CustomButton(
                              text: 'Create Account',
                              icon: Icons.person_add_alt_1_rounded,
                              onPressed: _handleSignup,
                              isLoading: _isLoading,
                              width: double.infinity,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Sign In Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Already registered?',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                            const SizedBox(height: 10),
                            CustomButton(
                              text: 'Sign In to Existing Account',
                              icon: Icons.login_rounded,
                              variant: ButtonVariant.outline,
                              width: double.infinity,
                              onPressed: () {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => LoginScreen(
                                      onLoginSuccess: widget.onSignupSuccess,
                                      intendedRoleLabel:
                                          widget.intendedRoleLabel,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Text(
                          '21 Nov 2027 · Vishwa Shanti Stupa, Rajgir',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.coolGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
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
}
