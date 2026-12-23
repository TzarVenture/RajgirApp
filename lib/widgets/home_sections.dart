import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import 'animated_reveal.dart';

/// Dark horizontal highlights bar matching frontend FactsMarquee.
class FactsMarqueeBar extends StatelessWidget {
  const FactsMarqueeBar({super.key});

  static const _facts = [
    (Icons.workspace_premium_rounded, 'AIMS-certified course'),
    (Icons.timer_outlined, 'RFID chip timing with live SMS splits'),
    (Icons.temple_buddhist_outlined, '2,500 years of living history'),
    (Icons.terrain_rounded, 'Five sacred hills'),
    (Icons.flag_rounded, 'Heritage finish at Vishwa Shanti Stupa'),
    (Icons.medical_services_outlined, 'Medical aid every 1.5 km'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            for (int i = 0; i < _facts.length; i++) ...[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Icon(
                      _facts[i].$1,
                      size: 15,
                      color: const Color(0xFFFF8A8F),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _facts[i].$2,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (i < _facts.length - 1)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  transform: Matrix4.rotationZ(0.785),
                  color: AppTheme.crimsonPrimary,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dark event numbers showcase matching frontend QuickBand.
class DarkStatsShowcase extends StatelessWidget {
  const DarkStatsShowcase({super.key});

  static const _stats = [
    ('42.2 km', 'Full marathon course'),
    ('5,000+', 'Expected runners'),
    ('₹15 L+', 'Cash prize purse'),
    ('2,500 yrs', 'Of living heritage'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 2.1,
            children: _stats.map((s) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    s.$1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    width: 28,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonPrimary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    s.$2,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.68),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          Text(
            'Planned targets for 2027, updated with verified numbers.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// Four steps from sign-up to start line matching frontend HowItWorks.
class HowItWorksSection extends StatelessWidget {
  const HowItWorksSection({super.key});

  static const _steps = [
    (
      Icons.person_add_alt_1_rounded,
      'Create your account',
      'Sign up with your email and verify it.',
    ),
    (
      Icons.groups_rounded,
      'Tell us who you are',
      'Runner, club, company, school or partner.',
    ),
    (
      Icons.confirmation_number_outlined,
      'Complete your registration',
      'Pick your category or package. You only pay if your role has a fee.',
    ),
    (
      Icons.dashboard_customize_outlined,
      'Use your dashboard',
      'Bib, schedule, roster, invoices and support in one place.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'HOW IT WORKS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: AppTheme.crimsonPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'From sign-up to start line in four steps',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 16),
          for (int i = 0; i < _steps.length; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppTheme.crimsonSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.crimsonBorder),
                      ),
                      child: Icon(
                        _steps[i].$1,
                        size: 20,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: AppTheme.obsidianHeadings,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _steps[i].$2,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.obsidianHeadings,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _steps[i].$3,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.slateMuted,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (i < _steps.length - 1) const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

/// Dusk-to-sunrise gradient heritage card matching frontend WhyRajgir.
class WhyRajgirCard extends StatelessWidget {
  final VoidCallback onExplore;
  const WhyRajgirCard({super.key, required this.onExplore});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B1F4B), Color(0xFF6B366B), Color(0xFFD97254)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B1F4B).withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'WHY RAJGIR',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: Color(0xFFFFD9A0),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Run where history is still standing',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Start at the Vishwa Shanti Stupa, climb past the Cyclopean Wall and finish where an empire once began.',
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.86),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _HeritageStat(value: '2,500', label: 'years of history'),
              _HeritageStat(value: '5', label: 'sacred hills'),
              _HeritageStat(value: '1', label: 'Stupa finish'),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedScaleTap(
            onTap: onExplore,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Explore Rajgir',
                    style: TextStyle(
                      color: AppTheme.obsidianHeadings,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: AppTheme.obsidianHeadings,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeritageStat extends StatelessWidget {
  final String value;
  final String label;
  const _HeritageStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }
}

/// Interactive FAQ accordion matching frontend Faq.tsx.
class FaqSection extends StatelessWidget {
  const FaqSection({super.key});

  static const _items = [
    (
      'How do I register?',
      'Create an account, choose your role, then complete the registration. Runners pick a category and pay online. Not every role has a fee.',
    ),
    (
      'Who can run?',
      'Minimum ages: 42.2K: 18+, 21.1K: 18+, 10K: 14+, 5K: 10+, 3K: 5+. Families can join the 3K Fun Run together.',
    ),
    (
      'Where and when is the race?',
      'Sunday, 21 November 2027 in Rajgir, Bihar. The start and finish are at Vishwa Shanti Stupa; the marathon starts at 05:00 AM IST.',
    ),
    (
      'Where is the expo?',
      'At Rajgir Convention Centre on 19 Nov and 20 Nov. Opening hours are listed on your dashboard once you register.',
    ),
    (
      'Can I volunteer or bring my club, company or school?',
      'Yes. Each has its own sign-up and dashboard. Volunteers attend a briefing at Rajgir Convention Centre.',
    ),
    (
      'I am visiting Rajgir. Where do I start?',
      'Open the Explore tab for hotels, sightseeing landmarks, travel routes by air/train/road, and race-day helplines.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'QUICK ANSWERS',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            color: AppTheme.crimsonPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Good to know',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderLight),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (int i = 0; i < _items.length; i++) ...[
                Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    title: Text(
                      _items[i].$1,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    iconColor: AppTheme.crimsonPrimary,
                    collapsedIconColor: AppTheme.slateMuted,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _items[i].$2,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.slateMuted,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < _items.length - 1)
                  const Divider(height: 1, color: AppTheme.borderLight),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
