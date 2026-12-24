import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/user_model.dart';
import '../../screens/admin/admin_dashboard_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/group_partner/group_partner_dashboard_screen.dart';
import '../../screens/group_partner/group_partner_registration_screen.dart';
import '../../screens/influencer/influencer_dashboard_screen.dart';
import '../../screens/influencer/influencer_registration_screen.dart';
import '../../screens/runner/runner_dashboard_screen.dart';
import '../../screens/runner/runner_registration_wizard.dart';
import '../../screens/volunteer/volunteer_dashboard_screen.dart';
import '../../screens/volunteer/volunteer_registration_screen.dart';
import '../api/api_client.dart';
import '../storage/session_storage.dart';

/// Enforces the backend's one-registration-per-account rule before opening any
/// registration flow, and routes already-registered users to their dashboard
/// or displays the conflict dialog immediately.
class RegistrationGuard {
  static String roleLabel(ApiRole role) {
    switch (role) {
      case ApiRole.RUNNER:
        return 'Runner';
      case ApiRole.VOLUNTEER:
        return 'Volunteer';
      case ApiRole.INFLUENCER:
        return 'Influencer';
      case ApiRole.TEAM_CAPTAIN:
        return 'Team Captain';
      case ApiRole.CORPORATE_MANAGER:
        return 'Corporate Manager';
      case ApiRole.SCHOOL_COORDINATOR:
        return 'School Coordinator';
      case ApiRole.SPONSOR:
        return 'Sponsor';
      case ApiRole.VENDOR:
        return 'Vendor';
      case ApiRole.TOURISM_PARTNER:
        return 'Tourism Partner';
      case ApiRole.SUPER_ADMIN:
        return 'Administrator';
    }
  }

  /// Returns the canonical dashboard widget for a registered [role], or null
  /// if the user has not completed role onboarding yet.
  static Widget? dashboardForRole(ApiRole? role) {
    if (role == null) return null;
    if (role == ApiRole.SUPER_ADMIN) return const AdminDashboardScreen();
    if (role == ApiRole.RUNNER) return const RunnerDashboardScreen();
    if (role == ApiRole.VOLUNTEER) return const VolunteerDashboardScreen();
    if (role == ApiRole.INFLUENCER) return const InfluencerDashboardScreen();
    if (isGroupOrPartnerRole(role)) return const GroupPartnerDashboardScreen();
    return null;
  }

  /// Opens [RunnerRegistrationWizard] only if the signed-in account has no
  /// conflicting role; routes RUNNERs to [RunnerDashboardScreen].
  static Future<void> openRunnerRegistration(
    BuildContext context, {
    String? initialDistance,
    bool initialPickLater = false,
    ApiUser? knownUser,
  }) => _openGuarded(
    context,
    knownUser: knownUser,
    matchesTarget: (r) => r == ApiRole.RUNNER,
    attemptedRoleLabel: 'Runner',
    dashboardBuilder: (_) => const RunnerDashboardScreen(),
    registrationBuilder: (_) => RunnerRegistrationWizard(
      initialDistance: initialDistance,
      initialPickLater: initialPickLater,
    ),
  );

  /// Opens [VolunteerRegistrationScreen] only if the signed-in account has no
  /// conflicting role; routes VOLUNTEERs to [VolunteerDashboardScreen].
  static Future<void> openVolunteerRegistration(
    BuildContext context, {
    ApiUser? knownUser,
  }) => _openGuarded(
    context,
    knownUser: knownUser,
    matchesTarget: (r) => r == ApiRole.VOLUNTEER,
    attemptedRoleLabel: 'Volunteer',
    dashboardBuilder: (_) => const VolunteerDashboardScreen(),
    registrationBuilder: (_) => const VolunteerRegistrationScreen(),
  );

  /// Opens [InfluencerRegistrationScreen] only if the signed-in account has no
  /// conflicting role; routes INFLUENCERs to [InfluencerDashboardScreen].
  static Future<void> openInfluencerRegistration(
    BuildContext context, {
    ApiUser? knownUser,
  }) => _openGuarded(
    context,
    knownUser: knownUser,
    matchesTarget: (r) => r == ApiRole.INFLUENCER,
    attemptedRoleLabel: 'Influencer',
    dashboardBuilder: (_) => const InfluencerDashboardScreen(),
    registrationBuilder: (_) => const InfluencerRegistrationScreen(),
  );

