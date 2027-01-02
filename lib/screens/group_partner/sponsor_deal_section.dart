import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/tourism.dart' show Json;
import '../../widgets/modern_kit.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'portal_parts.dart';

/// Sponsor deal (website /dashboard/sponsor/deal and /payments): the stage, terms versions to accept
/// or question, the shared checklist, payment requests paid with Razorpay, and messages.
class SponsorDealSection extends StatefulWidget {
  /// 'deal' or 'payments'.
  final String section;
  const SponsorDealSection({super.key, required this.section});

  @override
  State<SponsorDealSection> createState() => _SponsorDealSectionState();
}

class _SponsorDealSectionState extends State<SponsorDealSection> {
  final _api = ApiClient();
  final _msg = TextEditingController();
  late final Razorpay _razorpay;
  Json? _deal;
  String? _error;
  bool _busy = false;
  String? _paying;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaid)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPayError);
    _load();
  }

  @override
  void dispose() {
    _razorpay.clear();
    _msg.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await _api.getSponsorDeal();
      if (mounted) {
        setState(() {
          _deal = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _do(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    if (await runWithSnack(context, action, success: success)) await _load();
    if (mounted) setState(() => _busy = false);
  }

  // ------------------------------------------------------------------ payments

  Future<void> _pay(Json p) async {
    setState(() => _paying = '${p['id']}');
    try {
      final order = await _api.createSponsorPaymentOrder('${p['id']}');
      final key = '${order['keyId'] ?? ''}',
          orderId = '${order['orderId'] ?? ''}';
      if (key.isEmpty || orderId.isEmpty) {
        throw ApiException(message: 'Payments are not available right now.');
      }
      _razorpay.open({
        'key': key,
        'amount': order['amountPaise'],
        'currency': order['currency'] ?? 'INR',
        'name': 'Rajgir Marathon',
        'description':
            '${p['title'] ?? 'Sponsorship'} (${p['reference'] ?? ''})',
        'order_id': orderId,
        'prefill': (order['prefill'] as Map?) ?? const {},
        'theme': {'color': '#E31B23'},
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _paying = null);
      showSnack(context, errorText(e), error: true);
    }
  }

  Future<void> _onPaid(PaymentSuccessResponse r) async {
    try {
      final res = await _api.verifySponsorPayment(
        orderId: r.orderId ?? '',
        paymentId: r.paymentId ?? '',
        signature: r.signature ?? '',
      );
      if (!mounted) return;
      showSnack(
        context,
        res['status'] == 'PAID'
            ? 'Payment received. Thank you!'
            : '${res['message'] ?? 'This request was already settled.'} It will be refunded in full.',
      );
    } catch (e) {
      if (mounted) {
        showSnack(
          context,
          '${errorText(e)} If money was deducted, it is confirmed automatically within a few minutes.',
          error: true,
        );
      }
    }
    if (mounted) setState(() => _paying = null);
    await _load();
  }

  void _onPayError(PaymentFailureResponse r) {
    if (!mounted) return;
    setState(() => _paying = null);
    showSnack(
      context,
      r.code == Razorpay.PAYMENT_CANCELLED
          ? 'Payment cancelled. Nothing was charged.'
          : 'The payment did not go through. Please try again.',
      error: r.code != Razorpay.PAYMENT_CANCELLED,
    );
  }

  String _inr(Object? v) => NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  ).format((v as num?) ?? 0);

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    final d = _deal;
    if (d == null) return const SkeletonList(count: 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widget.section == 'payments' ? _payments(d) : _dealView(d),
    );
  }

  List<Widget> _summary(Json d) {
    final s = (d['summary'] as Map?)?.cast<String, dynamic>() ?? const {};
    return [
      CountGrid([
        (
          label: 'Agreed',
          value: s['agreedInr'] == null ? 'Not yet' : _inr(s['agreedInr']),
          hint: 'From accepted terms',
          onTap: null,
        ),
        (
          label: 'Paid',
          value: _inr(s['paidInr']),
          hint: '${s['openRequests'] ?? 0} open requests',
          onTap: null,
        ),
      ]),
    ];
  }

  List<Widget> _payments(Json d) {
    final rows = rowsOf(d['payments']);
    return [
      const TabIntro(
        'Payments',
        subtitle: 'Payment requests the organisers released to you.',
      ),
      ..._summary(d),
      if (rows.isEmpty)
        const EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'No payment requests yet',
          message: 'They appear here once your terms are agreed and the organisers release a request.',
        ),
      for (final p in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${p['title'] ?? 'Payment'}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: StatusPill(
                        p['overdue'] == true
                            ? 'Overdue'
                            : switch ('${p['status']}') {
                                'PAID' => 'Paid',
                                'CANCELLED' => 'Cancelled',
                                _ => 'Due',
                              },
                        color: p['status'] == 'PAID'
                            ? AppTheme.successGreen
                            : (p['overdue'] == true
                                  ? AppTheme.errorRed
                                  : AppTheme.warningOrange),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    '${p['reference'] ?? ''}',
                    if (p['dueDate'] != null && p['status'] == 'REQUESTED')
                      'Due ${p['dueDate']}',
                    if (p['paidAt'] != null)
                      'Paid ${'${p['paidAt']}'.length >= 10 ? '${p['paidAt']}'.substring(0, 10) : '${p['paidAt']}'}',
                  ].where((t) => t.isNotEmpty).join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if ('${p['note'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${p['note']}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  _inr(p['amountInr']),
                  style: TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                if (p['status'] == 'REQUESTED') ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _paying == null ? () => _pay(p) : null,
                      child: Text(
                        _paying == '${p['id']}'
                            ? 'Opening Razorpay…'
                            : 'Pay ${_inr(p['amountInr'])}',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _dealView(Json d) {
    final stage = '${d['stage'] ?? ''}';
    final terms = rowsOf(d['terms']);
    final items = rowsOf(d['deliverables']);
    final messages = rowsOf(d['messages']);
    final latest = terms.isEmpty ? null : terms.first;
    final (stageTitle, stageText, tone) = switch (stage) {
      'APPLICATION_PENDING' => (
        'Application in review',
        'The partnerships desk will contact you about terms.',
        NoticeTone.info,
      ),
      'NEGOTIATING' => (
        'Talking terms',
        'Send the organisers a message below with anything you need.',
        NoticeTone.info,
      ),
      'TERMS_SENT' || 'REVISION_SENT' => (
        'Terms ready for you',
        'Read the latest version and accept it or ask for changes.',
        NoticeTone.warning,
      ),
      'CHANGES_REQUESTED' => (
        'Changes requested',
        'The organisers are revising the terms.',
        NoticeTone.info,
      ),
      'AGREED' => (
        'Deal agreed',
        'Work through the checklist below together with the organisers.',
        NoticeTone.success,
      ),
      'REJECTED' => (
        'Application not approved',
        '${(d['sponsor'] as Map?)?['decisionNote'] ?? ''}',
        NoticeTone.error,
      ),
      _ => (stage, '', NoticeTone.info),
    };
    return [
      const TabIntro(
        'Your deal',
        subtitle: 'Terms, checklist and messages with the partnerships desk.',
      ),
      NoticeCard(
        tone: tone,
        title: stageTitle,
        message: stageText.isEmpty ? null : stageText,
      ),
      ..._summary(d),
      if (latest != null) _termsCard(latest, terms.length),
      if (items.isNotEmpty) ...[
        const SizedBox(height: 4),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Checklist', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              for (final it in items) _deliverable(it),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Messages', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (messages.isEmpty)
              Text(
                'No messages yet.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            for (final m
                in messages.length > 20
                    ? messages.sublist(messages.length - 20)
                    : messages)
              _message(m),
            const SizedBox(height: 8),
            TextField(
              controller: _msg,
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              decoration: const InputDecoration(
                hintText: 'Message the organisers...',
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'The organisers are notified. Messages cannot be edited after sending.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () {
                          final t = _msg.text.trim();
                          if (t.isEmpty) return;
                          _do(() async {
                            await _api.sendSponsorMessage(t);
                            _msg.clear();
                          }, 'Message sent.');
                        },
                  icon: const Icon(Icons.send_rounded, size: 17),
                  label: const Text('Send'),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  Widget _termsCard(Json t, int count) {
    final open = t['status'] == 'SENT';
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
                    'Terms v${t['version']} · ${t['tier'] ?? ''}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: StatusPill(
                    switch ('${t['status']}') {
                      'SENT' => 'Awaiting you',
                      'ACCEPTED' => 'Accepted',
                      'CHANGES_REQUESTED' => 'Changes asked',
                      'WITHDRAWN' => 'Withdrawn',
                      final s => s,
                    },
                    color: open
                        ? AppTheme.warningOrange
                        : (t['status'] == 'ACCEPTED'
                              ? AppTheme.successGreen
                              : AppTheme.slateMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _inr(t['amountInr']),
              style: TextStyle(
                fontFamily: AppTheme.displayFamily,
                fontSize: 22,
                fontWeight: FontWeight.w400,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 8),
            FactRows([
              ('Inclusions', t['inclusions']),
              ('Payment terms', t['paymentTerms']),
              ('Your note', t['responseNote']),
            ]),
            if (count > 1)
              Text(
                '$count versions so far',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (open) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final ok = await confirmDialog(
                                context,
                                title: 'Accept terms v${t['version']}?',
                                message:
                                    'You agree to ${_inr(t['amountInr'])} for the ${t['tier']} package.',
                                confirm: 'Accept',
                              );
                              if (ok) {
                                _do(
                                  () => _api.acceptSponsorTerms('${t['id']}'),
                                  'Terms accepted.',
                                );
                              }
                            },
                      child: const Text('Accept'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final note = await askText(
                                context,
                                title: 'Ask for changes',
                                label: 'What should change?',
                                submit: 'Send',
                                min: 5,
                                max: 1000,
                              );
                              if (note != null) {
                                _do(
                                  () => _api.requestSponsorTermsChanges(
                                    '${t['id']}',
                                    note,
                                  ),
                                  'Sent to the organisers.',
                                );
                              }
                            },
                      child: const Text('Ask for changes'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _deliverable(Json it) {
    final mine = it['owner'] == 'SPONSOR';
    final status = '${it['status'] ?? 'TODO'}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            status == 'DONE'
                ? Icons.check_circle_rounded
                : (status == 'IN_PROGRESS'
                      ? Icons.timelapse_rounded
                      : Icons.radio_button_unchecked_rounded),
            size: 20,
            color: status == 'DONE' ? AppTheme.successGreen : AppTheme.coolGrey,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${it['title'] ?? ''}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [
                    mine ? 'You' : 'Organisers',
                    if (it['dueDate'] != null) 'due ${it['dueDate']}',
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (mine)
            PopupMenuButton<String>(
              tooltip: 'Update',
              onSelected: (s) => _do(
                () => _api.updateSponsorDeliverable(
                  '${it['id']}',
                  status: s,
                  version: it['updatedAt'] as String?,
                ),
                'Updated.',
              ),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'TODO', child: Text('To do')),
                PopupMenuItem(value: 'IN_PROGRESS', child: Text('In progress')),
                PopupMenuItem(value: 'DONE', child: Text('Done')),
              ],
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  switch (status) {
                    'DONE' => 'Done',
                    'IN_PROGRESS' => 'In progress',
                    _ => 'To do',
                  },
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.crimsonPrimary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _message(Json m) {
    final mine = m['authorType'] == 'SPONSOR';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: mine ? AppTheme.inkSurface : AppTheme.inputFill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!mine)
                Text(
                  '${m['authorName'] ?? 'Organisers'}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.crimsonPrimary,
                  ),
                ),
              Text(
                '${m['body'] ?? ''}',
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: mine ? Colors.white : AppTheme.obsidianHeadings,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
