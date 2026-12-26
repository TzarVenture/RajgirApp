import 'runner_hub_helpers.dart';
import 'runner_model.dart';

enum RunnerStageKey { pay, medical, kit, result, awaitingResult, ready }

/// The one thing the runner overview puts first (website runnerStage.ts). First match wins.
class RunnerStage {
  final RunnerStageKey key;
  final String title;
  final String text;
  final String action;

  const RunnerStage(this.key, this.title, this.text, this.action);

  static bool medicalConfirmed(RunnerRegistration r) =>
      (r.medicalUpdatedAt ?? '').isNotEmpty ||
      (r.bloodGroup.trim().isNotEmpty &&
          r.emergencyName.trim().isNotEmpty &&
          r.emergencyPhone.trim().isNotEmpty);

  factory RunnerStage.of(
    RunnerRegistration r,
    RunnerCategoryOps ops, {
    DateTime? now,
  }) {
    final at = (now ?? DateTime.now()).toUtc();
    final raceOver = at.isAfter(
      ops.gunStartDateTimeIst.add(Duration(minutes: ops.cutoffMinutes)),
    );
    // Two weeks before the expo opens (midnight in India on 19 November).
    final expoSoon = !at.isBefore(DateTime.utc(2027, 11, 4, 18, 30));

    if (r.paymentStatus != 'CONFIRMED') {
      return const RunnerStage(
        RunnerStageKey.pay,
        'Complete your payment',
        'Your place is confirmed once the payment goes through.',
        'Pay now',
      );
    }
    if (!medicalConfirmed(r) && !raceOver) {
      return const RunnerStage(
        RunnerStageKey.medical,
        'Confirm your medical details',
        'The medical team relies on your blood group and emergency contact. Check them and save once.',
        'Review details',
      );
    }
    if ((r.kitCollectedAt ?? '').isEmpty && expoSoon && !raceOver) {
      return RunnerStage(
        RunnerStageKey.kit,
        'Collect your race kit',
        'Pick up at ${RunnerEventInfo.expoVenue} on ${RunnerEventInfo.expoDays[0].label} or ${RunnerEventInfo.expoDays[1].label}. There is no pickup on race morning.',
        'See pickup details',
      );
    }
    if (r.result != null) {
      return const RunnerStage(
        RunnerStageKey.result,
        'Your result is in',
        'Your official time and splits are published.',
        'View splits',
      );
    }
    if (raceOver) {
      return const RunnerStage(
        RunnerStageKey.awaitingResult,
        'Results are being published',
        'Your time and splits appear here as soon as the timing team publishes them.',
        'See splits',
      );
    }
    return RunnerStage(
      RunnerStageKey.ready,
      'You are all set',
      'Gun time ${ops.formattedStartTime}, ${RunnerEventInfo.raceDateDisplay}.',
      'See training plan',
    );
  }
}
