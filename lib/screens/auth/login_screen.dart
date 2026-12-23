import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../admin/admin_dashboard_screen.dart';
import '../main_shell.dart';
import 'signup_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  final VoidCallback? onLoginSuccess;
  final String? intendedRoleLabel;
  final String? initialIdentifier;
  const LoginScreen({
    super.key,
    this.onLoginSuccess,
    this.intendedRoleLabel,
    this.initialIdentifier,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  String? _unverifiedEmail;
  String _apiBaseUrl = AppConstants.defaultApiUrl;

  @override
  void initState() {
    super.initState();
    if (widget.initialIdentifier != null &&
        widget.initialIdentifier!.isNotEmpty) {
      _identifierController.text = widget.initialIdentifier!;
    }
    _loadApiBaseUrl();
  }

  Future<void> _loadApiBaseUrl() async {
    final url = await SessionStorage.getApiBaseUrl();
    if (mounted) {
      setState(() => _apiBaseUrl = url);
    }
  }

  Future<void> _resetToProductionServer() async {
    await SessionStorage.setApiBaseUrl(AppConstants.defaultApiUrl);
    if (mounted) {
      setState(() {
        _apiBaseUrl = AppConstants.defaultApiUrl;
        _errorMessage = null;
      });
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _resendVerification() async {
    final email = _unverifiedEmail;
    if (email == null) return;
    String msg;
    try {
      await ApiClient().resendVerification(email);
      msg = 'Verification email sent to $email. Open the link, then sign in.';
    } on ApiException catch (e) {
      msg = e.message;
    } catch (_) {
      msg = 'Could not send the email. Please try again.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _unverifiedEmail = null;
    });

    try {
      final res = await ApiClient().login(
        identifier: _identifierController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      final loggedInUser = res['user'] as ApiUser?;
      if (widget.onLoginSuccess != null) {
        widget.onLoginSuccess!();
      } else {
        final nav = Navigator.of(context);
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainShellScreen()),
          (route) => false,
        );
        if (loggedInUser?.isAdmin == true) {
          nav.push(
            MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
          );
        }
      }
    } on ApiException catch (e) {
      setState(() {
        _errorMessage = e.message;
        if (e.code == 'EMAIL_NOT_VERIFIED') {
          final id = _identifierController.text.trim();
          _unverifiedEmail =
              e.data?['email'] as String? ?? (id.contains('@') ? id : null);
        }
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Login error: $e';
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
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF111827),
                      Color(0xFF1F2937),
                      Color(0xFF3B0D14),
                    ],
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(28),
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
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppTheme.stupaGold.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Image.asset(
                            'assets/images/rajgir_new_logo.png',
                            cacheWidth: 200,
                            errorBuilder: (_, __, ___) => const Icon(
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
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'RAJGIR MARATHON 2027',
                                  style: TextStyle(
                                    color: AppTheme.stupaGold,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Welcome Back',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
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
                      'Sign in with your email or mobile number to access your race bib, schedule, and club community.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),

              // Elevated Form Card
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
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.stupaGoldBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.flag_outlined,
                                size: 18,
                                color: AppTheme.stupaGoldDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Sign in to continue to ${widget.intendedRoleLabel} Registration',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.obsidianHeadings,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.borderLight),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_errorMessage != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.crimsonSoft,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppTheme.crimsonBorder,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      color: AppTheme.crimsonPrimary,
                                      size: 20,
                                    ),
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
                              if (_unverifiedEmail != null)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _resendVerification,
                                    child: const Text(
                                      'Resend verification email',
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 16),
                            ],

                            CustomTextField(
                              controller: _identifierController,
                              label: 'Email or Mobile Number',
                              hint: 'e.g. runner@example.com or 9876543210',
                              prefixIcon: Icons.person_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Please enter your email or mobile number';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),

                            CustomTextField(
                              controller: _passwordController,
                              label: 'Password',
                              hint: 'Enter your account password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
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
                                if (val == null || val.isEmpty) {
                                  return 'Please enter your password';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 6),

                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const ForgotPasswordScreen(),
                                    ),
                                  );
                                },
                                child: const Text(
                                  'Forgot password?',
                                  style: TextStyle(
                                    color: AppTheme.crimsonPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),

                            CustomButton(
                              text: 'Sign In',
                              icon: Icons.login_rounded,
                              onPressed: _handleLogin,
                              isLoading: _isLoading,
                              width: double.infinity,
                            ),

                            if (_apiBaseUrl != AppConstants.defaultApiUrl) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.stupaGoldLight,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppTheme.warningOrange.withValues(
                                      alpha: 0.4,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Custom server active: $_apiBaseUrl',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.obsidianHeadings,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextButton(
                                      onPressed: _resetToProductionServer,
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: const Text(
                                        'Use Production Server',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Create Account Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'New to Rajgir Marathon?',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.slateMuted,
                              ),
                            ),
                            const SizedBox(height: 10),
                            CustomButton(
                              text: 'Create an Account',
                              icon: Icons.person_add_alt_1_rounded,
                              variant: ButtonVariant.outline,
                              width: double.infinity,
                              onPressed: () {
                                Navigator.of(context).pushReplacement(
                                  MaterialPageRoute(
                                    builder: (_) => SignupScreen(
                                      onSignupSuccess: widget.onLoginSuccess,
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
                      const Center(
                        child: Text(
                          '21 Nov 2027 · Vishwa Shanti Stupa, Rajgir',
                          style: TextStyle(
                            fontSize: 11.5,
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
