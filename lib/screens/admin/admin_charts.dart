import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../widgets/status_card.dart';

typedef BarPoint = ({String label, num value, String? note});

/// One bar per day, week or month. A tap shows the exact amount; "Show as list" gives every value.
class TimeBars extends StatefulWidget {
  final List<BarPoint> points;
  final String Function(num value) format;
  const TimeBars({super.key, required this.points, required this.format});

  @override
  State<TimeBars> createState() => _TimeBarsState();
}

class _TimeBarsState extends State<TimeBars> {
  static const _height = 160.0;
  int? _chosen;
  bool _list = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final points = widget.points;
    final top = points.fold<num>(0, (m, p) => p.value > m ? p.value : m);
    if (top == 0) return const Text('No payments in this period.');
    // The highest bar is the one worth reading first.
    final chosen = _chosen ?? points.indexWhere((p) => p.value == top);
    final p = points[chosen];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.format(p.value), style: text.titleLarge),
        Text(
          [
            p.label,
            if ((p.note ?? '').isNotEmpty) p.note!,
            if (_chosen == null) 'the highest',
          ].join(' · '),
          style: text.bodySmall,
        ),
        const SizedBox(height: 12),
        if (_list)
          for (final p in points.where((p) => p.value > 0))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(p.label)),
                  const SizedBox(width: 12),
                  Text(widget.format(p.value)),
                ],
              ),
            )
        else ...[
          SizedBox(
            height: _height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, p) in points.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: '${p.label}, ${widget.format(p.value)}',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _chosen = i),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            constraints: const BoxConstraints(maxWidth: 24),
                            height: p.value <= 0
                                ? 0
                                : (_height * p.value / top).clamp(3, _height),
                            decoration: BoxDecoration(
                              color: i == chosen
                                  ? AppTheme.crimsonPrimary
                                  : AppTheme.crimsonPrimary.withValues(
                                      alpha: 0.45,
                                    ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Text(points.first.label, style: text.bodySmall)),
              if (points.length > 1)
                Expanded(
                  child: Text(
                    points.last.label,
                    textAlign: TextAlign.end,
                    style: text.bodySmall,
                  ),
                ),
            ],
          ),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _list = !_list),
            child: Text(_list ? 'Show as chart' : 'Show as list'),
          ),
        ),
      ],
    );
  }
}

/// Amounts side by side, each with its own label and value.
class RankedBars extends StatelessWidget {
  final List<BarPoint> rows;
  final String Function(num value) format;
  const RankedBars({super.key, required this.rows, required this.format});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final top = rows.fold<num>(0, (m, r) => r.value > m ? r.value : m);
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(r.label)),
                      const SizedBox(width: 12),
                      Text(
                        format(r.value),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  if ((r.note ?? '').isNotEmpty)
                    Text(r.note!, style: text.bodySmall),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: top <= 0
                          ? 0
                          : (r.value / top).clamp(0, 1).toDouble(),
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppTheme.crimsonPrimary,
                          borderRadius: BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
