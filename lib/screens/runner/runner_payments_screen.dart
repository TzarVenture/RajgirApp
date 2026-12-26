import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show formatInr;
import '../../models/race_entry_rules.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'runner_choose_race_screen.dart';
import 'runner_invoice_screen.dart';
import 'runner_payment_screen.dart';

/// Website /dashboard/runner/payments: every race the runner has entered with its date, start time,
/// venue and payment. Pops the registration to show when "View in overview" is tapped.
class RunnerPaymentsScreen extends StatefulWidget {
  final List<RunnerRegistration> registrations;
  const RunnerPaymentsScreen({super.key, required this.registrations});

  @override
  State<RunnerPaymentsScreen> createState() => _RunnerPaymentsScreenState();
}

class _RunnerPaymentsScreenState extends State<RunnerPaymentsScreen> {
  late List<RunnerRegistration> _races = widget.registrations;

  Future<void> _reload() async {
    try {
      final overview = await ApiClient().getRunnerMeOverview();
      if (mounted && overview.registrations.isNotEmpty) {
        setState(() => _races = overview.registrations);
      }
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push<dynamic>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    appBar: AppBar(title: const Text('My races')),
    body: RefreshIndicator(
      color: AppTheme.crimsonPrimary,
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: () => _open(
              RunnerChooseRaceScreen(
                alreadyRegisteredDistances: _races
                    .map((r) => r.distance)
                    .toSet(),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Register for another race'),
          ),
          const SizedBox(height: 16),
          for (final r in _races) ...[
            _RaceEntryCard(
              reg: r,
              onView: () => Navigator.of(context).pop(r),
              onInvoice: () => _open(RunnerInvoiceScreen(registration: r)),
              onPay: () => _open(RunnerPaymentScreen(registration: r)),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    ),
  );
}

class _RaceEntryCard extends StatelessWidget {
  final RunnerRegistration reg;
  final VoidCallback onView, onInvoice, onPay;
  const _RaceEntryCard({
    required this.reg,
    required this.onView,
    required this.onInvoice,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    final ops = RunnerCategoryOps.fromRegistration(reg);
    final paid = reg.paymentStatus == 'CONFIRMED';
    final muted = TextStyle(fontSize: 12, color: AppTheme.slateMuted);
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${reg.distance} ${reg.raceTitle}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 2),
          Text('Registration ${reg.registrationNumber}', style: muted),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Tag(
                paid ? 'Payment confirmed' : 'Payment pending',
                paid ? AppTheme.successGreen : AppTheme.stupaGoldDark,
              ),
              _Tag(
                ops.isTimed ? 'Chip timed' : 'Non-timed',
                AppTheme.slateMuted,
              ),
            ],
          ),
          const Divider(height: 24),
          _Fact('Total fee', formatInr(reg.netAmount)),
          _Fact('Race date', RunnerEventInfo.raceDateDisplay),
          _Fact(
            'Expo kit pickup',
            '${RunnerEventInfo.expoDays[0].label} and ${RunnerEventInfo.expoDays[1].label}, ${RunnerEventInfo.expoVenue}',
          ),
          _Fact('Gun time', ops.formattedStartTime),
          _Fact('Cut-off', cutoffText(ops.cutoffMinutes)),
          const _Fact('Venue', RunnerEventInfo.startFinishVenue),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                onPressed: onView,
                child: const Text('View in overview'),
              ),
              if (paid)
                OutlinedButton(
                  onPressed: onInvoice,
                  child: const Text('Invoice & certificate'),
                )
              else
                ElevatedButton(
                  onPressed: onPay,
                  child: Text('Pay now (${formatInr(reg.netAmount)})'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final String label, value;
  const _Fact(this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  const _Tag(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
    ),
  );
}
