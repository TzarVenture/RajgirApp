import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../main_shell.dart';
import 'login_screen.dart';

class SignupScreen extends StatefulWidget {
  final VoidCallback? onSignupSuccess;
  final String? intendedRoleLabel;
  const SignupScreen({
    super.key,
    this.onSignupSuccess,
    this.intendedRoleLabel,
  });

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

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  bool _accountCreated = false;
  bool _needsEmailVerification = false;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignup() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final avail = await ApiClient().checkSignupAvailability(
        email: _emailController.text.trim(),
        mobile: _mobileController.text.trim(),
      );
      if (!avail.available) {
        if (mounted) {
          setState(() {
            if (avail.emailTaken && avail.mobileTaken) {
              _errorMessage = 'Both this email and mobile number are already registered. Please sign in instead.';
            } else if (avail.emailTaken) {
              _errorMessage = 'This email address is already registered. Please sign in or use another email.';
            } else {
              _errorMessage = 'This mobile number is already registered. Please sign in or use another number.';
            }
          });
        }
        return;
      }

      final res = await ApiClient().signup(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        email: _emailController.text.trim(),
        mobile: _mobileController.text.trim(),
        password: _passwordController.text,
      );

      setState(() {
        _accountCreated = true;
        _needsEmailVerification = res['needsVerification'] as bool? ?? false;
      });
    } on ApiException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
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
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF0FDF4),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.successGreen,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Account Created!',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _needsEmailVerification
                      ? 'We have sent a verification email to ${_emailController.text.trim()}. Please verify to activate full access, or continue to home.'
                      : 'Your Rajgir Marathon profile has been established successfully.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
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
                          : 'Continue to Platform'),
                  width: double.infinity,
                  onPressed: () {
                    if (!_needsEmailVerification && widget.onSignupSuccess != null) {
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
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const MainShellScreen()),
                        (route) => false,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Create Account'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Center(
                  child: Image.asset(
                    'assets/images/rajgir_new_logo.png',
                    height: 60,
                    cacheWidth: 260,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.directions_run_rounded,
                      color: AppTheme.crimsonPrimary,
                      size: 46,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Create your account',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'One account for every role — runner, volunteer, club, company, school or partner.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppTheme.slateMuted,
                    height: 1.4,
                  ),
                ),
                if (widget.intendedRoleLabel != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.warmHeritage,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.stupaGoldBorder),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.person_add_alt_1_rounded, size: 18, color: AppTheme.stupaGoldDark),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${widget.intendedRoleLabel} Sign-Up · Step 1: Create your account',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),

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
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: AppTheme.crimsonPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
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
                          if (v.length > 64) return 'Max 64 characters';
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
                          if (v.length > 64) return 'Max 64 characters';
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
                    if (val == null || !val.contains('@') || !val.contains('.')) {
                      return 'Enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _mobileController,
                  label: 'Mobile Number',
                  hint: '10-digit mobile number',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (val) {
                    if (val == null || val.trim().length < 10) {
                      return 'Enter a valid 10-digit mobile number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _passwordController,
                  label: 'Password',
                  hint: 'Minimum 8 characters',
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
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
                    if (val == null || val.length < 8) {
                      return 'Password must be 8 to 72 characters long';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),

                CustomButton(
                  text: 'Create Account',
                  onPressed: _handleSignup,
                  isLoading: _isLoading,
                  width: double.infinity,
                ),
                const SizedBox(height: 24),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Already registered? ',
                      style: TextStyle(color: AppTheme.slateMuted, fontSize: 14),
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => LoginScreen(
                              onLoginSuccess: widget.onSignupSuccess,
                              intendedRoleLabel: widget.intendedRoleLabel,
                            ),
                          ),
                        );
                      },
                      child: const Text(
                        'Sign In',
                        style: TextStyle(
                          color: AppTheme.crimsonPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