  /// Opens [GroupPartnerRegistrationScreen] only if the signed-in account has
  /// no conflicting role; routes Group/Partner roles to [GroupPartnerDashboardScreen].
  static Future<void> openGroupPartnerRegistration(
    BuildContext context, {
    String? initialTrack,
    ApiUser? knownUser,
  }) => _openGuarded(
    context,
    knownUser: knownUser,
    matchesTarget: isGroupOrPartnerRole,
    attemptedRoleLabel: 'Group or Partner',
    dashboardBuilder: (_) => const GroupPartnerDashboardScreen(),
    registrationBuilder: (_) =>
        GroupPartnerRegistrationScreen(initialTrack: initialTrack),
  );

  static Future<void> _openGuarded(
    BuildContext context, {
    ApiUser? knownUser,
    required bool Function(ApiRole? role) matchesTarget,
    required String attemptedRoleLabel,
    required WidgetBuilder dashboardBuilder,
    required WidgetBuilder registrationBuilder,
  }) async {
    final token = await SessionStorage.getAccessToken();
    if (!context.mounted) return;

    if (token == null || token.isEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            intendedRoleLabel: attemptedRoleLabel,
            onLoginSuccess: () {
              Navigator.of(context).pop();
              _openGuarded(
                context,
                matchesTarget: matchesTarget,
                attemptedRoleLabel: attemptedRoleLabel,
                dashboardBuilder: dashboardBuilder,
                registrationBuilder: registrationBuilder,
              );
            },
          ),
        ),
      );
      return;
    }

    final user = await _resolveCurrentUser(knownUser);
    if (!context.mounted) return;

    if (user != null && user.role != null) {
      if (matchesTarget(user.role)) {
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: dashboardBuilder));
        return;
      }
      await showAlreadyRegisteredDialog(
        context,
        user: user,
        attemptedRoleLabel: attemptedRoleLabel,
      );
      return;
    }

    await Navigator.of(context)
        .push(MaterialPageRoute(builder: registrationBuilder));
  }

  /// Defensive check meant to be called from a registration screen's [initState].
  /// Returns true if navigation was redirected/blocked and the caller should abort.
  static Future<bool> enforceScreenAccess(
    BuildContext context, {
    required bool Function(ApiRole? role) matchesTarget,
    required String attemptedRoleLabel,
    required WidgetBuilder dashboardBuilder,
  }) async {
    final user = await _resolveCurrentUser(null);
    if (!context.mounted || user == null || user.role == null) return false;

    if (matchesTarget(user.role)) {
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: dashboardBuilder));
      return true;
    }

    await showAlreadyRegisteredDialog(
      context,
      user: user,
      attemptedRoleLabel: attemptedRoleLabel,
    );
    if (context.mounted) Navigator.of(context).pop();
    return true;
  }

  static Future<ApiUser?> _resolveCurrentUser(ApiUser? fallback) async {
    try {
      return await ApiClient().getMe();
    } catch (_) {
      return fallback ?? await SessionStorage.getCachedUser();
    }
  }

  /// Displays the backend-aligned conflict dialog explaining why the signed-in
  /// account cannot register for another role.
  static Future<void> showAlreadyRegisteredDialog(
    BuildContext context, {
    required ApiUser user,
    required String attemptedRoleLabel,
  }) {
    final existingLabel = user.role != null
        ? roleLabel(user.role!)
        : 'another role';
    final name = user.fullName.trim().isNotEmpty
        ? user.fullName.trim()
        : 'This account';

    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: AppTheme.crimsonPrimary),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Already registered',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
              ),
            ),
          ],
        ),
        content: Text(
          '$name, this account is registered as $existingLabel. '
          'Each account can hold one registration, so it cannot also register as $attemptedRoleLabel.\n\n'
          'To register as $attemptedRoleLabel, use a different email and mobile number, '
          'or delete your existing account from your profile.',
          style: TextStyle(
            fontSize: 14,
            color: AppTheme.charcoalBody,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'OK',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppTheme.crimsonPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
