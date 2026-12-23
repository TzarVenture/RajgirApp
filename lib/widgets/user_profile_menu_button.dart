import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/utils/registration_guard.dart';
import '../models/user_model.dart';
import '../screens/auth/login_screen.dart';
import '../screens/media/media_screen.dart';
import '../screens/profile/profile_hub_screen.dart';
import '../screens/runner/runner_registration_wizard.dart';
import '../screens/tourism/tourism_marketplace_screen.dart';

/// Top-right user avatar pill (`SR v`) with a dropdown menu matching the website:
/// Header (Initials, Name, Role badge, Status badge) + Portal, Profile settings, Log out.
class UserProfileMenuButton extends StatefulWidget {
  final ApiUser? user;
  final VoidCallback? onProfileChanged;

  const UserProfileMenuButton({
    super.key,
    required this.user,
    this.onProfileChanged,
  });

  @override
  State<UserProfileMenuButton> createState() => _UserProfileMenuButtonState();
}

class _UserProfileMenuButtonState extends State<UserProfileMenuButton> {
  bool _menuOpen = false;

  ApiUser? get user => widget.user;
  VoidCallback? get onProfileChanged => widget.onProfileChanged;

  String get _initials {
    final f = user?.firstName.isNotEmpty == true ? user!.firstName[0] : 'R';
    final l = user?.lastName.isNotEmpty == true ? user!.lastName[0] : 'M';
    return '$f$l'.toUpperCase();
  }

  String _roleLabel(ApiRole? role) {
    if (role == null) return 'Participant';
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
        return 'Corporate';
      case ApiRole.SCHOOL_COORDINATOR:
        return 'School';
      case ApiRole.SPONSOR:
        return 'Sponsor';
      case ApiRole.VENDOR:
        return 'Vendor';
      case ApiRole.TOURISM_PARTNER:
        return 'Tourism Partner';
      case ApiRole.SUPER_ADMIN:
        return 'Admin';
    }
  }

  String _statusLabel(AccountStatus? status) {
    switch (status) {
      case AccountStatus.ACTIVE:
        return 'Active';
      case AccountStatus.PENDING_ONBOARDING:
      case AccountStatus.PENDING_APPROVAL:
        return 'Pending';
      case AccountStatus.SUSPENDED:
        return 'Suspended';
      default:
        return 'Active';
    }
  }

  Color _statusBg(AccountStatus? status) {
    switch (status) {
      case AccountStatus.ACTIVE:
      case null:
        return const Color(0xFFDCFCE7);
      case AccountStatus.PENDING_ONBOARDING:
      case AccountStatus.PENDING_APPROVAL:
        return AppTheme.stupaGoldLight;
      case AccountStatus.SUSPENDED:
        return AppTheme.crimsonSoft;
    }
  }

  Color _statusFg(AccountStatus? status) {
    switch (status) {
      case AccountStatus.ACTIVE:
      case null:
        return AppTheme.successGreen;
      case AccountStatus.PENDING_ONBOARDING:
      case AccountStatus.PENDING_APPROVAL:
        return AppTheme.stupaGoldDark;
      case AccountStatus.SUSPENDED:
        return AppTheme.crimsonPrimary;
    }
  }

  Future<void> _handleSelection(BuildContext context, String value) async {
    if (value == 'portal') {
      final role = user?.role;
      final dash = role != null
          ? RegistrationGuard.dashboardForRole(role)
          : null;
      if (dash != null) {
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => dash));
      } else {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RunnerRegistrationWizard()),
        );
      }
      onProfileChanged?.call();
    } else if (value == 'trips') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const TourismMarketplaceScreen(initialTab: 1),
        ),
      );
    } else if (value == 'media') {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const MediaScreen()));
    } else if (value == 'settings') {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ProfileHubScreen()));
      onProfileChanged?.call();
    } else if (value == 'logout') {
      final nav = Navigator.of(context);
      await ApiClient().logout();
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fullName = user?.fullName.isNotEmpty == true
        ? user!.fullName
        : 'Rajgir User';
    final roleText = _roleLabel(user?.role);
    final statusText = _statusLabel(user?.status);

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: PopupMenuButton<String>(
        offset: const Offset(0, 48),
        color: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.borderLight),
        ),
        onOpened: () => setState(() => _menuOpen = true),
        onCanceled: () => setState(() => _menuOpen = false),
        onSelected: (v) {
          setState(() => _menuOpen = false);
          _handleSelection(context, v);
        },
        itemBuilder: (_) => [
          PopupMenuItem<String>(
            enabled: false,
            padding: EdgeInsets.zero,
            child: Container(
              width: 245,
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: AppTheme.warmHeritage,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                border: Border(bottom: BorderSide(color: AppTheme.borderLight)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppTheme.crimsonPrimary,
                    backgroundImage:
                        (user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty)
                        ? NetworkImage(user!.avatarUrl!)
                        : null,
                    child: (user?.avatarUrl == null || user!.avatarUrl!.isEmpty)
                        ? Text(
                            _initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.crimsonSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                roleText,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.crimsonPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _statusBg(user?.status),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                statusText,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: _statusFg(user?.status),
                                ),
                              ),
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
          const PopupMenuItem<String>(
            value: 'portal',
            child: Row(
              children: [
                Icon(
                  Icons.grid_view_rounded,
                  size: 18,
                  color: AppTheme.slateMuted,
                ),
                SizedBox(width: 12),
                Text(
                  'Portal',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuItem<String>(
            value: 'trips',
            child: Row(
              children: [
                Icon(
                  Icons.luggage_outlined,
                  size: 18,
                  color: AppTheme.slateMuted,
                ),
                SizedBox(width: 12),
                Text(
                  'My trips',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuItem<String>(
            value: 'media',
            child: Row(
              children: [
                Icon(
                  Icons.photo_library_outlined,
                  size: 18,
                  color: AppTheme.slateMuted,
                ),
                SizedBox(width: 12),
                Text(
                  'Media & gallery',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuItem<String>(
            value: 'settings',
            child: Row(
              children: [
                Icon(
                  Icons.settings_outlined,
                  size: 18,
                  color: AppTheme.slateMuted,
                ),
                SizedBox(width: 12),
                Text(
                  'Profile settings',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuItem<String>(
            value: 'logout',
            child: Row(
              children: [
                Icon(
                  Icons.logout_rounded,
                  size: 18,
                  color: AppTheme.slateMuted,
                ),
                SizedBox(width: 12),
                Text(
                  'Log out',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ],
            ),
          ),
        ],
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: _menuOpen
                  ? AppTheme.crimsonPrimary
                  : AppTheme.stupaGoldBorder,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: AppTheme.crimsonPrimary,
                backgroundImage:
                    (user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty)
                    ? NetworkImage(user!.avatarUrl!)
                    : null,
                child: (user?.avatarUrl == null || user!.avatarUrl!.isEmpty)
                    ? Text(
                        _initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 2),
              AnimatedRotation(
                turns: _menuOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: _menuOpen
                      ? AppTheme.crimsonPrimary
                      : AppTheme.slateMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
