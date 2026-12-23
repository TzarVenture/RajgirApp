import 'package:flutter/material.dart';

import '../config/app_theme.dart';

enum BadgeVariant { primary, gold, success, warning, neutral }

class MetricBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final BadgeVariant variant;

  const MetricBadge({
    super.key,
    required this.label,
    this.icon,
    this.variant = BadgeVariant.primary,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color border;
    Color text;

    switch (variant) {
      case BadgeVariant.primary:
        bg = AppTheme.crimsonSoft;
        border = AppTheme.crimsonBorder;
        text = AppTheme.crimsonPrimary;
        break;
      case BadgeVariant.gold:
        bg = AppTheme.stupaGoldLight;
        border = AppTheme.stupaGoldBorder;
        text = AppTheme.stupaGoldDark;
        break;
      case BadgeVariant.success:
        bg = const Color(0xFFF0FDF4);
        border = const Color(0xFFBBF7D0);
        text = AppTheme.successGreen;
        break;
      case BadgeVariant.warning:
        bg = const Color(0xFFFFFBEB);
        border = const Color(0xFFFDE68A);
        text = AppTheme.warningOrange;
        break;
      case BadgeVariant.neutral:
        bg = AppTheme.baseCanvas;
        border = AppTheme.borderLight;
        text = AppTheme.slateMuted;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: text),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: text,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
