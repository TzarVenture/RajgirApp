import 'race_entry_rules.dart';
import 'runner_hub_helpers.dart';
import 'runner_model.dart';

/// What is printed on a finisher or participation certificate (website CertificateModal).
class CertificateData {
  final String heading;
  final String recipient;

  /// 'successfully completed the' or 'took part in the'.
  final String action;
  final String race;
  final List<({String label, String value})> highlights;
  final String id;
  final String issuedOn;

  const CertificateData({
    required this.heading,
    required this.recipient,
    required this.action,
    required this.race,
    this.highlights = const [],
    required this.id,
    required this.issuedOn,
  });

  static const raceDay = '21 Nov 2027';
  static const signatory = 'Race Director, Rajgir Marathon';

  String get place =>
      'at the ${RunnerEventInfo.eventName}, Rajgir, Nalanda, Bihar, on $raceDay.';

  /// Null while the certificate is still locked (see [CertificateInfo.lockedReason]).
  static CertificateData? forRunner(
    RunnerRegistration reg,
    RunnerCategoryOps ops,
  ) {
    if (!CertificateInfo.evaluate(reg, ops).available) return null;
    final race = '${reg.distance} ${reg.raceTitle}'.trim();
    if (!ops.isTimed) {
      return CertificateData(
        heading: 'Certificate of Participation',
        recipient: reg.fullName,
        action: 'took part in the',
        race: race,
        id: reg.registrationNumber,
        issuedOn: raceDay,
      );
    }
    final res = reg.result!;
    final bib = reg.bibNumber ?? '';
    return CertificateData(
      heading: 'Certificate of Achievement',
      recipient: reg.fullName,
      action: 'successfully completed the',
      race: race,
      highlights: [
        (label: 'Net time', value: ops.formatDuration(res.netTimeSeconds)),
        (
          label: 'Pace',
          value: res.netTimeSeconds == null
              ? '-'
              : RunnerCategoryOps.pace(res.netTimeSeconds!, ops.distanceKm),
        ),
        (label: 'Overall', value: rankLabel(res.overallRank)),
        (label: ops.ageGroupFor(reg), value: rankLabel(res.categoryRank)),
      ],
      id: bib.isEmpty
          ? reg.registrationNumber
          : '${reg.registrationNumber} / BIB $bib',
      issuedOn: istDay(res.publishedAt) ?? raceDay,
    );
  }

  /// For a published result (GET /content/results/runner/:id); null for a non-finisher.
  static CertificateData? forPublicResult(Map<String, dynamic> r) {
    if ('${r['status'] ?? 'FINISHED'}' != 'FINISHED') return null;
    final time = r['netTime'] ?? r['gunTime'];
    final id = '${r['id'] ?? ''}';
    final short = (id.length > 8 ? id.substring(0, 8) : id).toUpperCase();
    final bib = '${r['bib'] ?? ''}';
    return CertificateData(
      heading: 'Certificate of Achievement',
      recipient: '${r['name'] ?? ''}',
      action: 'successfully completed the',
      race: '${r['distance'] ?? ''} ${r['raceTitle'] ?? ''}'.trim(),
      highlights: [
        (label: 'Net time', value: '${time ?? '-'}'),
        (label: 'Overall', value: rankLabel(r['overallRank'])),
        (
          label: '${r['ageCategory'] ?? 'Age group'}',
          value: rankLabel(r['categoryRank']),
        ),
      ],
      id: bib.isEmpty ? short : 'BIB $bib / $short',
      issuedOn: raceDay,
    );
  }
}

/// '#12', or '-' when the runner has no rank.
String rankLabel(Object? rank) =>
    rank is num && rank > 0 ? '#${rank.toInt()}' : '-';

/// Plain words for a result status.
String resultStatusLabel(String? status) => switch (status) {
  'FINISHED' => 'Finished',
  'DNF' => 'Did not finish',
  'DNS' => 'Did not start',
  'DSQ' => 'Disqualified',
  _ => status ?? '',
};
