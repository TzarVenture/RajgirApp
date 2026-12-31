import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

typedef _Json = Map<String, dynamic>;

/// Influencer Referral Links & Payouts (website `/dashboard/influencer` & `/payments`).
/// Available only to `INFLUENCER` accounts.
class InfluencerReferralsPayoutsScreen extends StatefulWidget {
  final int initialTab;
  const InfluencerReferralsPayoutsScreen({super.key, this.initialTab = 0});

  @override
  State<InfluencerReferralsPayoutsScreen> createState() =>
      _InfluencerReferralsPayoutsScreenState();
}

class _InfluencerReferralsPayoutsScreenState
    extends State<InfluencerReferralsPayoutsScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  late final TabController _tabs;

  _Json _referrals = const {};
  _Json _payoutDetails = const {};
  List<_Json> _payments = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait([
        _api.getInfluencerReferrals(),
        _api.getInfluencerPayoutDetails(),
        _api.getInfluencerPayments(),
      ]);
      if (!mounted) return;
      setState(() {
        _referrals = res[0];
        _payoutDetails = res[1];
        _payments = (res[2]['payments'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = errorText(e, 'Could not load referrals & payouts.'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _requestAccess() async {
    final note = await askText(
      context,
      title: 'Request referral links',
      message:
          'Tell the organisers where you plan to share your referral links.',
      label: 'Note (optional)',
      submit: 'Send request',
      min: 0,
      max: 500,
    );
    if (note == null || !mounted) return;
    final ok = await runWithSnack(
      context,
      () => _api.requestInfluencerReferrals(note: note),
      success: 'Request sent to the organisers.',
    );
    if (ok && mounted) await _load();
  }

  Future<void> _createLink() async {
    final labelCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Create referral link',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: labelCtrl,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Link name (e.g. Instagram bio)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              maxLength: 24,
              decoration: const InputDecoration(
                labelText: 'Custom code (optional)',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                final label = labelCtrl.text.trim();
                if (label.isEmpty) {
                  showSnack(ctx, 'Give the link a name.', error: true);
                  return;
                }
                final nav = Navigator.of(ctx);
                final ok = await runWithSnack(
                  ctx,
                  () => _api.createInfluencerReferralLink(
                    label: label,
                    code: codeCtrl.text.trim(),
                  ),
                  success: 'Referral link created.',
                );
                if (ok && nav.mounted) nav.pop(true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    labelCtrl.dispose();
    codeCtrl.dispose();
    if (created == true && mounted) await _load();
  }

  Future<void> _editPayoutDetails() async {
    final holderCtrl = TextEditingController(
      text: '${_payoutDetails['accountHolder'] ?? ''}',
    );
    final upiCtrl = TextEditingController(
      text: '${_payoutDetails['upiId'] ?? ''}',
    );
    final bankCtrl = TextEditingController(
      text: '${_payoutDetails['bankName'] ?? ''}',
    );
    final accCtrl = TextEditingController();
    final ifscCtrl = TextEditingController(
      text: '${_payoutDetails['ifsc'] ?? ''}',
    );
    final panCtrl = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Payout details',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: holderCtrl,
                decoration: const InputDecoration(
                  labelText: 'Account holder name',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: upiCtrl,
                decoration: const InputDecoration(
                  labelText: 'UPI ID (e.g. name@okbank)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bankCtrl,
                decoration: const InputDecoration(
                  labelText: 'Bank name (optional)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: accCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Account number (leave blank to keep saved)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ifscCtrl,
                decoration: const InputDecoration(
                  labelText: 'IFSC code (optional)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: panCtrl,
                decoration: const InputDecoration(
                  labelText: 'PAN (leave blank to keep saved)',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  final body = <String, dynamic>{
                    'accountHolder': holderCtrl.text.trim(),
                    'upiId': upiCtrl.text.trim(),
                    'bankName': bankCtrl.text.trim(),
                    'ifsc': ifscCtrl.text.trim(),
                    if (accCtrl.text.trim().isNotEmpty)
                      'accountNumber': accCtrl.text.trim(),
                    if (panCtrl.text.trim().isNotEmpty)
                      'pan': panCtrl.text.trim(),
                  };
                  final nav = Navigator.of(ctx);
                  final ok = await runWithSnack(
                    ctx,
                    () => _api.saveInfluencerPayoutDetails(body),
                    success: 'Payout details saved.',
                  );
                  if (ok && nav.mounted) nav.pop(true);
                },
                child: const Text('Save details'),
              ),
            ],
          ),
        ),
      ),
    );
    holderCtrl.dispose();
    upiCtrl.dispose();
    bankCtrl.dispose();
    accCtrl.dispose();
    ifscCtrl.dispose();
    panCtrl.dispose();
    if (saved == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Referrals & Payouts'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Referral links'),
            Tab(text: 'Payouts'),
          ],
        ),
      ),
      body: _loading
          ? const SkeletonList(count: 4, height: 90)
          : _error != null
          ? ListView(
              padding: const EdgeInsets.all(20),
              children: [ErrorState(message: _error!, onRetry: _load)],
            )
          : TabBarView(
              controller: _tabs,
              children: [_referralsTab(), _payoutsTab()],
            ),
    );
  }

  Widget _referralsTab() {
    final enabled = _referrals['enabled'] == true;
    final links = (_referrals['links'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!enabled)
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Referral links not enabled yet',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Ask the organisers to enable referral links so you can track clicks, signups, and paid registrations.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _requestAccess,
                    child: const Text('Request referral access'),
                  ),
                ],
              ),
            )
          else ...[
            FilledButton.icon(
              onPressed: _createLink,
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Create referral link'),
            ),
            const SizedBox(height: 14),
            if (links.isEmpty)
              const EmptyState(
                icon: Icons.link_off_rounded,
                title: 'No referral links yet',
                message: 'Create your first link to share with followers.',
              ),
            for (final l in links) _linkCard(l),
          ],
        ],
      ),
    );
  }

  Widget _linkCard(_Json l) {
    final code = '${l['code'] ?? ''}';
    final url = 'https://rajgirmarathon.com/r/$code';
    final active = l['isActive'] != false;
    final clicks = (l['clicks'] as num?)?.toInt() ?? 0;
    final signups = (l['signups'] as num?)?.toInt() ?? 0;
    final paid = (l['paid'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${l['label'] ?? code}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Switch(
                  value: active,
                  onChanged: (v) async {
                    final ok = await runWithSnack(
                      context,
                      () => _api.updateInfluencerReferralLink(
                        '${l['id']}',
                        isActive: v,
                      ),
                    );
                    if (ok && mounted) await _load();
                  },
                ),
              ],
            ),
            Text(
              url,
              style: TextStyle(color: AppTheme.crimsonPrimary, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _stat('Clicks', '$clicks'),
                _stat('Signups', '$signups'),
                _stat('Paid', '$paid'),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: url));
                    showSnack(context, 'Referral link copied.');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Delete link?',
                      message: 'Only unused links can be deleted.',
                      confirm: 'Delete',
                    );
                    if (!ok || !mounted) return;
                    final done = await runWithSnack(
                      context,
                      () => _api.deleteInfluencerReferralLink('${l['id']}'),
                      success: 'Link deleted.',
                    );
                    if (done && mounted) await _load();
                  },
                  child: Text(
                    'Delete',
                    style: TextStyle(color: AppTheme.errorRed),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
        ),
      ],
    ),
  );

  Widget _payoutsTab() {
    final upi = '${_payoutDetails['upiId'] ?? ''}';
    final maskedAcc =
        '${_payoutDetails['accountNumberMasked'] ?? _payoutDetails['accountNumber'] ?? ''}';
    final maskedPan =
        '${_payoutDetails['panMasked'] ?? _payoutDetails['pan'] ?? ''}';
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payout details',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text('Holder: ${_payoutDetails['accountHolder'] ?? 'Not set'}'),
                Text('UPI: ${upi.isEmpty ? 'Not set' : upi}'),
                Text('Account: ${maskedAcc.isEmpty ? 'Not set' : maskedAcc}'),
                Text('PAN: ${maskedPan.isEmpty ? 'Not set' : maskedPan}'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton(
                      onPressed: _editPayoutDetails,
                      child: const Text('Update details'),
                    ),
                    const SizedBox(width: 8),
                    if (upi.isNotEmpty || maskedAcc.isNotEmpty)
                      OutlinedButton(
                        onPressed: () async {
                          final ok = await runWithSnack(
                            context,
                            _api.deleteInfluencerPayoutDetails,
                            success: 'Payout details removed.',
                          );
                          if (ok && mounted) await _load();
                        },
                        child: const Text('Remove'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Payment history',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_payments.isEmpty)
            const EmptyState(
              icon: Icons.payments_outlined,
              title: 'No payments yet',
              message: 'Manual payouts made by the organisers will show here.',
            ),
          for (final p in _payments)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '₹${p['amount'] ?? 0}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${p['status'] ?? 'PAID'}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: '${p['status']}' == 'CANCELLED'
                                ? AppTheme.errorRed
                                : AppTheme.successGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${p['method'] ?? ''} · Ref ${p['reference'] ?? ''} · ${p['paidOn'] ?? ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if ('${p['note'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('${p['note']}'),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
