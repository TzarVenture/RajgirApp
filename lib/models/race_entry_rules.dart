import 'package:intl/intl.dart';

import 'runner_hub_helpers.dart';
import 'runner_model.dart';

/// Rules for entering a race, the same as on the website (raceCategory.ts, event.ts and
/// LateAppealModal.tsx). The server has the final say.

typedef Appeal = Map<String, dynamic>;

extension RaceEntryState on RaceCategory {
  bool get isBookable => unavailableLabel == null;

  /// Why the race cannot be booked right now; null when it can.
  String? get unavailableLabel {
    if (isNotYetOpen) {
      final day = istDay(registrationOpensAt);
      return day == null ? 'Not open yet' : 'Opens $day';
    }
    if (isClosed) return 'Registration closed';
    if (isSoldOut) return 'Sold out';
    return null;
  }

  /// "Only 12 left" once a race is nearly full (5 % of its places, at least 25).
  String? get fewPlacesLabel {
    final left = spotsLeft;
    if (left == null || left <= 0) return null;
    final limit = (capacity * 0.05).round();
    return left <= (limit > 25 ? limit : 25) ? 'Only $left left' : null;
  }

  String get cutoffLabel => cutoffText(cutoffMinutes);

  /// Late entry can only be asked for when places are left.
  bool canAppeal(int? age) =>
      !isBookable &&
      !isSoldOut &&
      (id ?? '').isNotEmpty &&
      (age == null || age >= minAge);
}

/// '1 Jan 2027' in India time.
String? istDay(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return null;
  return DateFormat('d MMM yyyy')
      .format(d.toUtc().add(const Duration(hours: 5, minutes: 30)));
}

String cutoffText(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

/// Whole years on race day; null when the date of birth is missing.
int? ageOnRaceDay(String? dateOfBirth) {
  final dob = DateTime.tryParse(
    (dateOfBirth ?? '').length >= 10 ? dateOfBirth!.substring(0, 10) : '',
  );
  if (dob == null) return null;
  final race = DateTime.parse(RunnerEventInfo.raceDateIso);
  var age = race.year - dob.year;
  if (race.month < dob.month ||
      (race.month == dob.month && race.day < dob.day)) {
    age--;
  }
  return age;
}

/// Checks the optional expected finish time (H:MM). Returns the message to show, or null when it is
/// fine. [checkRecord] also turns down times faster than the course record pace.
String? finishTimeError(
  String text,
  RaceCategory race, {
  bool checkRecord = false,
}) {
  final value = text.trim();
  if (value.isEmpty || !race.isTimed) return null;
  final m = RegExp(r'^(\d{1,2}):([0-5]\d)$').firstMatch(value);
  if (m == null) return 'Use H:MM, for example 2:05.';
  final minutes = int.parse(m[1]!) * 60 + int.parse(m[2]!);
  if (race.cutoffMinutes > 0 && minutes > race.cutoffMinutes) {
    return 'That is beyond the ${race.cutoffLabel} cut-off.';
  }
  if (checkRecord &&
      minutes < RunnerCategoryOps.parseDistanceKm(race.distance) * 2.5) {
    return 'That is faster than the course record pace. Please check.';
  }
  return null;
}

/// The latest late-entry appeal for this race (the server sends the newest first).
Appeal? appealFor(List<Appeal> appeals, RaceCategory race) {
  if ((race.id ?? '').isEmpty) return null;
  for (final a in appeals) {
    final category = a['category'];
    final id = a['categoryId'] ?? (category is Map ? category['id'] : null);
    if (id == race.id) return a;
  }
  return null;
}

/// True while the runner holds an approved late-entry pass that has not run out.
bool appealApproved(Appeal? appeal) {
  if (appeal == null || appeal['status'] != 'APPROVED') return false;
  final until = DateTime.tryParse('${appeal['expiresAt'] ?? ''}');
  return until != null && until.isAfter(DateTime.now());
}

/// What to say about an earlier appeal that no longer helps; null when there is none.
String? previousAppealNote(Appeal? appeal) => switch (appeal?['status']) {
  'REJECTED' => 'Previous appeal declined',
  'USED' => 'Your earlier late-entry pass has been used',
  'APPROVED' when !appealApproved(appeal) =>
    'Your earlier approval has expired',
  _ => null,
};
