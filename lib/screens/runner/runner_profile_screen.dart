import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/labeled_dropdown.dart';
import '../../widgets/status_card.dart';
import '../../widgets/profile_photo_card.dart';
import '../../core/storage/session_storage.dart';
import '../../models/user_model.dart';
import '../main_shell.dart';

/// Sizes the profile endpoint accepts. Registration also offers 3XL, which it cannot save.
const _profileSizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];

class RunnerProfileScreen extends StatefulWidget {
  final RunnerRegistration registration;
  const RunnerProfileScreen({super.key, required this.registration});

  @override
  State<RunnerProfileScreen> createState() => _RunnerProfileScreenState();
}

class _RunnerProfileScreenState extends State<RunnerProfileScreen> {
  final _profileKey = GlobalKey<FormState>();
  final _passwordKey = GlobalKey<FormState>();
  ApiUser? _account;

  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _bibCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _stateCtrl;
  late final TextEditingController _pinCtrl;
  late final TextEditingController _clubCtrl;
  late String _tshirtSize;

  final _currentPwdCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();
  final _confirmPwdCtrl = TextEditingController();

  bool _savingProfile = false;
  bool _savingPassword = false;
  bool _revokingRace = false;
  String? _profileError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    SessionStorage.getCachedUser().then((u) {
      if (mounted) setState(() => _account = u);
    });
    final r = widget.registration;
    _firstCtrl = TextEditingController(text: r.firstName);
    _lastCtrl = TextEditingController(text: r.lastName);
    _phoneCtrl = TextEditingController(text: r.phone);
    _bibCtrl = TextEditingController(text: r.bibName);
    _cityCtrl = TextEditingController(text: r.city);
    _stateCtrl = TextEditingController(text: r.state);
    _pinCtrl = TextEditingController(text: r.pincode);
    _clubCtrl = TextEditingController(text: r.runningClub ?? '');
    _tshirtSize = r.tshirtSize.trim();
  }

  /// False while the runner has only saved their details and not chosen a race.
  bool get _hasRace => widget.registration.registrationNumber.isNotEmpty;

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _phoneCtrl.dispose();
    _bibCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pinCtrl.dispose();
    _clubCtrl.dispose();
    _currentPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    if (!_profileKey.currentState!.validate()) return;
    if (!_profileSizes.contains(_tshirtSize)) {
      // The server needs a size with every save and turns this one down.
      setState(
        () => _profileError = _tshirtSize.isEmpty
            ? 'Choose a T-shirt size.'
            : 'Your stored T-shirt size ($_tshirtSize) cannot be saved from here. Choose a size from XS to XXL, or ask the help desk to change your details and keep $_tshirtSize.',
      );
      return;
    }
    setState(() {
      _savingProfile = true;
      _profileError = null;
    });
    try {
      final updated = await ApiClient().updateRunnerProfile({
        'firstName': _firstCtrl.text.trim(),
        'lastName': _lastCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'bibName': _bibCtrl.text.trim().toUpperCase(),
        'tshirtSize': _tshirtSize,
        'city': _cityCtrl.text.trim(),
        'state': _stateCtrl.text.trim(),
        'pincode': _pinCtrl.text.trim(),
        // Left out, the server would set it back to India.
        if ((widget.registration.country ?? '').trim().isNotEmpty)
          'country': widget.registration.country!.trim(),
        if (_clubCtrl.text.trim().isNotEmpty)
          'runningClub': _clubCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Athlete profile updated!'),
          backgroundColor: AppTheme.successGreen,
        ),
      );
      Navigator.of(context).pop(updated);
    } on ApiException catch (e) {
      if (mounted) setState(() => _profileError = e.message);
    } catch (_) {
      if (mounted) setState(() => _profileError = 'Failed to update profile.');
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    if (!_passwordKey.currentState!.validate()) return;
    setState(() {
      _savingPassword = true;
      _passwordError = null;
    });
    try {
      await ApiClient().changePassword(
        currentPassword: _currentPwdCtrl.text,
        newPassword: _newPwdCtrl.text,
      );
      if (!mounted) return;
      _currentPwdCtrl.clear();
      _newPwdCtrl.clear();
      _confirmPwdCtrl.clear();
      // Reloads the account, so the "temporary password" reminder goes away.
      ApiClient().getMe().then((_) {}, onError: (_) {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Password updated successfully!'),
          backgroundColor: AppTheme.successGreen,
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _passwordError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _passwordError = 'Failed to change password.');
      }
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  Future<void> _confirmAndRevokeRace() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change or Revoke Race?'),
        content: Text(
          'This will release your current ${widget.registration.distance} slot and move your athlete details back to draft so you can pick another race category.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Revoke Race'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _revokingRace = true);
    try {
      await ApiClient().revokeRace(
        registrationNumber: widget.registration.registrationNumber,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Race revoked. You can now pick a new race category.'),
          backgroundColor: AppTheme.successGreen,
        ),
      );
      Navigator.of(context).pop('revoked');
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not revoke race category.'),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _revokingRace = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Runner profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ProfilePhotoCard(user: _account),
            const SizedBox(height: 16),
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fact('Email', widget.registration.email),
                  _fact(
                    'Registered race',
                    _hasRace
                        ? '${widget.registration.distance} ${widget.registration.raceTitle}'
                        : 'Not chosen yet',
                  ),
                  if (_hasRace)
                    _fact(
                      'Registration number',
                      widget.registration.registrationNumber,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Athlete Profile Form
            StatusCard(
              child: Form(
                key: _profileKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Athlete Profile Details',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_profileError != null) ...[
                      Text(
                        _profileError!,
                        style: TextStyle(
                          color: AppTheme.errorRed,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: _firstCtrl,
                            label: 'First Name',
                            validator: (v) => (v ?? '').trim().length < 2
                                ? 'Min 2 chars'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: _lastCtrl,
                            label: 'Last Name',
                            validator: (v) => (v ?? '').trim().length < 2
                                ? 'Min 2 chars'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _phoneCtrl,
                      label: 'Mobile (10 digits)',
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                          RegExp(r'^\d{10}$').hasMatch((v ?? '').trim())
                          ? null
                          : 'Enter a 10-digit mobile number',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: CustomTextField(
                            controller: _bibCtrl,
                            label: 'Bib Name',
                            validator: (v) {
                              final n = (v ?? '').trim().length;
                              if (n < 1) return 'Required';
                              return n > 20 ? 'At most 20 characters' : null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: LabeledDropdown(
                            label: 'T-Shirt',
                            value: _tshirtSize,
                            items: [
                              // A stored size outside the list stays visible.
                              if (!_profileSizes.contains(_tshirtSize))
                                _tshirtSize,
                              ..._profileSizes,
                            ],
                            onChanged: (v) => setState(() => _tshirtSize = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: _cityCtrl,
                            label: 'City',
                            validator: (v) =>
                                (v ?? '').trim().length < 2 ? 'Required' : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: _stateCtrl,
                            label: 'State',
                            validator: (v) =>
                                (v ?? '').trim().length < 2 ? 'Required' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            controller: _pinCtrl,
                            label: 'Pincode',
                            keyboardType: TextInputType.number,
                            validator: (v) =>
                                RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                                ? null
                                : '6 digits',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CustomTextField(
                            controller: _clubCtrl,
                            label: 'Running Club',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    CustomButton(
                      text: 'Save Profile',
                      width: double.infinity,
                      isLoading: _savingProfile,
                      onPressed: _saveProfile,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Security / Change Password Card
            StatusCard(
              child: Form(
                key: _passwordKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Account Security',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Update your login password anytime.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_passwordError != null) ...[
                      Text(
                        _passwordError!,
                        style: TextStyle(
                          color: AppTheme.errorRed,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    CustomTextField(
                      controller: _currentPwdCtrl,
                      label: 'Current Password',
                      obscureText: true,
                      validator: (v) =>
                          (v ?? '').isEmpty ? 'Enter current password' : null,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _newPwdCtrl,
                      label: 'New Password (min 8 chars)',
                      obscureText: true,
                      validator: (v) =>
                          (v ?? '').length < 8 ? 'Minimum 8 characters' : null,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _confirmPwdCtrl,
                      label: 'Confirm New Password',
                      obscureText: true,
                      validator: (v) => v != _newPwdCtrl.text
                          ? 'Passwords do not match'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    CustomButton(
                      text: 'Update Password',
                      variant: ButtonVariant.secondary,
                      width: double.infinity,
                      isLoading: _savingPassword,
                      onPressed: _changePassword,
                    ),
                  ],
                ),
              ),
            ),
            if (_hasRace &&
                widget.registration.kitCollectedAt == null &&
                widget.registration.result == null) ...[
              const SizedBox(height: 16),
              StatusCard(
                backgroundColor: AppTheme.crimsonSoft,
                border: Border.all(color: AppTheme.crimsonBorder),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Change Race Category',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'You can revoke your current race before collecting your kit at the expo and pick a different category.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.charcoalBody,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 14),
                    CustomButton(
                      text: 'Revoke & Pick Another Race',
                      variant: ButtonVariant.outline,
                      width: double.infinity,
                      isLoading: _revokingRace,
                      onPressed: _confirmAndRevokeRace,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            StatusCard(
              backgroundColor: AppTheme.errorSoft,
              border: Border.all(color: AppTheme.crimsonBorder),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Danger Zone: Delete Account',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.errorRed,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Permanently delete your user account and withdraw your runner registration${_hasRace ? ' (${widget.registration.registrationNumber})' : ''}. '
                    'This removes your digital bib pass, forfeits kit pickup, and wipes race history. This action is irreversible.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.charcoalBody,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _confirmDeleteAccount,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.errorRed,
                      side: BorderSide(color: AppTheme.errorRed),
                    ),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: const Text('Delete Account'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fact(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value.isEmpty ? '-' : value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Future<void> _confirmDeleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(
        registrationNumber: widget.registration.registrationNumber,
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient().deleteAccount();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainShellScreen()),
        (_) => false,
      );
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete your account. Please try again.'),
          ),
        );
      }
    }
  }
}

/// Deleting an account cannot be undone, so the runner types DELETE first (as on the website).
class _DeleteAccountDialog extends StatefulWidget {
  final String registrationNumber;
  const _DeleteAccountDialog({required this.registrationNumber});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final number = widget.registrationNumber;
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This permanently deletes your account and your runner registration${number.isEmpty ? '' : ' $number'}. It cannot be undone.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ctrl,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Type DELETE to confirm',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppTheme.slateMuted),
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppTheme.errorRed),
          onPressed: _ctrl.text.trim() == 'DELETE'
              ? () => Navigator.pop(context, true)
              : null,
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}
