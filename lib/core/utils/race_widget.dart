import 'dart:io' show Platform;

import 'package:home_widget/home_widget.dart';

import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';

/// Keeps the Android home-screen countdown (RaceCountdownWidget.kt) in step with the runner's entry.
/// The widget works out the days itself; the app only sends race, bib and gun time.
Future<void> updateRaceWidget(RunnerRegistration reg) async {
  if (!Platform.isAndroid) return;
  try {
    final ops = RunnerCategoryOps.fromRegistration(reg);
    await HomeWidget.saveWidgetData<String>(
      'race_distance',
      '${reg.distance} · ${reg.raceTitle}',
    );
    await HomeWidget.saveWidgetData<String>('race_bib', reg.bibNumber ?? '');
    await HomeWidget.saveWidgetData<String>(
      'race_start',
      'Gun ${ops.formattedStartTime}',
    );
    await HomeWidget.updateWidget(
      qualifiedAndroidName:
          'com.rajgirmarathon.rajgir_marathon.RaceCountdownWidget',
    );
  } catch (_) {
    // No widget support on this device or in tests: nothing to update.
  }
}

/// Empties the home-screen widget when the runner signs out, so the next person never sees their bib.
Future<void> clearRaceWidget() async {
  if (!Platform.isAndroid) return;
  try {
    for (final key in ['race_distance', 'race_bib', 'race_start']) {
      await HomeWidget.saveWidgetData<String>(key, null);
    }
    await HomeWidget.updateWidget(
      qualifiedAndroidName:
          'com.rajgirmarathon.rajgir_marathon.RaceCountdownWidget',
    );
  } catch (_) {}
}
