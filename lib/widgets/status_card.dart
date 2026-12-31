import 'package:flutter/material.dart';

import '../config/app_theme.dart';

class StatusCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;
  final Border? border;
  final VoidCallback? onTap;

  const StatusCard({
    super.key,
    required this.child,
    this.padding,
    this.backgroundColor,
    this.border,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget body = Padding(
      padding: padding ?? const EdgeInsets.all(18),
      child: child,
    );

    if (onTap != null) {
      body = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.rLg),
        child: body,
      );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.rLg),
        boxShadow: backgroundColor == null ? AppTheme.softShadow : null,
      ),
      child: Material(
        color: backgroundColor ?? AppTheme.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.rLg),
          side:
              border?.top ?? BorderSide(color: AppTheme.borderLight, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: body,
      ),
    );
  }
}
