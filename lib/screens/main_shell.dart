import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import 'auth/login_screen.dart';
import 'chat/chat_hub_screen.dart';
import 'communities/communities_screen.dart';
import 'media/media_screen.dart';
import 'races/races_screen.dart';
import 'results/results_screen.dart';
import 'training/training_screen.dart';

class MainShellScreen extends StatefulWidget {
  final int initialIndex;
  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;
  bool _redirectingToLogin = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    AuthProvider().addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    AuthProvider().removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted || _redirectingToLogin) return;
    if (!AuthProvider().isAuthenticated) {
      _redirectingToLogin = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      });
    }
  }

  void _switchTab(int index) {
    if (index == _currentIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      RacesScreen(onSelectTab: _switchTab),
      TrainingScreen(onSelectTab: _switchTab),
      ChatHubScreen(onSelectTab: _switchTab),
      const CommunitiesScreen(),
      ResultsScreen(onSelectTab: _switchTab),
      const MediaScreen(),
    ];

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      extendBody: false,
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: Container(
            height: 62,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.borderLight),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const count = 6;
                final slotWidth = constraints.maxWidth / count;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      left: _currentIndex * slotWidth,
                      top: 0,
                      bottom: 0,
                      width: slotWidth,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppTheme.crimsonSoft, Color(0xFFFFE4E6)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppTheme.crimsonPrimary.withValues(
                              alpha: 0.18,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        _buildNavItem(
                          0,
                          'Home',
                          Icons.home_outlined,
                          Icons.home_rounded,
                        ),
                        _buildNavItem(
                          1,
                          'Training',
                          Icons.directions_run_outlined,
                          Icons.directions_run_rounded,
                        ),
                        _buildNavItem(
                          2,
                          'Chat',
                          Icons.chat_bubble_outline_rounded,
                          Icons.chat_bubble_rounded,
                        ),
                        _buildNavItem(
                          3,
                          'Clubs',
                          Icons.volunteer_activism_outlined,
                          Icons.volunteer_activism_rounded,
                        ),
                        _buildNavItem(
                          4,
                          'Results',
                          Icons.emoji_events_outlined,
                          Icons.emoji_events_rounded,
                        ),
                        _buildNavItem(
                          5,
                          'Media',
                          Icons.photo_camera_outlined,
                          Icons.photo_camera_rounded,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    String label,
    IconData icon,
    IconData activeIcon,
  ) {
    final selected = _currentIndex == index;
    final color = selected ? AppTheme.crimsonPrimary : AppTheme.slateMuted;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _switchTab(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: Icon(selected ? activeIcon : icon, size: 21, color: color),
            ),
            const SizedBox(height: 2),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: color,
                letterSpacing: 0.1,
              ),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
