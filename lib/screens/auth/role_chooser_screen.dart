import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/user_model.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// One role card. Mirrors the website's ACCOUNT_TYPES (frontend/src/lib/auth/roles.ts)
/// and the card look/photo per role (lib/home/roles.ts LOOK, lib/home/rolePhotos.ts PHOTO).
class _RoleOption {
  final String title;
  final String description;
  final Color color;
  final String photo;
  final Alignment photoAlign;
  final bool needsReview;
  final Future<void> Function(BuildContext context, ApiUser? user) open;
  const _RoleOption(
    this.title,
    this.description,
    this.color,
    this.photo,
    this.photoAlign,
    this.needsReview,
    this.open,
  );
}

class _AccountType {
  final String tab;
  final String title;
  final String description;
  final List<_RoleOption> roles;
  const _AccountType(this.tab, this.title, this.description, this.roles);
}

Future<void> _group(BuildContext c, ApiUser? u, String track) =>
    RegistrationGuard.openGroupPartnerRegistration(
      c,
      initialTrack: track,
      knownUser: u,
    );

final List<_AccountType> _accountTypes = [
  _AccountType(
    'Individual',
    'Individual',
    "I'm taking part on my own: running, volunteering or creating content.",
    [
      _RoleOption(
        'Runner',
        'Run the 42.2K, 21.1K, 10K, 5K or 3K and get your bib and QR pass.',
        const Color(0xFFE31B23),
        'assets/images/runnerCard.jpg',
        const Alignment(0, -0.2),
        false,
        (c, u) => RegistrationGuard.openRunnerRegistration(c, knownUser: u),
      ),
      _RoleOption(
        'Volunteer',
        'Join the race-day crew: hydration, marshalling and runner support.',
        const Color(0xFF15803D),
        'assets/images/volunteerCard.jpg',
        const Alignment(0, -0.4),
        true,
        (c, u) => RegistrationGuard.openVolunteerRegistration(c, knownUser: u),
      ),
      _RoleOption(
        'Influencer / Creator',
        'Fitness creators and vloggers who want to cover and promote the race.',
        const Color(0xFFC026D3),
        'assets/images/hero-scene.jpg',
        const Alignment(-0.6, 0.2),
        true,
        (c, u) => RegistrationGuard.openInfluencerRegistration(c, knownUser: u),
      ),
    ],
  ),
  _AccountType(
    'Group',
    'Group or Organization',
    "I'm registering a team, company or school.",
    [
      _RoleOption(
        'Team / Running Club',
        'Register your running club or community group together.',
        const Color(0xFF1D4ED8),
        'assets/images/tile-runners.jpg',
        Alignment.center,
        false,
        (c, u) => _group(c, u, 'team'),
      ),
      _RoleOption(
        'Company',
        'HR and CSR teams registering employees in bulk with GST invoicing.',
        const Color(0xFF334155),
        'assets/images/tile-valley.jpg',
        const Alignment(-0.6, 0.2),
        true,
        (c, u) => _group(c, u, 'corporate'),
      ),
      _RoleOption(
        'School / College',
        'Teachers and directors registering a student contingent.',
        const Color(0xFF7C3AED),
        'assets/images/tile-runners.jpg',
        const Alignment(0.7, 0.4),
        true,
        (c, u) => _group(c, u, 'school'),
      ),
    ],
  ),
  _AccountType(
    'Business',
    'Business Partner',
    "I'm a brand, exhibitor or local business working with the event.",
    [
      _RoleOption(
        'Sponsor',
        'Title, hydration, recovery or apparel partnerships with the marathon.',
        const Color(0xFFB45309),
        'assets/images/hero-scene.jpg',
        const Alignment(0.6, 0),
        true,
        (c, u) => _group(c, u, 'sponsor'),
      ),
      _RoleOption(
        'Vendor',
        'Book a stall to sell running gear, nutrition or local food.',
        const Color(0xFFEA580C),
        'assets/images/tile-valley.jpg',
        const Alignment(0.6, 0),
        true,
        (c, u) => _group(c, u, 'vendor'),
      ),
      _RoleOption(
        'Hotel & Tourism',
        'Hotels, transport and heritage guides serving visiting runners.',
        const Color(0xFF0F766E),
        'assets/images/tile-heritage.jpg',
        const Alignment(0, -0.2),
        true,
        (c, u) => _group(c, u, 'tourism'),
      ),
    ],
  ),
];

