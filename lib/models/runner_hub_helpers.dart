import 'package:flutter/material.dart';

import 'runner_model.dart';

/// Shared event constants & derived race-day helpers matching the web production dashboard
/// (frontend/src/lib/event.ts, raceCategory.ts, training.ts).
class RunnerEventInfo {
  // Event facts staff can change in the admin console (GET content/event). These are the
  // defaults until [apply] runs; a missing value keeps its default, as on the website.
  static String eventName = 'Rajgir Marathon 2027';
  static String raceDateIso = '2027-11-21';
  static String raceDateDisplay = 'Sunday, 21 Nov 2027';
  static const String startFinishVenue = 'Vishwa Shanti Stupa, Ratnagiri Hills';
  static String expoVenue = 'Kund Ground, Rajgir';
  static List<({String date, String label, String hours})> expoDays = [
    (
      date: '2027-11-19',
      label: 'Fri, 19 Nov 2027',
      hours: '10:00 AM – 8:00 PM',
    ),
    (
      date: '2027-11-20',
      label: 'Sat, 20 Nov 2027',
      hours: '10:00 AM – 6:00 PM',
    ),
  ];
  static const String helpEmail = 'rajgirmarathon@gmail.com';
  static const String organizerLegalName =
      'Rajgir Marathon Organizing Committee';
  static const String organizerAddress = 'Rajgir, Nalanda, Bihar';
  static const String organizerState = 'Bihar';
  static const int gstRatePercent = 18;

  /// Race day as a date (local midnight).
  static DateTime get raceDay =>
      DateTime.tryParse(raceDateIso) ?? DateTime(2027, 11, 21);

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _long(DateTime d) =>
      '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';
  static String _short(DateTime d) =>
      '${_weekdays[d.weekday - 1].substring(0, 3)}, ${d.day} ${_months[d.month - 1]} ${d.year}';

  /// Takes the published event facts (GET content/event).
  static void apply(Map<String, dynamic> json) {
    final name = json['name'] as String?;
    if (name != null && name.trim().isNotEmpty) eventName = name.trim();
    final race = DateTime.tryParse('${json['raceDate'] ?? ''}');
    if (race != null) {
      raceDateIso = json['raceDate'] as String;
      raceDateDisplay = _long(race);
    }
    final expo = (json['expo'] as Map?)?.cast<String, dynamic>();
    final venue = expo?['venue'] as String?;
    if (venue != null && venue.trim().isNotEmpty) expoVenue = venue.trim();
    final days = expo?['days'];
    if (days is List) {
      expoDays = [
        for (var i = 0; i < expoDays.length; i++)
          () {
            final d = i < days.length
                ? (days[i] as Map?)?.cast<String, dynamic>()
                : null;
            final date = DateTime.tryParse('${d?['date'] ?? ''}');
            final hours = (d?['hours'] as String?)?.trim();
            return (
              date: date != null ? d!['date'] as String : expoDays[i].date,
              label: date != null ? _short(date) : expoDays[i].label,
              hours: hours != null && hours.isNotEmpty
                  ? hours
                  : expoDays[i].hours,
            );
          }(),
      ];
    }
  }
}

class CheckpointSpec {
  final String label;
  final double km;
  const CheckpointSpec({required this.label, required this.km});
}

class RunnerCategoryOps {
  final String distance;
  final String startTime;
  final int cutoffMinutes;
  final bool isTimed;
  final double distanceKm;
  final Color bibColor;
  final Color bibInk;
  final List<CheckpointSpec> checkpoints;
  final int planWeeks;
  final int peakWeeklyKm;
  final int peakLongRunKm;

  const RunnerCategoryOps({
    required this.distance,
    required this.startTime,
    required this.cutoffMinutes,
    required this.isTimed,
    required this.distanceKm,
    required this.bibColor,
    required this.bibInk,
    required this.checkpoints,
    required this.planWeeks,
    required this.peakWeeklyKm,
    required this.peakLongRunKm,
  });

  factory RunnerCategoryOps.fromRegistration(RunnerRegistration reg) {
    final cat = reg.raceCategory;
    final distance = cat?.distance.isNotEmpty == true
        ? cat!.distance
        : reg.distance;
    final startTime = cat?.startTime ?? _defaultStartTime(distance);
    final cutoffMinutes = cat?.cutoffMinutes ?? _defaultCutoff(distance);
    final isTimed = cat?.isTimed ?? _defaultTimed(distance);
    final km = parseDistanceKm(distance);
    final colors = _bibColorsFor(distance);
    final load = _trainingLoadFor(distance, km);

    return RunnerCategoryOps(
      distance: distance,
      startTime: startTime,
      cutoffMinutes: cutoffMinutes,
      isTimed: isTimed,
      distanceKm: km,
      bibColor: colors.$1,
      bibInk: colors.$2,
      checkpoints: _checkpointsFor(km, isTimed),
      planWeeks: load.$1,
      peakWeeklyKm: load.$2,
      peakLongRunKm: load.$3,
    );
  }

