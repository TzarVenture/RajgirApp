import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/utils/notification_link.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/journeys.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../tourism/tourism_marketplace_screen.dart';

void _open(BuildContext context, Journey j) =>
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => JourneyScreen(journey: j)));

/// The guides of the website's "How it works" page: one for each kind of visitor.
class HowItWorksScreen extends StatelessWidget {
  const HowItWorksScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AuthProvider(),
    builder: (context, _) {
      final role = AuthProvider().currentUser?.role;
      final mine = kJourneys
          .where((j) => role != null && j.role == role)
          .firstOrNull;
      return Scaffold(
        appBar: AppBar(title: const Text('How it works')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Every step from your first visit to the finished event. Choose who you are.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (mine != null) ...[
              const SectionHeader(title: 'Your guide'),
              _JourneyCard(mine),
            ],
            for (final group in {for (final j in kJourneys) j.group}) ...[
              SectionHeader(title: group),
              for (final j in kJourneys)
                if (j.group == group && j != mine) _JourneyCard(j),
            ],
          ],
        ),
      );
    },
  );
}

class _JourneyCard extends StatelessWidget {
  final Journey journey;
  const _JourneyCard(this.journey);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        onTap: () => _open(context, journey),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(journey.title, style: text.titleMedium),
                  Text(journey.tagline, style: text.bodyMedium),
                  const SizedBox(height: 4),
                  Text('${journey.steps.length} steps', style: text.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppTheme.coolGrey),
          ],
        ),
      ),
    );
  }
}

/// One guide, with the steps this account has behind it ticked off.
class JourneyScreen extends StatelessWidget {
  final Journey journey;
  const JourneyScreen({super.key, required this.journey});

  VoidCallback? _start(BuildContext context) => switch (journey.id) {
    'runner' => () => RegistrationGuard.openRunnerRegistration(context),
    'volunteer' => () => RegistrationGuard.openVolunteerRegistration(context),
    'influencer' => () => RegistrationGuard.openInfluencerRegistration(context),
    'visitor' => () => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const TourismMarketplaceScreen())),
    // Press accreditation has no form yet.
    'media' => null,
    final track => () => RegistrationGuard.openGroupPartnerRegistration(
      context,
      initialTrack: track,
    ),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AuthProvider(),
    builder: (context, _) {
      final user = AuthProvider().currentUser;
      final done = journey.doneSteps(user);
      final mine = user?.role != null && user!.role == journey.role;
      // One account holds one role, so other registrations are not offered to it.
      final start = user?.role == null || journey.id == 'visitor'
          ? _start(context)
          : null;
      final text = Theme.of(context).textTheme;
      return Scaffold(
        appBar: AppBar(title: Text(journey.title)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(journey.headline, style: text.titleLarge),
            const SizedBox(height: 4),
            Text(journey.summary, style: text.bodyMedium),
            if (mine) ...[
              const SizedBox(height: 16),
              Text(
                '$done of ${journey.steps.length} steps done',
                style: text.bodySmall,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: done / journey.steps.length,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
            const SizedBox(height: 16),
            StatusCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  for (final (i, step) in journey.steps.indexed)
                    _step(
                      context,
                      i,
                      step,
                      done: i < done,
                      page:
                          mine &&
                              !step.planned &&
                              step.href.startsWith('/dashboard')
                          ? notificationTarget(step.href, null, user.role)
                          : null,
                    ),
                ],
              ),
            ),
            if (start != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(onPressed: start, child: Text(journey.startLabel)),
            ],
          ],
        ),
      );
    },
  );

  Widget _step(
    BuildContext context,
    int index,
    JourneyStep step, {
    required bool done,
    Widget? page,
  }) {
    final text = Theme.of(context).textTheme;
    return ListTile(
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: done ? AppTheme.successGreen : AppTheme.crimsonSoft,
        child: done
            ? const Icon(
                Icons.check_rounded,
                size: 16,
                color: Colors.white,
                semanticLabel: 'Done',
              )
            : Text(
                '${index + 1}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.crimsonPrimary,
                ),
              ),
      ),
      title: Text(step.title, style: text.titleSmall),
      subtitle: Text(
        step.planned && !done
            ? '${step.description}\nComing later'
            : step.description,
        style: text.bodySmall,
      ),
      trailing: page == null
          ? null
          : const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: page == null
          ? null
          : () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => page)),
    );
  }
}
