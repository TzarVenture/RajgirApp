import 'dart:async';

import 'package:flutter/material.dart';

import '../screens/home/how_it_works_screen.dart';
import '../config/app_theme.dart';
import '../models/runner_model.dart';
import '../models/race_entry_rules.dart';
import '../screens/races/race_planner.dart';
import 'status_card.dart';
import 'ui.dart';

/// Dates and places shown on the home screen (the same facts as the website).
abstract final class RaceEvent {
  static const dateLine = 'Sunday, 21 November 2027';
  static const startFinish = 'Vishwa Shanti Stupa, Ratnagiri Hills';
  static const expoVenue = 'Kund Ground, Rajgir';
  static const briefingVenue = 'Rajgir Sports Complex';

  /// The first start, from the races on sale. "HH:MM" sorts as text.
  static RaceCategory? first(List<RaceCategory> races) => races.isEmpty
      ? null
      : races.reduce((a, b) => b.startTime.compareTo(a.startTime) < 0 ? b : a);

  /// When the first race starts, in UTC (start times are India time).
  static DateTime startUtc(List<RaceCategory> races) {
    final time = (first(races)?.startTime ?? '05:00').split(':');
    return DateTime.utc(
      2027,
      11,
      21,
      int.tryParse(time.first) ?? 5,
      time.length > 1 ? int.tryParse(time[1]) ?? 0 : 0,
    ).subtract(const Duration(hours: 5, minutes: 30));
  }
}

/// The opening picture: what and when, one main action, and the time left.
class HomeHero extends StatelessWidget {
  final String? greeting;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback onExplore;
  final List<RaceCategory> races;
  const HomeHero({
    super.key,
    this.greeting,
    required this.actionLabel,
    required this.onAction,
    required this.onExplore,
    required this.races,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/hero-scene.jpg',
            fit: BoxFit.cover,
            cacheWidth: 1200,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => ColoredBox(color: AppTheme.darkPanel),
          ),
        ),
        // Gradient scrim for crisp readability across sky, runners, and countdown.
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x990F172A),
                  Color(0x880F172A),
                  Color(0xD90F172A),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (greeting != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        greeting!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.crimsonPrimary.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 12,
                          color: Colors.white,
                        ),
                        SizedBox(width: 5),
                        Text(
                          RaceEvent.dateLine,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              const Text(
                'Where every step tells a story.',
                style: TextStyle(
                  fontFamily: AppTheme.displayFamily,
                  fontSize: 28,
                  height: 1.15,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Run through the heritage, hills and history of Rajgir, Bihar.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onAction,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            actionLabel,
                            maxLines: 1,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: onExplore,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Explore Rajgir',
                            maxLines: 1,
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              RaceCountdown(startUtc: RaceEvent.startUtc(races)),
            ],
          ),
        ),
      ],
    ),
  );
}

class RaceCountdown extends StatefulWidget {
  final DateTime startUtc;
  const RaceCountdown({super.key, required this.startUtc});

  @override
  State<RaceCountdown> createState() => _RaceCountdownState();
}

