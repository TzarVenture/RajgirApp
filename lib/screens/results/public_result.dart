import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../models/certificate_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../media/media_screen.dart';
import '../runner/certificate_sheet.dart';

/// One runner in a leaderboard or in the search results.
class ResultRow extends StatelessWidget {
  final Map<String, dynamic> row;

  /// The rank that counts here: 'overallRank', 'genderRank' or 'categoryRank'.
  final String rankField;
  final bool showRace;
  const ResultRow(
    this.row, {
    super.key,
    this.rankField = 'overallRank',
    this.showRace = false,
  });

  @override
  Widget build(BuildContext context) {
    final finished = '${row['status'] ?? 'FINISHED'}' == 'FINISHED';
    final gender = switch (row['gender']) {
      'M' => 'Men',
      'F' => 'Women',
      _ => '',
    };
    final about = [
      if ('${row['bib'] ?? ''}'.isNotEmpty) 'Bib ${row['bib']}',
      if (showRace) '${row['distance'] ?? ''}',
      gender,
      '${row['ageCategory'] ?? ''}',
    ].where((s) => s.isNotEmpty).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: StatusCard(
        padding: const EdgeInsets.all(12),
        onTap: () => showPublicResult(context, '${row['id'] ?? ''}'),
        child: Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 36),
              child: Text(
                finished ? rankLabel(row[rankField]) : '-',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.crimsonPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${row['name'] ?? 'Runner'}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  if (about.isNotEmpty)
                    Text(
                      about,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                  if (!finished)
                    Text(
                      resultStatusLabel('${row['status']}'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.stupaGoldDark,
                      ),
                    ),
                ],
              ),
            ),
            if (finished) ...[
              const SizedBox(width: 8),
              Text(
                '${row['netTime'] ?? row['gunTime'] ?? '-'}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A runner's published result: times, ranks, splits, photos and certificate.
Future<void> showPublicResult(BuildContext context, String id) async {
  if (id.isEmpty) return;
  await showAppSheet<void>(
    context,
    title: 'Official result',
    builder: (_) => _PublicResult(id),
  );
}

class _PublicResult extends StatefulWidget {
  final String id;
  const _PublicResult(this.id);

  @override
  State<_PublicResult> createState() => _PublicResultState();
}

class _PublicResultState extends State<_PublicResult> {
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() =>
      ApiClient().getPublicResultEntry(widget.id);

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const SkeletonList(count: 3, height: 72);
      }
      final d = snap.data;
      if (snap.hasError || d == null || d.isEmpty) {
        return ErrorState(
          message: errorText(snap.error ?? '', 'Please try again in a moment.'),
          onRetry: () => setState(() => _future = _load()),
        );
      }
      return _details(context, d);
    },
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
      ],
    ),
  );

  Widget _details(BuildContext context, Map<String, dynamic> d) {
    final certificate = CertificateData.forPublicResult(d);
    final finished = '${d['status'] ?? 'FINISHED'}' == 'FINISHED';
    final bib = '${d['bib'] ?? ''}';
    final of = (d['finishers'] as num?)?.toInt() ?? 0;
    final overall = rankLabel(d['overallRank']);
    final splits = [
      for (final s in (d['splits'] as List?) ?? const [])
        (s as Map).cast<String, dynamic>(),
    ];
    final heading = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: AppTheme.obsidianHeadings,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${d['name'] ?? 'Runner'}', style: heading.copyWith(fontSize: 18)),
        Text(
          [
            '${d['distance'] ?? ''} ${d['raceTitle'] ?? ''}'.trim(),
            if (bib.isNotEmpty) 'Bib $bib',
          ].join(', '),
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 12),
        if (finished) ...[
          _row('Net (chip) time', '${d['netTime'] ?? '-'}'),
          _row('Gun time', '${d['gunTime'] ?? '-'}'),
          _row(
            'Overall',
            overall == '-' || of == 0 ? overall : '$overall of $of',
          ),
          _row(switch (d['gender']) {
            'M' => 'Men',
            'F' => 'Women',
            _ => 'Gender',
          }, rankLabel(d['genderRank'])),
          _row(
            '${d['ageCategory'] ?? 'Age group'}',
            rankLabel(d['categoryRank']),
          ),
        ] else ...[
          Text(resultStatusLabel('${d['status']}'), style: heading),
          const SizedBox(height: 4),
          Text(
            'This runner has no finishing time for this race. If you think this is wrong, contact the organisers through the help desk.',
            style: TextStyle(
              fontSize: 14,
              color: AppTheme.charcoalBody,
              height: 1.45,
            ),
          ),
        ],
        if (splits.isNotEmpty) ...[
          const Divider(height: 28),
          Text('Splits', style: heading),
          for (final (i, s) in splits.indexed)
            _row(
              [
                '${s['label'] ?? ''}'.isEmpty
                    ? 'Split ${i + 1}'
                    : '${s['label']}',
                if (s['distanceKm'] != null) '${s['distanceKm']} km',
              ].join(', '),
              '${s['elapsed'] ?? '-'}',
            ),
        ],
        if (certificate != null) ...[
          const Divider(height: 28),
          Text('Finisher certificate', style: heading),
          Text(
            'View it, then print or save it as a PDF.',
            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 10),
          CustomButton(
            text: 'View certificate',
            icon: Icons.workspace_premium_outlined,
            width: double.infinity,
            onPressed: () => showCertificate(context, certificate),
          ),
        ],
        if (bib.isNotEmpty) ...[
          const SizedBox(height: 10),
          CustomButton(
            text: 'Race photos for bib $bib',
            icon: Icons.photo_library_outlined,
            variant: ButtonVariant.outline,
            width: double.infinity,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => MediaScreen(raceDay: true, bib: bib),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
