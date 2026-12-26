import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/profile_photo_card.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../auth/login_screen.dart';
import '../support/support_tickets_screen.dart';

class ProfileHubScreen extends StatefulWidget {
  const ProfileHubScreen({super.key});

  @override
  State<ProfileHubScreen> createState() => _ProfileHubScreenState();
}

class _ProfileHubScreenState extends State<ProfileHubScreen> {
  ApiUser? _user;
  bool _isLoading = true;
  String _currentApiUrl = AppConstants.defaultApiUrl;

  @override
  void initState() {
    super.initState();
    _user = AuthProvider().currentUser;
    AuthProvider().addListener(_onAuthChanged);
    _loadProfile();
  }

  void _onAuthChanged() {
    if (mounted) {
      setState(() => _user = AuthProvider().currentUser);
    }
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    final url = await SessionStorage.getApiBaseUrl();
    _currentApiUrl = url;

    try {
      final cached = await SessionStorage.getCachedUser();
      if (mounted) setState(() => _user = cached);

      final token = await SessionStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final fresh = await ApiClient().getMe();
        if (mounted) setState(() => _user = fresh);
      }
    } catch (_) {}

    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _showChangePasswordDialog() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _PasswordDialog(),
    );
    if (changed == true && mounted) {
      showSnack(
        context,
        'Password updated. Other devices have been signed out.',
      );
    }
  }

  Future<void> _refreshUser() async {
    try {
      final fresh = await ApiClient().getMe();
      if (mounted) setState(() => _user = fresh);
    } catch (_) {
      // The photo card already shows the new photo.
    }
  }

  /// In-app account deletion (DELETE /auth/account) - required by Apple App Store and Google Play.
  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteDialog(),
    );
    if (confirmed != true) return;
    try {
      await ApiClient().deleteAccount();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (e) {
      if (mounted) {
        showSnack(context, errorText(e), error: true);
      }
    }
  }

  void _showApiEndpointDialog() {
    final urlController = TextEditingController(text: _currentApiUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Backend API Endpoint',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Set the active REST API URL (Production cloud or local dev):',
                style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: urlController,
                label: 'Base URL',
                hint: 'https://api.rajgir.org/api/v1',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  ActionChip(
                    label: const Text(
                      'Production',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: () =>
                        urlController.text = AppConstants.defaultApiUrl,
                  ),
                  ActionChip(
                    label: const Text(
                      'Android Emu',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: () =>
                        urlController.text = AppConstants.localApiUrl,
                  ),
                  ActionChip(
                    label: const Text(
                      'Desktop',
                      style: TextStyle(fontSize: 11),
                    ),
                    onPressed: () =>
                        urlController.text = AppConstants.desktopApiUrl,
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await SessionStorage.setApiBaseUrl(urlController.text.trim());
              setState(() => _currentApiUrl = urlController.text.trim());
              if (mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Profile & security')),
      body: _isLoading
          ? const SkeletonList(count: 3, height: 110)
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // User Identity Card
                  if (_user != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
                      decoration: AppTheme.cardDecoration,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppTheme.heroGradient,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppTheme.surfaceElevated,
                              ),
                              child: UserAvatar(user: _user!, radius: 40),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _user!.fullName,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.4,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _user!.email,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              MetricBadge(
                                label: _user!.role == null
                                    ? 'Member'
                                    : RegistrationGuard.roleLabel(_user!.role!),
                                variant: BadgeVariant.primary,
                              ),
                              MetricBadge(
                                label: switch (_user!.status) {
                                  AccountStatus.ACTIVE => 'Active',
                                  AccountStatus.PENDING_APPROVAL =>
                                    'Waiting for approval',
                                  AccountStatus.PENDING_ONBOARDING =>
                                    'Registration not finished',
                                  AccountStatus.SUSPENDED => 'Suspended',
                                },
                                variant: _user!.status == AccountStatus.ACTIVE
                                    ? BadgeVariant.success
                                    : BadgeVariant.neutral,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    ProfilePhotoCard(
                      user: _user,
                      onChanged: (_) => _refreshUser(),
                    ),
                  ] else ...[
                    StatusCard(
                      child: Column(
                        children: [
                          const Text(
                            'Sign In to Access Personalized Features',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Connect your profile to track your bib, shifts, and credentials.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.slateMuted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          CustomButton(
                            text: 'Sign In',
                            width: double.infinity,
                            onPressed: () {
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (_) => const LoginScreen(),
                                    ),
                                  )
                                  .then((_) => _loadProfile());
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Actions & Settings
                  Text(
                    'Settings & Preferences',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 10),

                  if (_user != null) ...[
                    _buildSettingsTile(
                      icon: Icons.support_agent_rounded,
                      title: 'Help & Support Desk',
                      subtitle:
                          'Raise a ticket or track your existing requests',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                SupportTicketsScreen(userRole: _user?.role),
                          ),
                        );
                      },
                    ),
                    _buildSettingsTile(
                      icon: Icons.lock_reset_rounded,
                      title: 'Change Password',
                      subtitle: 'Update your account credentials',
                      onTap: _showChangePasswordDialog,
                    ),
                  ],

                  // For testing against another server; never in a published build.
                  if (!kReleaseMode)
                    _buildSettingsTile(
                      icon: Icons.cloud_sync_rounded,
                      title: 'API Server Endpoint',
                      subtitle: _currentApiUrl,
                      onTap: _showApiEndpointDialog,
                    ),

                  const SizedBox(height: 24),

                  if (_user != null)
                    CustomButton(
                      text: 'Sign Out',
                      variant: ButtonVariant.outline,
                      width: double.infinity,
                      onPressed: () async {
                        await ApiClient().logout();
                        if (!context.mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                    ),
                  if (_user != null) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: _confirmDeleteAccount,
                        child: Text(
                          'Delete Account',
                          style: TextStyle(
                            color: AppTheme.errorRed,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.slateMuted, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: AppTheme.coolGrey,
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _hidden = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final length = _next.text.length;
    final error = _current.text.isEmpty
        ? 'Enter your current password'
        : length < 8 || length > 72
        ? 'Password must be 8 to 72 characters'
        : _next.text != _again.text
        ? 'New passwords do not match.'
        : null;
    setState(() {
      _error = error;
      _saving = error == null;
    });
    if (error != null) return;
    try {
      await ApiClient().changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Change Password'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          if (_error != null)
            Text(_error!, style: TextStyle(color: AppTheme.errorRed)),
          for (final (controller, label) in [
            (_current, 'Current Password'),
            (_next, 'New Password (min 8 chars)'),
            (_again, 'Confirm New Password'),
          ])
            CustomTextField(
              controller: controller,
              label: label,
              obscureText: _hidden,
            ),
          TextButton.icon(
            onPressed: () => setState(() => _hidden = !_hidden),
            icon: Icon(
              _hidden
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 18,
            ),
            label: Text(_hidden ? 'Show passwords' : 'Hide passwords'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ElevatedButton(
        onPressed: _saving ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}

/// Deleting an account cannot be undone, so the word has to be typed, as on the website.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  bool _typed = false;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Delete Account?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          const Text(
            'This permanently deletes your account and cancels all your registrations '
            '(runner, volunteer, group or partner). This cannot be undone.',
          ),
          TextField(
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Type DELETE to confirm',
            ),
            onChanged: (v) => setState(() => _typed = v.trim() == 'DELETE'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      TextButton(
        style: TextButton.styleFrom(foregroundColor: AppTheme.errorRed),
        onPressed: _typed ? () => Navigator.pop(context, true) : null,
        child: const Text('Delete'),
      ),
    ],
  );
}
