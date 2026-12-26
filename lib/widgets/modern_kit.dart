import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';

/// Modern building blocks used by the redesigned screens: large titles, grouped
/// settings-style lists, tinted icon tiles, stat pills and hero cards.

/// Big left-aligned page title with optional subtitle and trailing actions.
class LargeTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final EdgeInsets padding;
  const LargeTitle(
    this.title, {
    super.key,
    this.subtitle,
    this.actions = const [],
    this.padding = const EdgeInsets.fromLTRB(20, 12, 12, 8),
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (subtitle != null)
                Text(
                  subtitle!.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: AppTheme.crimsonPrimary,
                  ),
                ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 30,
                  height: 1.15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.9,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
            ],
          ),
        ),
        ...actions,
      ],
    ),
  );
}

/// Small uppercase group label above a [GroupCard].
class GroupLabel extends StatelessWidget {
  final String text;
  const GroupLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.1,
        color: AppTheme.slateMuted,
      ),
    ),
  );
}

/// Rounded card holding [NavRow]s separated by hairlines (iOS / Material 3 settings style).
class GroupCard extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets margin;
  const GroupCard({
    super.key,
    required this.children,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 64,
            color: AppTheme.borderLight,
          ),
        );
      }
      items.add(children[i]);
    }
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTheme.rLg),
        border: Border.all(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: items),
    );
  }
}

/// Coloured rounded-square icon.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconTile(this.icon, {super.key, required this.color, this.size = 36});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: AppTheme.isDark ? 0.2 : 0.12),
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(icon, size: size * 0.55, color: color),
  );
}

/// A tappable row: tinted icon, title, optional subtitle / trailing badge, chevron.
class NavRow extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  const NavRow({
    super.key,
    required this.icon,
    required this.title,
    this.color,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = destructive ? AppTheme.errorRed : (color ?? AppTheme.slateMuted);
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(
          children: [
            IconTile(icon, color: c),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: destructive
                          ? AppTheme.errorRed
                          : AppTheme.obsidianHeadings,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              Flexible(child: trailing!),
              const SizedBox(width: 6),
            ],
            if (onTap != null && !destructive)
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: AppTheme.coolGrey,
              ),
          ],
        ),
      ),
    );
  }
}

/// Square shortcut tile for grids (icon on top, label below).
class ShortcutTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const ShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: AppTheme.surfaceElevated,
    borderRadius: BorderRadius.circular(AppTheme.rLg),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppTheme.rLg),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTheme.rLg),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTile(icon, color: color, size: 40),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Grid of [ShortcutTile]s, 3 or 4 per row depending on width.
class ShortcutGrid extends StatelessWidget {
  final List<ShortcutTile> tiles;
  final EdgeInsets padding;
  const ShortcutGrid({
    super.key,
    required this.tiles,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final cols = c.maxWidth > 520 ? 4 : 3;
      // Height grows with the phone's text size: padding + icon + gap + two label lines.
      final line = MediaQuery.textScalerOf(context).scale(12) * 1.25;
      final cell = (c.maxWidth - padding.horizontal - 10 * (cols - 1)) / cols;
      final extent = (24 + 40 + 8 + line * 2 + 6).clamp(
        cell * 0.95,
        double.infinity,
      );
      return GridView(
        shrinkWrap: true,
        padding: padding,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: extent,
        ),
        children: tiles,
      );
    },
  );
}

/// Pill-shaped status label.
class StatusPill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const StatusPill(this.text, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: AppTheme.isDark ? 0.2 : 0.12),
      borderRadius: BorderRadius.circular(40),
    ),
    // One Text (icon inline) so it ellipsizes when space is tight and never needs a flex parent.
    child: Text.rich(
      TextSpan(
        children: [
          if (icon != null) ...[
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(icon, size: 13, color: color),
            ),
            const TextSpan(text: ' '),
          ],
          TextSpan(text: text),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

/// Gradient hero card with white content.
class HeroCard extends StatelessWidget {
  final Widget child;
  final Gradient gradient;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const HeroCard({
    super.key,
    required this.child,
    this.gradient = AppTheme.heroGradient,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: gradient,
      borderRadius: BorderRadius.circular(AppTheme.rXl - 4),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFFE31B23)
              .withValues(alpha: AppTheme.isDark ? 0.18 : 0.22),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.rXl - 4),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// Short heading at the top of a tab: title + one-line helper.
class TabIntro extends StatelessWidget {
  final String title;
  final String? subtitle;
  const TabIntro(this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppTheme.slateMuted,
            ),
          ),
        ],
      ],
    ),
  );
}
