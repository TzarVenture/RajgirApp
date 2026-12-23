import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config/app_theme.dart';
import '../core/api/api_client.dart';
import '../core/storage/session_storage.dart';
import '../models/user_model.dart';

/// Shared building blocks for the role registration screens, mirroring the website's
/// register pages (header, "taken from your account" card, form sections, success state).

/// Loads the signed-in user: cached copy first, then a fresh `auth/me`.
Future<void> loadRegistrationUser(void Function(ApiUser?) onUser) async {
  final cached = await SessionStorage.getCachedUser();
  if (cached != null) onUser(cached);
  try {
    onUser(await ApiClient().getMe());
  } catch (_) {
    if (cached == null) onUser(null);
  }
}

class RegHeader extends StatelessWidget {
  final String tag;
  final String title;
  final String subtitle;
  const RegHeader({
    super.key,
    this.tag = 'Rajgir, Bihar · 2027',
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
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
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.place_outlined,
                size: 13,
                color: AppTheme.stupaGoldDark,
              ),
              const SizedBox(width: 4),
              Text(
                tag,
                style: const TextStyle(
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
          title.toUpperCase(),
          style: GoogleFonts.barlowCondensed(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            height: 1.05,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: const TextStyle(
            fontSize: 13.5,
            color: AppTheme.slateMuted,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class RegCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  const RegCard({super.key, required this.child, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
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

/// "`<Role>` account · Taken from your account" with name, email, mobile.
class RegAccountCard extends StatelessWidget {
  final String title;
  final ApiUser? user;
  final bool loading;
  const RegAccountCard({
    super.key,
    required this.title,
    required this.user,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final u = user;
    Widget item(String l, String v) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              l,
              style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
            ),
          ),
          Expanded(
            child: Text(
              v,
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
    return RegCard(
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
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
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
          if (u == null && loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: LinearProgressIndicator(minHeight: 3),
            )
          else if (u == null)
            const Text(
              'We could not load your account. Sign in again and retry.',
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
          ],
        ],
      ),
    );
  }
}

class RegSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  const RegSection({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return RegCard(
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

class RegLabel extends StatelessWidget {
  final String text;
  const RegLabel(this.text, {super.key});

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

/// Dropdown styled like the text fields, with a label above.
class RegDropdown extends StatelessWidget {
  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;
  const RegDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RegLabel(label),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: items.contains(value) ? value : items.first,
              items: items
                  .map(
                    (e) => DropdownMenuItem(
                      value: e,
                      child: Text(e, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class RegCheckRow extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;
  const RegCheckRow({
    super.key,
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

class RegErrorBanner extends StatelessWidget {
  final String message;
  const RegErrorBanner(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
              message,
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
}

/// Sticky submit button at the bottom of a registration screen.
class RegSubmitBar extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  const RegSubmitBar({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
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
              onPressed: loading ? null : onPressed,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(label, overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "YOU ARE REGISTERED" screen shown after a successful submit (same as the website).
class RegSuccessView extends StatelessWidget {
  final String name;
  final String roleLabel;
  final bool needsReview;
  final String? extra;
  final VoidCallback onDashboard;
  const RegSuccessView({
    super.key,
    required this.name,
    required this.roleLabel,
    required this.needsReview,
    this.extra,
    required this.onDashboard,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                color: Color(0xFFF0FDF4),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppTheme.successGreen,
                size: 50,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'YOU ARE REGISTERED',
              style: GoogleFonts.barlowCondensed(
                fontSize: 32,
                fontWeight: FontWeight.w700,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${name.isEmpty ? 'Your' : '$name, your'} $roleLabel registration is in.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.charcoalBody,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: needsReview
                    ? AppTheme.stupaGoldLight
                    : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                needsReview ? 'Waiting for organizer review' : 'Active now',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: needsReview
                      ? AppTheme.stupaGoldDark
                      : AppTheme.successGreen,
                ),
              ),
            ),
            if (extra != null) ...[
              const SizedBox(height: 16),
              Text(
                extra!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.slateMuted,
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: onDashboard,
                child: const Text('Go to my dashboard'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
