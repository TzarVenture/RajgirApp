import 'package:flutter/material.dart';

import '../../config/app_theme.dart';

/// A person's photo, or their initials when there is none (or it does not load).
class PersonAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double radius;
  final bool online;
  const PersonAvatar({
    super.key,
    required this.name,
    this.url,
    this.radius = 18,
    this.online = false,
  });

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    final photo = url ?? '';
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.inputFill,
      foregroundImage: photo.startsWith('http') ? NetworkImage(photo) : null,
      onForegroundImageError: photo.startsWith('http') ? (_, __) {} : null,
      child: Text(
        parts.isEmpty
            ? '?'
            : parts.take(2).map((p) => p.characters.first).join().toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: radius * 0.7,
          fontWeight: FontWeight.w600,
          color: AppTheme.charcoalBody,
        ),
      ),
    );
    if (!online) return avatar;
    return Stack(
      children: [
        avatar,
        Positioned(
          right: 0,
          bottom: 0,
          child: Semantics(
            label: 'Online',
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppTheme.successGreen,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.surfaceElevated, width: 2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
