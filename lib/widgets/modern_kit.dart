import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import 'motion.dart';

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
          child: Reveal(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (subtitle != null) ...[
                  Text(
                    subtitle!.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.6,
                      color: AppTheme.stupaGoldDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(title, style: AppTheme.display(32)),
              ],
            ),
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
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.5,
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
    return Reveal(
      child: Container(
        margin: margin,
        decoration: AppTheme.cardDecoration,
        clipBehavior: Clip.antiAlias,
        child: Column(children: items),
      ),
    );
  }
}

/// Glossy 3D rounded-square icon badge, or a 3D raster asset when [assetPath] is given.
/// Used across every portal, role shortcut grid, and navigation row.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final String? assetPath;
  const IconTile(
    this.icon, {
    super.key,
    required this.color,
    this.size = 36,
    this.assetPath,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.3);
    if (assetPath != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: AppTheme.isDark
                ? Colors.white.withValues(alpha: 0.16)
                : AppTheme.borderLight,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.all(size * 0.05),
          child: Image.asset(
            assetPath!,
            fit: BoxFit.contain,
            cacheWidth: 180,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => _glossy3d(radius),
          ),
        ),
      );
    }
    return _glossy3d(radius);
  }

  Widget _glossy3d(BorderRadius radius) {
    final top = Color.lerp(color, Colors.white, 0.28)!;
    final mid = color;
    final bottom = Color.lerp(color, Colors.black, 0.22)!;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [top, mid, bottom],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.32),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: AppTheme.isDark ? 0.32 : 0.34),
            blurRadius: size * 0.24,
            offset: Offset(0, size * 0.1),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft top specular sheen for soft-gloss 3D clay depth.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: size * 0.5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.3),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // Subtle recessed bottom rim for tactile thickness.
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: size * 0.18,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.18),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Icon(
            icon,
            size: size * 0.54,
            color: Colors.white,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.28),
                offset: const Offset(0, 1.5),
                blurRadius: 3,
              ),
            ],
          ),
        ],
      ),
    );
  }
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
  final String? assetPath;
  const NavRow({
    super.key,
    required this.icon,
    required this.title,
    this.color,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.assetPath,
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
            IconTile(icon, color: c, assetPath: assetPath),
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
  final String? assetPath;
  const ShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.assetPath,
  });

  @override
  Widget build(BuildContext context) => PressScale(
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.rLg),
        boxShadow: AppTheme.softShadow,
      ),
      child: _tile(),
    ),
  );

  Widget _tile() => Material(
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
            IconTile(icon, color: color, size: 42, assetPath: assetPath),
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
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.rXl - 4);
    final card = Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: radius,
        border: Border.all(
          color: AppTheme.goldHairline.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6B0A0E)
                .withValues(alpha: AppTheme.isDark ? 0.25 : 0.22),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            // A soft light falling from the top-right corner gives the surface depth.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.9, -1.1),
                      radius: 1.1,
                      colors: [
                        Colors.white.withValues(alpha: 0.16),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
          ],
        ),
      ),
    );
    return Reveal(child: onTap == null ? card : PressScale(child: card));
  }
}

/// Short heading at the top of a tab: title + one-line helper.
class TabIntro extends StatelessWidget {
  final String title;
  final String? subtitle;
  const TabIntro(this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) => Reveal(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.display(25, height: 1.18)),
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
    ),
  );
}