  static double parseDistanceKm(String distance) {
    final clean = RegExp(r'[\d.]+')
        .firstMatch(distance.replaceAll(',', '.'))
        ?.group(0);
    final km = double.tryParse(clean ?? '') ?? 0;
    if (km <= 0) return 0;
    if ((km - 42.2).abs() < 0.06) return 42.195;
    if ((km - 21.1).abs() < 0.06) return 21.0975;
    return km;
  }

  static String _defaultStartTime(String distance) {
    final km = parseDistanceKm(distance);
    if (km >= 40) return '05:30';
    if (km >= 20) return '06:00';
    if (km >= 9) return '06:30';
    return '07:00';
  }

  static int _defaultCutoff(String distance) {
    final km = parseDistanceKm(distance);
    if (km >= 40) return 360;
    if (km >= 20) return 210;
    if (km >= 9) return 105;
    return 60;
  }

  static bool _defaultTimed(String distance) => parseDistanceKm(distance) >= 9;

  static (Color, Color) _bibColorsFor(String distance) {
    final km = parseDistanceKm(distance);
    if ((km - 42.2).abs() < 0.5) return (const Color(0xFFE31B23), Colors.white);
    if ((km - 21.1).abs() < 0.5) return (const Color(0xFF1D4ED8), Colors.white);
    if ((km - 10).abs() < 0.5) return (const Color(0xFF15803D), Colors.white);
    if ((km - 5).abs() < 0.5) {
      return (const Color(0xFFF5A623), const Color(0xFF16161A));
    }
    if (km <= 3.5) return (const Color(0xFF7C3AED), Colors.white);
    return (const Color(0xFF0F766E), Colors.white);
  }

  static List<CheckpointSpec> checkpointsFor(RaceCategory race) =>
      _checkpointsFor(parseDistanceKm(race.distance), race.isTimed);

  static List<CheckpointSpec> _checkpointsFor(double km, bool timed) {
    if (!timed || km <= 0) return const [];
    final list = <CheckpointSpec>[];
    for (var k = 5.0; k < km - 1.5; k += 5.0) {
      if (km > 25 && k == 20) {
        list.add(const CheckpointSpec(label: 'Half', km: 21.0975));
      } else {
        list.add(CheckpointSpec(label: '${k.toInt()}K', km: k));
      }
    }
    list.add(CheckpointSpec(label: 'Finish', km: km));
    return list;
  }

  static (int, int, int) _trainingLoadFor(String distance, double km) {
    if ((km - 42.2).abs() < 0.5) return (16, 60, 32);
    if ((km - 21.1).abs() < 0.5) return (12, 40, 18);
    if ((km - 10).abs() < 0.5) return (8, 30, 12);
    if ((km - 5).abs() < 0.5) return (6, 20, 7);
    if (km <= 3.5) return (4, 12, 4);
    final planWeeks = km >= 30
        ? 16
        : km >= 15
        ? 12
        : km >= 8
        ? 8
        : km >= 4
        ? 6
        : 4;
    final peakWeekly = (km * 1.45 + 2).round().clamp(12, 70);
    final peakLong = (km * 0.78).round().clamp(4, 32);
    return (planWeeks, peakWeekly, peakLong);
  }

  String get formattedStartTime => formatClock(startTime);

  String get formattedCutoff {
    if (cutoffMinutes < 60) return '$cutoffMinutes min';
    final h = cutoffMinutes ~/ 60;
    final m = cutoffMinutes % 60;
    return m == 0 ? '$h h' : '$h h $m m';
  }

