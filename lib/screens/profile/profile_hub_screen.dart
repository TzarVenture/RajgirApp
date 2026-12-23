import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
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

  void _showChangePasswordDialog() {
    final currentPassController = TextEditingController();
    final newPassController = TextEditingController();
    String? dialogError;
    bool isSaving = false;
    bool obscureCurrent = true;
    bool obscureNew = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Change Password',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dialogError != null) ...[
                Text(
                  dialogError!,
                  style: const TextStyle(
                    color: AppTheme.errorRed,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              CustomTextField(
                controller: currentPassController,
                label: 'Current Password',
                obscureText: obscureCurrent,
                suffixIcon: IconButton(
                  icon: Icon(
                    obscureCurrent
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 18,
                    color: AppTheme.coolGrey,
                  ),
                  onPressed: () =>
                      setDialogState(() => obscureCurrent = !obscureCurrent),
                ),
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: newPassController,
                label: 'New Password (min 8 chars)',
                obscureText: obscureNew,
                suffixIcon: IconButton(
                  icon: Icon(
                    obscureNew
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 18,
                    color: AppTheme.coolGrey,
                  ),
                  onPressed: () =>
                      setDialogState(() => obscureNew = !obscureNew),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (currentPassController.text.isEmpty) {
                        setDialogState(
                          () => dialogError = 'Enter your current password',
                        );
                        return;
                      }
                      if (newPassController.text.length < 8 ||
                          newPassController.text.length > 72) {
                        setDialogState(
                          () => dialogError =
                              'Password must be 8 to 72 characters',
                        );
                        return;
                      }
                      setDialogState(() => isSaving = true);
                      try {
                        await ApiClient().changePassword(
                          currentPassword: currentPassController.text,
                          newPassword: newPassController.text,
                        );
                        if (mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Password updated. Other devices have been signed out.',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          isSaving = false;
                          dialogError = e.toString();
                        });
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  /// In-app account deletion (DELETE /auth/account) - required by Apple App Store and Google Play.
  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Account?',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: const Text(
          'This permanently deletes your account and cancels all your registrations '
          '(runner, volunteer, group or partner). This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: AppTheme.errorRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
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
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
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
                  label: const Text('Desktop', style: TextStyle(fontSize: 11)),
                  onPressed: () =>
                      urlController.text = AppConstants.desktopApiUrl,
                ),
              ],
            ),
          ],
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
      appBar: AppBar(title: const Text('Account Profile')),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // User Identity Card
                  if (_user != null) ...[
                    StatusCard(
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: const BoxDecoration(
                              color: AppTheme.crimsonSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.person_rounded,
                              size: 36,
                              color: AppTheme.crimsonPrimary,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _user!.fullName,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.obsidianHeadings,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _user!.email,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.slateMuted,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    MetricBadge(
                                      label: _user!.role?.name ?? 'MEMBER',
                                      variant: BadgeVariant.primary,
                                    ),
                                    MetricBadge(
                                      label: _user!.status.name,
                                      variant:
                                          _user!.status == AccountStatus.ACTIVE
                                          ? BadgeVariant.success
                                          : BadgeVariant.neutral,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    StatusCard(
                      child: Column(
                        children: [
                          const Text(
                            'Sign In to Access Personalized Features',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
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
                  const Text(
                    'Settings & Preferences',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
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

                  _buildSettingsTile(
                    icon: Icons.cloud_sync_rounded,
                    title: 'API Server Endpoint',
                    subtitle: _currentApiUrl,
                    onTap: _showApiEndpointDialog,
                  ),

                  _buildSettingsTile(
                    icon: Icons.shield_outlined,
                    title: 'Privacy Policy & Terms',
                    subtitle: 'Official Rajgir Marathon competition rules',
                    onTap: () {},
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
                        child: const Text(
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
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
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
