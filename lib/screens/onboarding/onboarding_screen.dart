import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/storage/session_storage.dart';

/// First-launch walkthrough: what the app does and where things are. Shown once per phone.
class OnboardingScreen extends StatefulWidget {
  /// Where to go when the walkthrough ends (login or the main tabs).
  final Widget next;
  const OnboardingScreen({super.key, required this.next});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _ctrl = PageController();
  int _page = 0;

  static const _pages = [
    (
      'assets/images/hero-scene.jpg',
      'Rajgir Marathon 2027',
      'Run through the heritage, hills and history of Rajgir, Bihar. Everything for race weekend lives in this app.',
    ),
    (
      'assets/images/tile-runners.jpg',
      'Your race, in one place',
      'Register, pay, get your bib and QR race pass, follow your training plan and see your results.',
    ),
    (
      'assets/images/volunteerCard.jpg',
      'For every role',
      'Volunteers, creators, clubs, companies, schools, sponsors, vendors and hotels each get their own home tab.',
    ),
    (
      'assets/images/tile-heritage.jpg',
      'Find anything fast',
      'Use the tabs at the bottom. Chats and clubs are in Community; your profile, help and settings are under You.',
    ),
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await SessionStorage.setOnboarded();
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => widget.next));
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C10),
      body: Stack(
        children: [
          PageView.builder(
            controller: _ctrl,
            itemCount: _pages.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) {
              final (image, title, text) = _pages[i];
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    image,
                    fit: BoxFit.cover,
                    cacheWidth: 1200,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: Color(0xFF15151B)),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x33000000), Color(0xEE0C0C10)],
                        stops: [0.25, 0.75],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 56, 24, 150),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontFamily: AppTheme.displayFamily,
                                  fontSize: 32,
                                  height: 1.15,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: -0.2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                text,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  height: 1.5,
                                  color: Color(0xD9FFFFFF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: TextButton(
                  onPressed: _finish,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: const Text('Skip'),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _pages.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _page ? 22 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? AppTheme.crimsonPrimary
                                  : const Color(0x66FFFFFF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: last
                            ? _finish
                            : () => _ctrl.nextPage(
                                duration: const Duration(milliseconds: 320),
                                curve: Curves.easeOutCubic,
                              ),
                        child: Text(last ? 'Get started' : 'Next'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