  String get courseClosesClock {
    final parts = startTime.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '6') ?? 6;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    final total = h * 60 + m + cutoffMinutes;
    final endH = (total ~/ 60) % 24;
    final endM = total % 60;
    return formatClock(
      '${endH.toString().padLeft(2, '0')}:${endM.toString().padLeft(2, '0')}',
    );
  }

  DateTime get gunStartDateTimeIst {
    final parts = startTime.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '6') ?? 6;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return DateTime.utc(
      2027,
      11,
      21,
      h,
      m,
    ).subtract(const Duration(hours: 5, minutes: 30));
  }

  bool get isRaceOver => DateTime.now().toUtc().isAfter(
    gunStartDateTimeIst.add(Duration(minutes: cutoffMinutes)),
  );

  static String formatClock(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 6;
    final m = int.tryParse(parts[1]) ?? 0;
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$h12:${m.toString().padLeft(2, '0')} $suffix';
  }

  String ageGroupFor(RunnerRegistration reg) {
    if (reg.result?.ageCategory != null &&
        reg.result!.ageCategory!.isNotEmpty) {
      return reg.result!.ageCategory!;
    }
    if (!isTimed) return 'Open (non-competitive)';
    final prefix = reg.gender == 'Female'
        ? 'Women'
        : reg.gender == 'Male'
        ? 'Men'
        : 'Open';
    final age = reg.ageOnRaceDay;
    final band = age < 18
        ? 'Junior U18'
        : age < 35
        ? 'Open 18-34'
        : age < 45
        ? 'Veterans 35-44'
        : age < 55
        ? 'Veterans 45-54'
        : age < 65
        ? 'Seniors 55-64'
        : 'Seniors 65+';
    return '$prefix $band';
  }

  int? targetFinishSeconds(String? hhmm) {
    if (!isTimed || hhmm == null || hhmm.trim().isEmpty) return null;
    final parts = hhmm.trim().split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null)) return null;
    if (parts.length == 2) return parts[0]! * 3600 + parts[1]! * 60;
    if (parts.length == 3) return parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
    return null;
  }

  String formatDuration(int? seconds) {
    if (seconds == null || seconds <= 0) return '-';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// '5:32 /km', or '-' when there is nothing to divide.
  static String pace(int seconds, double km) {
    if (km <= 0 || seconds <= 0) return '-';
    final perKm = (seconds / km).round();
    return '${perKm ~/ 60}:${(perKm % 60).toString().padLeft(2, '0')} /km';
  }

  String targetPaceLabel(int seconds) {
    if (distanceKm <= 0 || seconds <= 0) return '';
    final secPerKm = (seconds / distanceKm).round();
    final min = secPerKm ~/ 60;
    final sec = secPerKm % 60;
    return '$min:${sec.toString().padLeft(2, '0')} /km';
  }
}

class TrainingWeek {
  final int week;
  final DateTime weekStart;
  final String phase;
  final int weeklyKm;
  final int longRunKm;
  final String focus;

  const TrainingWeek({
    required this.week,
    required this.weekStart,
    required this.phase,
    required this.weeklyKm,
    required this.longRunKm,
    required this.focus,
  });
}

class TrainingPlanSummary {
  final List<TrainingWeek> weeks;
  final int totalWeeks;
  final int currentWeek;
  final int daysToRace;
  final int weeksUntilStart;

  const TrainingPlanSummary({
    required this.weeks,
    required this.totalWeeks,
    required this.currentWeek,
    required this.daysToRace,
    required this.weeksUntilStart,
  });

  static const Map<String, String> _focusCopy = {
    'Base': 'Easy conversational runs; build the habit and aerobic base.',
    'Build': 'Add one tempo or interval session a week; extend the long run gradually.',
    'Peak': 'Longest runs of the plan; practise race-day nutrition and kit.',
    'Taper': 'Cut volume, keep a little speed; prioritise sleep and recovery.',
    'Race week': 'Short easy runs only; collect your kit at the expo and rest.',
  };

  factory TrainingPlanSummary.build(RunnerCategoryOps ops, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final n = ops.planWeeks;
    final raceDay = RunnerEventInfo.raceDay;
    final planStart = raceDay.subtract(Duration(days: n * 7 - 1));
    final buildWeeks = (n - 3) < 1 ? 1 : n - 3;

    final weeks = <TrainingWeek>[];
    for (var w = 1; w <= n; w++) {
      late String phase;
      late double factor;
      if (w == n) {
        phase = 'Race week';
        factor = 0.4;
      } else if (w == n - 1) {
        phase = 'Taper';
        factor = 0.6;
      } else if (w == n - 2) {
        phase = 'Peak';
        factor = 1.0;
      } else {
        final progress = buildWeeks <= 1 ? 1.0 : (w - 1) / (buildWeeks - 1);
        phase = progress < 0.4 ? 'Base' : 'Build';
        factor = 0.5 + 0.45 * progress;
        if (w % 4 == 0) factor *= 0.8;
      }
      final weekStart = planStart.add(Duration(days: (w - 1) * 7));
      final longKm = w == n
          ? ops.distanceKm.round().clamp(2, 50)
          : (ops.peakLongRunKm * factor).round().clamp(2, 42);
      weeks.add(
        TrainingWeek(
          week: w,
          weekStart: weekStart,
          phase: phase,
          weeklyKm: (ops.peakWeeklyKm * factor).round(),
          longRunKm: longKm,
          focus: _focusCopy[phase] ?? '',
        ),
      );
    }

    final elapsedDays = current.difference(planStart).inDays;
    final currentWeek = elapsedDays < 0
        ? 0
        : ((elapsedDays ~/ 7) + 1).clamp(1, n + 1);
    final daysToRace = raceDay.difference(current).inDays;
    final weeksUntilStart = elapsedDays < 0 ? ((-elapsedDays) / 7).ceil() : 0;

    return TrainingPlanSummary(
      weeks: weeks,
      totalWeeks: n,
      currentWeek: currentWeek,
      daysToRace: daysToRace,
      weeksUntilStart: weeksUntilStart,
    );
  }
}