class _RaceCountdownState extends State<RaceCountdown> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.startUtc.difference(DateTime.now().toUtc());
    if (left.isNegative) {
      return const Text(
        'The race has started.',
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      );
    }
    final parts = [
      (left.inDays, 'days'),
      (left.inHours % 24, 'hours'),
      (left.inMinutes % 60, 'min'),
      (left.inSeconds % 60, 'sec'),
    ];
    return Semantics(
      label: '${left.inDays} days to the first start',
      excludeSemantics: true,
      child: Row(
        children: [
          for (final p in parts) ...[
            if (p != parts.first) const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.34),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${p.$1}'.padLeft(2, '0'),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      p.$2.toUpperCase(),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One race on sale, with its state and what the runner can do about it.
class RaceCard extends StatelessWidget {
  final RaceCategory race;
  final VoidCallback onTap;
  const RaceCard({super.key, required this.race, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final open = !race.isClosed && !race.isNotYetOpen && !race.isSoldOut;
    final left = race.spotsLeft;
    final state = race.isClosed
        ? 'Registration closed'
        : race.isNotYetOpen
        ? race.unavailableLabel ?? 'Opens soon'
        : race.isSoldOut
        ? 'Sold out'
        : left != null && left <= 100
        ? 'Only $left places left'
        : null;
    final image = race.imageUrl ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image.isNotEmpty)
              Image.network(
                image,
                height: 140,
                fit: BoxFit.cover,
                cacheWidth: 1200,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state != null)
                    Text(
                      state,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: open
                            ? AppTheme.warningOrange
                            : AppTheme.slateMuted,
                      ),
                    ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(race.distance, style: text.headlineSmall),
                      Text('₹${race.fee}', style: text.titleLarge),
                    ],
                  ),
                  Text(race.title, style: text.bodyLarge),
                  const SizedBox(height: 8),
                  Text(
                    [
                      'Starts ${race.formattedStartTime}',
                      'time limit ${race.formattedCutoff}',
                      'ages ${race.minAge} and over',
                      if (race.isTimed) 'chip timed',
                    ].join(', '),
                    style: text.bodySmall,
                  ),
                  if (race.perks.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Includes ${race.perks.join(', ')}',
                      style: text.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: onTap,
                    child: Text(open ? 'Register' : 'Sign up and choose later'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Every way to take part. Tapping one opens the sign-up choices.
class RolesGrid extends StatelessWidget {
  final VoidCallback onPick;
  const RolesGrid({super.key, required this.onPick});

  static const _roles = [
    (Icons.directions_run_rounded, 0xFFE31B23, 'Runner', 'Pick your distance'),
    (
      Icons.volunteer_activism_outlined,
      0xFF15803D,
      'Volunteer',
      'Join the race-day crew',
    ),
    (
      Icons.videocam_outlined,
      0xFFC026D3,
      'Creator',
      'Cover the race, run campaigns',
    ),
    (Icons.groups_outlined, 0xFF1D4ED8, 'Club or team', 'Register your group'),
    (Icons.business_outlined, 0xFF334155, 'Company', 'Register your employees'),
    (Icons.school_outlined, 0xFF7C3AED, 'School', 'Bring your students'),
    (Icons.handshake_outlined, 0xFFB45309, 'Sponsor', 'Back the marathon'),
    (Icons.storefront_outlined, 0xFFEA580C, 'Vendor', 'Book an expo stall'),
    (
      Icons.hotel_outlined,
      0xFF0F766E,
      'Tourism partner',
      'Host visiting runners',
    ),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 600 ? 3 : 2;
      final text = Theme.of(context).textTheme;
      return Column(
        children: [
          for (var i = 0; i < _roles.length; i += columns)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    for (final r in _roles.skip(i).take(columns))
                      Expanded(
                        child: StatusCard(
                          onTap: onPick,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(r.$1, color: Color(r.$2)),
                              const SizedBox(height: 12),
                              Text(r.$3, style: text.titleMedium),
                              Text(r.$4, style: text.bodySmall),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Four steps from sign-up to dashboard.
class HowItWorksSection extends StatelessWidget {
  const HowItWorksSection({super.key});

  static const _steps = [
    ('Create your account', 'Sign up with your email and verify it.'),
    ('Tell us who you are', 'Runner, club, company, school or partner.'),
    (
      'Complete your registration',
      'Pick your category or package. You only pay if your role has a fee.',
    ),
    (
      'Use your dashboard',
      'Bib, schedule, roster, invoices and support in one place.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return StatusCard(
      child: Column(
        spacing: 16,
        children: [
          for (final (i, s) in _steps.indexed)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: AppTheme.crimsonSoft,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.$1, style: text.titleMedium),
                      Text(s.$2, style: text.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          OutlinedButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const HowItWorksScreen())),
            child: const Text('See the steps for your role'),
          ),
        ],
      ),
    );
  }
}

/// The three days of race weekend.
class RaceWeekendSection extends StatelessWidget {
  final List<RaceCategory> races;
  const RaceWeekendSection({super.key, required this.races});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final first = RaceEvent.first(races);
    final days = [
      (
        'Fri 19',
        'Expo and bib pickup',
        '10 AM to 8 PM, ${RaceEvent.expoVenue}',
      ),
      (
        'Sat 20',
        'Expo and bib pickup',
        '10 AM to 6 PM, ${RaceEvent.expoVenue}. Volunteer briefing at 3 PM, ${RaceEvent.briefingVenue}',
      ),
      (
        'Sun 21',
        'Race day',
        first == null
            ? 'Start and finish at ${RaceEvent.startFinish}'
            : 'First start ${first.formattedStartTime}, ${RaceEvent.startFinish}',
      ),
    ];
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          for (final d in days)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 64, child: Text(d.$1, style: text.titleMedium)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.$2, style: text.titleMedium),
                      Text(d.$3, style: text.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          Text(
            'Times may change until the race handbook is published.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Why Rajgir, leading to stays and tours.
class WhyRajgirCard extends StatelessWidget {
  final VoidCallback onExplore;
  const WhyRajgirCard({super.key, required this.onExplore});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return StatusCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset(
            'assets/images/tile-heritage.jpg',
            height: 160,
            fit: BoxFit.cover,
            cacheWidth: 1200,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Run where history is still standing',
                  style: text.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Start at the Vishwa Shanti Stupa, climb past the Cyclopean Wall and finish where an empire once began.',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: onExplore,
                  child: const Text('Find stays and tours'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Common questions. Ages and start times come from the races on sale.
class FaqSection extends StatelessWidget {
  final List<RaceCategory> races;
  const FaqSection({super.key, required this.races});

  @override
  Widget build(BuildContext context) {
    final ages = races.map((r) => '${r.distance}: ${r.minAge}+').join(', ');
    final first = RaceEvent.first(races);
    final items = [
      (
        'How do I register?',
        'Create an account, choose your role, then complete the registration. Runners pick a category and pay online. Not every role has a fee.',
      ),
      (
        'Who can run?',
        ages.isEmpty
            ? 'Race categories and age limits will be announced soon.'
            : 'Minimum ages on race day are $ages.',
      ),
      (
        'Where and when is the race?',
        '${RaceEvent.dateLine} in Rajgir, Bihar. The start and finish are at ${RaceEvent.startFinish}${first == null ? '' : '; the first race starts at ${first.formattedStartTime}'}.',
      ),
      (
        'Where is the expo?',
        'At ${RaceEvent.expoVenue} on 19 and 20 November. Bring a photo ID to collect your bib.',
      ),
      (
        'Can I volunteer or bring my club, company or school?',
        'Yes. Each has its own sign-up and dashboard. Volunteers attend a briefing at ${RaceEvent.briefingVenue}.',
      ),
    ];
    return StatusCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final item in items)
            ExpansionTile(
              shape: const Border(),
              title: Text(
                item.$1,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              children: [Text(item.$2)],
            ),
        ],
      ),
    );
  }
}

/// The home screen's sections, top to bottom. Holds no data of its own.
class HomeContent extends StatelessWidget {
  final List<RaceCategory> races;
  final String? greeting;

  /// A person with a role sees their dashboard first and is not asked to sign up.
  final bool hasRole;
  final VoidCallback onMain;
  final VoidCallback onExplore;
  final ValueChanged<RaceCategory> onRace;

  /// Shortcut chips under the hero (results, media, stays, training).
  final List<(IconData, String, VoidCallback)> quickLinks;
  const HomeContent({
    super.key,
    required this.races,
    this.greeting,
    required this.hasRole,
    required this.onMain,
    required this.onExplore,
    required this.onRace,
    this.quickLinks = const [],
  });

  static const _quickAssets = {
    'Feed': 'assets/images/icon_3d_feed.jpg',
    'Connect': 'assets/images/icon_3d_connect.jpg',
    'Training': 'assets/images/icon_3d_training.jpg',
    'Results': 'assets/images/icon_3d_results.jpg',
    'Media': 'assets/images/icon_3d_media.jpg',
    'Stays': 'assets/images/icon_3d_stays.jpg',
  };

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      HomeHero(
        greeting: greeting,
        actionLabel: hasRole ? 'Open my dashboard' : 'Register now',
        onAction: onMain,
        onExplore: onExplore,
        races: races,
      ),
      if (quickLinks.isNotEmpty) ...[
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (_, box) {
            final cols = box.maxWidth >= 520 ? 4 : 3;
            final gap = 10.0;
            final tileW = (box.maxWidth - (gap * (cols - 1))) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (icon, label, onTap) in quickLinks)
                  SizedBox(
                    width: tileW,
                    child: Material(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: onTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppTheme.borderLight),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppTheme.isDark
                                        ? Colors.white.withValues(alpha: 0.12)
                                        : AppTheme.borderLight.withValues(
                                            alpha: 0.7,
                                          ),
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: _quickAssets[label] != null
                                    ? Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Image.asset(
                                          _quickAssets[label]!,
                                          fit: BoxFit.contain,
                                          cacheWidth: 180,
                                          excludeFromSemantics: true,
                                          errorBuilder: (_, _, _) => Icon(
                                            icon,
                                            size: 24,
                                            color: AppTheme.crimsonPrimary,
                                          ),
                                        ),
                                      )
                                    : Icon(
                                        icon,
                                        size: 24,
                                        color: AppTheme.crimsonPrimary,
                                      ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.obsidianHeadings,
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
      ],
      const SizedBox(height: 32),
      const SectionHeader(title: 'Choose your race'),
      if (races.isEmpty)
        const EmptyState(
          icon: Icons.flag_outlined,
          title: 'No races are open yet',
          message: 'Race categories will be announced soon.',
        ),
      for (final r in races) RaceCard(race: r, onTap: () => onRace(r)),
      if (!hasRole) ...[
        const SizedBox(height: 20),
        const SectionHeader(
          title: 'Whoever you are, there is a place for you',
          subtitle:
              'Pick your role to sign up. Each one gets its own dashboard.',
        ),
        RolesGrid(onPick: onMain),
        const SizedBox(height: 20),
        const SectionHeader(title: 'From sign-up to start line'),
        const HowItWorksSection(),
      ],
      if (races.isNotEmpty) ...[
        const SizedBox(height: 32),
        const SectionHeader(
          title: 'Plan your race',
          subtitle: 'Pick a distance and your pace to see your splits and finish time.',
        ),
        RacePlanner(races: races, onRegister: hasRole ? null : onRace),
      ],
      const SizedBox(height: 32),
      const SectionHeader(title: 'Three days in Rajgir'),
      RaceWeekendSection(races: races),
      const SizedBox(height: 32),
      const SectionHeader(title: 'Why Rajgir'),
      WhyRajgirCard(onExplore: onExplore),
      const SizedBox(height: 32),
      const SectionHeader(title: 'Good to know'),
      FaqSection(races: races),
      const SizedBox(height: 32),
      RaceExtras(canRegister: !hasRole),
      const SizedBox(height: 16),
    ],
  );
}
