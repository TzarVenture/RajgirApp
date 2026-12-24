import 'package:intl/intl.dart';

import 'volunteer_model.dart';

/// Shift times, hours and certificate rules of the volunteer dashboard
/// (website: frontend/src/lib/volunteerDashboard.ts). Times are shown in India time.

const incidentTypeLabels = {
  'MEDICAL': 'Medical',
  'HYDRATION': 'Hydration / supplies',
  'COURSE_HAZARD': 'Course hazard',
  'CROWD': 'Crowd / spectators',
  'SECURITY': 'Security',
  'LOST_PERSON': 'Lost person / property',
  'OTHER': 'Other',
};

const incidentSeverityLabels = {
  'LOW': 'Low: note for the record',
  'MEDIUM': 'Medium: needs attention',
  'HIGH': 'High: needs help soon',
  'CRITICAL': 'Critical: needs help now',
};

const sosTypeLabels = {
  'MEDICAL': 'Medical',
  'SECURITY': 'Security',
  'LOST_PERSON': 'Lost child / person',
  'COURSE_HAZARD': 'Course hazard',
};

/// Bib numbers the server accepts.
final bibPattern = RegExp(r'^[A-Z0-9-]{1,16}$', caseSensitive: false);

/// End of race day and of the volunteer briefing (20 Nov 2027, 3 PM, three hours), in UTC.
final _raceOver = DateTime.utc(2027, 11, 21, 18, 30);
final _briefingOver = DateTime.utc(2027, 11, 20, 12, 30);

const briefingLine = '20 Nov 2027, 3:00 PM, Rajgir Sports Complex';

bool briefingPassed([DateTime? now]) =>
    (now ?? DateTime.now()).isAfter(_briefingOver);

DateTime? toIndiaTime(String? iso) =>
    DateTime.tryParse(iso ?? '')
        ?.toUtc()
        .add(const Duration(hours: 5, minutes: 30));

String _format(String pattern, String? iso) {
  final d = toIndiaTime(iso);
  return d == null ? '' : DateFormat(pattern).format(d);
}

String indiaTime(String? iso) => _format('h:mm a', iso);
String indiaDay(String? iso) => _format('EEE, d MMM', iso);
String indiaDateTime(String? iso) => _format('d MMM, h:mm a', iso);

/// "Shift Sun, 21 Nov, 3:00 AM - 12:00 PM", or null until the coordinator sets it.
String? shiftLabel(ApiVolunteer v) {
  if (toIndiaTime(v.shiftStart) == null) return null;
  final end = indiaTime(v.shiftEnd);
  return 'Shift ${indiaDay(v.shiftStart)}, ${indiaTime(v.shiftStart)}${end.isEmpty ? '' : ' - $end'}';
}

/// Shifts that were checked in and out. Only these count towards hours and the certificate.
List<ApiAttendance> completedShifts(List<ApiAttendance> all) => [
  for (final a in all)
    if (a.checkOutAt != null) a,
];

/// Time on duty. Shifts still open count up to [until], or not at all without it.
Duration timeServed(List<ApiAttendance> all, {DateTime? until}) => all.fold(
  Duration.zero,
  (sum, a) {
    final start = DateTime.tryParse(a.checkInAt);
    final end = a.checkOutAt == null ? until : DateTime.tryParse(a.checkOutAt!);
    if (start == null || end == null || end.isBefore(start)) return sum;
    return sum + end.difference(start);
  },
);

double hoursServed(List<ApiAttendance> all) => timeServed(all).inMinutes / 60;

/// 1:02:05
String formatDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

/// The certificate unlocks after race day, once one shift was checked in and out.
bool certificateReady(List<ApiAttendance> all, [DateTime? now]) =>
    !(now ?? DateTime.now()).isBefore(_raceOver) &&
    completedShifts(all).isNotEmpty;