class GstBreakdown {
  static const note =
      "Prices include GST at 18%. An official GST tax invoice will be issued once the organizer's GSTIN is updated on the portal.";

  /// To the paisa, as printed on the receipt.
  final double taxable;
  final List<({String label, double amount})> lines;

  final int taxableAmount;
  final int cgst;
  final int sgst;
  final int igst;
  final int totalGst;
  final bool isIntraState;

  const GstBreakdown({
    required this.taxable,
    required this.lines,
    required this.taxableAmount,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.totalGst,
    required this.isIntraState,
  });

  factory GstBreakdown.compute(int netAmount, String state) {
    final taxable = (netAmount / 1.18).round();
    final totalGst = netAmount - taxable;
    final sameState =
        state.trim().toLowerCase() ==
        RunnerEventInfo.organizerState.toLowerCase();
    double round2(double n) => (n * 100).round() / 100;
    const rate = RunnerEventInfo.gstRatePercent;
    final exact = round2(netAmount / (1 + rate / 100));
    final tax = round2(netAmount - exact);
    if (sameState) {
      final cgst = totalGst ~/ 2;
      final sgst = totalGst - cgst;
      final half = round2(tax / 2);
      return GstBreakdown(
        taxable: exact,
        lines: [
          (label: 'CGST @ ${rate ~/ 2}%', amount: half),
          (label: 'SGST @ ${rate ~/ 2}%', amount: round2(tax - half)),
        ],
        taxableAmount: taxable,
        cgst: cgst,
        sgst: sgst,
        igst: 0,
        totalGst: totalGst,
        isIntraState: true,
      );
    }
    return GstBreakdown(
      taxable: exact,
      lines: [(label: 'IGST @ $rate%', amount: tax)],
      taxableAmount: taxable,
      cgst: 0,
      sgst: 0,
      igst: totalGst,
      totalGst: totalGst,
      isIntraState: false,
    );
  }
}

class CertificateInfo {
  final bool available;
  final String title;
  final String lockedReason;
  final String? finishTimeFormatted;
  final String? ageGroup;

  const CertificateInfo({
    required this.available,
    required this.title,
    required this.lockedReason,
    this.finishTimeFormatted,
    this.ageGroup,
  });

  factory CertificateInfo.evaluate(
    RunnerRegistration reg,
    RunnerCategoryOps ops,
  ) {
    final isTimed = ops.isTimed;
    final title = isTimed
        ? 'Official Finisher Certificate'
        : 'Participation Certificate';
    final isPaid = reg.paymentStatus == 'CONFIRMED';

    if (!isPaid) {
      return CertificateInfo(
        available: false,
        title: title,
        lockedReason: 'Complete your registration payment first.',
      );
    }

    if (isTimed) {
      final res = reg.result;
      if (res == null) {
        return CertificateInfo(
          available: false,
          title: title,
          lockedReason: 'Your finisher certificate unlocks once official chip-timed results are published after race day (21 Nov 2027).',
        );
      }
      if (res.status != 'FINISHED') {
        return CertificateInfo(
          available: false,
          title: title,
          lockedReason: 'A finisher certificate is issued only for official finishes. Contact the help desk if you believe your result is wrong.',
        );
      }
      return CertificateInfo(
        available: true,
        title: title,
        lockedReason: '',
        finishTimeFormatted: res.formatSeconds(res.netTimeSeconds),
        ageGroup: ops.ageGroupFor(reg),
      );
    }

    // Non-timed fun run: unlocks after race day if kit was collected
    if (ops.isRaceOver && reg.kitCollectedAt != null) {
      return CertificateInfo(
        available: true,
        title: title,
        lockedReason: '',
        ageGroup: ops.ageGroupFor(reg),
      );
    }
    return CertificateInfo(
      available: false,
      title: title,
      lockedReason: 'Your participation certificate unlocks after race day (21 Nov 2027) for runners who collected their race kit.',
    );
  }
}
