import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import 'auth/login_screen.dart';
import 'chat/chat_hub_screen.dart';
import 'communities/communities_screen.dart';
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
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(top: BorderSide(color: AppTheme.borderLight, width: 1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                _buildNavItem(0, 'Home', Icons.home_outlined, Icons.home_rounded),
                _buildNavItem(1, 'Training', Icons.directions_run_outlined, Icons.directions_run_rounded),
                _buildNavItem(2, 'Chat', Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded),
                _buildNavItem(3, 'Community', Icons.volunteer_activism_outlined, Icons.volunteer_activism_rounded),
                _buildNavItem(4, 'Results', Icons.emoji_events_outlined, Icons.emoji_events_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, String label, IconData icon, IconData activeIcon) {
    final selected = _currentIndex == index;
    final color = selected ? AppTheme.crimsonPrimary : AppTheme.slateMuted;

    return Expanded(
      child: InkWell(
        onTap: () => _switchTab(index),
        splashColor: AppTheme.crimsonSoft,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: 3,
              width: selected ? 28 : 0,
              margin: const EdgeInsets.only(bottom: 7),
              decoration: BoxDecoration(
                color: AppTheme.crimsonPrimary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            AnimatedScale(
              scale: selected ? 1.12 : 1.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: Icon(selected ? activeIcon : icon, size: 22, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: color,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