/// "Register Here" — pick the role you want to take part as (same as the website /register page).
/// Each card opens that role's registration flow; sign-in and the one-registration-per-account rule
/// are handled by [RegistrationGuard].
class RoleChooserScreen extends StatefulWidget {
  const RoleChooserScreen({super.key});

  @override
  State<RoleChooserScreen> createState() => _RoleChooserScreenState();
}

class _RoleChooserScreenState extends State<RoleChooserScreen> {
  int _tab = 0;
  ApiUser? _user;
  bool _signedIn = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final token = await SessionStorage.getAccessToken();
    ApiUser? user = await SessionStorage.getCachedUser();
    if (token != null && token.isNotEmpty) {
      try {
        user = await ApiClient().getMe();
      } catch (_) {}
    } else {
      user = null;
    }
    if (!mounted) return;
    setState(() {
      _user = user;
      _signedIn = token != null && token.isNotEmpty;
    });
    // Already registered: there is nothing to choose, go straight to the dashboard.
    final dash = RegistrationGuard.dashboardForRole(user?.role);
    if (dash != null && mounted) {
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => dash));
    }
  }

  Future<void> _open(_RoleOption role) async {
    await role.open(context, _user);
    if (mounted) _loadUser();
  }

  @override
  Widget build(BuildContext context) {
    final type = _accountTypes[_tab];
    final firstName = (_user?.firstName.isNotEmpty ?? false)
        ? _user!.firstName
        : _user?.fullName.split(' ').first;
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Register')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_signedIn && _user != null) ...[
              Center(child: _AccountChip(email: _user!.email)),
              const SizedBox(height: 16),
            ],
            Text(
              _signedIn && (firstName ?? '').isNotEmpty
                  ? 'Welcome, $firstName'
                  : 'Register Here',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppTheme.displayFamily,
                fontSize: 26,
                fontWeight: FontWeight.w400,
                color: AppTheme.obsidianHeadings,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _signedIn ? 'Choose how you want to take part.' : 'Pick the role that fits you. A free account takes a minute.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.slateMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            _Segmented(
              labels: [for (final t in _accountTypes) t.tab],
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 16),
            Text(
              type.title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              type.description,
              style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Column(
                key: ValueKey(_tab),
                children: [
                  for (final role in type.roles)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _RoleCard(role: role, onTap: () => _open(role)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(),
            if (!_signedIn)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Already have an account?',
                    style: TextStyle(fontSize: 14, color: AppTheme.slateMuted),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        )
                        .then((_) => _loadUser()),
                    child: const Text('Sign in'),
                  ),
                  Text(
                    'New here?',
                    style: TextStyle(fontSize: 14, color: AppTheme.slateMuted),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => const SignupScreen(),
                          ),
                        )
                        .then((_) => _loadUser()),
                    child: const Text('Create account'),
                  ),
                ],
              ),
            Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Runners and teams are active right away. Other roles are reviewed by the organisers first.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.coolGrey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountChip extends StatelessWidget {
  final String email;
  const _AccountChip({required this.email});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: AppTheme.inkSurface,
            child: Text(
              email.isEmpty ? '?' : email[0].toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              email,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  const _Segmented({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected
                        ? AppTheme.surfaceElevated
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(40),
                    boxShadow: i == selected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: i == selected
                          ? AppTheme.obsidianHeadings
                          : AppTheme.slateMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final _RoleOption role;
  final VoidCallback onTap;
  const _RoleCard({required this.role, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        role.photo,
                        fit: BoxFit.cover,
                        alignment: role.photoAlign,
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(height: 3, color: role.color),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      role.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      role.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: Color(0xFF4A4A55),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: role.color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        role.needsReview
                            ? 'Reviewed by organisers'
                            : 'Active instantly',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: role.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.arrow_forward_rounded, size: 18, color: role.color),
            ],
          ),
        ),
      ),
    );
  }
}
