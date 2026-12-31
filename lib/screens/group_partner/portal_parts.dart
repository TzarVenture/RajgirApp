import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/utils/tourism.dart' show Json;
import '../../widgets/motion.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

/// Pieces shared by the group and partner portal sections.

/// A titled card with label and value rows. Rows with an empty value are left out.
class FactsCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<(String, Object?)> rows;
  final String? actionLabel;
  final VoidCallback? onAction;
  const FactsCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.rows,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: text.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: text.bodySmall),
            ],
            const SizedBox(height: 8),
            FactRows(rows),
            if (actionLabel != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class FactRows extends StatelessWidget {
  final List<(String, Object?)> rows;
  const FactRows(this.rows, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (label, value) in rows)
        if ('${value ?? ''}'.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: AppTheme.borderLight)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    '$value',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                ),
              ],
            ),
          ),
    ],
  );
}

enum NoticeTone { info, warning, error, success }

/// Something the partner should know or act on.
class NoticeCard extends StatelessWidget {
  final NoticeTone tone;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const NoticeCard({
    super.key,
    this.tone = NoticeTone.warning,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, color, bg) = switch (tone) {
      NoticeTone.info => (
        Icons.info_outline_rounded,
        const Color(0xFF1D4ED8),
        AppTheme.infoSoft,
      ),
      NoticeTone.warning => (
        Icons.schedule_rounded,
        AppTheme.warningOrange,
        AppTheme.warningSoft,
      ),
      NoticeTone.error => (
        Icons.error_outline_rounded,
        AppTheme.errorRed,
        AppTheme.errorSoft,
      ),
      NoticeTone.success => (
        Icons.check_circle_outline_rounded,
        AppTheme.successGreen,
        AppTheme.successSoft,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTheme.rLg),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      message!,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: AppTheme.charcoalBody,
                      ),
                    ),
                  ],
                  if (actionLabel != null) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: color,
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: onAction,
                      child: Text(actionLabel!),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two small numbers per row.
class CountGrid extends StatelessWidget {
  final List<({String label, String value, String hint, VoidCallback? onTap})>
  items;
  const CountGrid(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget cell(
      ({String label, String value, String hint, VoidCallback? onTap}) c,
    ) => StatusCard(
      onTap: c.onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(c.label, style: text.labelMedium),
          const SizedBox(height: 6),
          // Whole numbers count up; anything else (amounts, words) shows as is.
          if (int.tryParse(c.value) case final n?)
            CountUp(n, style: AppTheme.display(24, height: 1.1))
          else
            Text(
              c.value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.display(22, height: 1.15),
            ),
          const SizedBox(height: 2),
          Text(c.hint, style: text.bodySmall),
        ],
      ),
    );
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cell(items[i])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < items.length
                        ? cell(items[i + 1])
                        : const SizedBox(),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Phone and email that open the dialler and the mail app.
class ContactLinks extends StatelessWidget {
  final Object? phone, email;
  const ContactLinks({super.key, this.phone, this.email});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    children: [
      for (final (scheme, value, icon) in [
        ('tel', '${phone ?? ''}', Icons.call_outlined),
        ('mailto', '${email ?? ''}', Icons.mail_outline_rounded),
      ])
        if (value.isNotEmpty)
          TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () async {
              var opened = false;
              try {
                opened = await launchUrl(Uri(scheme: scheme, path: value));
              } catch (_) {}
              if (!opened && context.mounted) {
                showSnack(context, 'No app on this phone can open $value.');
              }
            },
            icon: Icon(icon, size: 18),
            label: Text(value),
          ),
    ],
  );
}

/// The date part of an instant or day, or '' when there is none.
String filled(Object? value, String fallback) =>
    '${value ?? ''}'.trim().isEmpty ? fallback : '$value';

int intOf(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

List<Json> rowsOf(Object? list) => [
  for (final e in (list as List?) ?? const [])
    if (e is Map) e.cast<String, dynamic>(),
];
