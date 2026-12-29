import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/tourism.dart'
    show Json, formatDay, formatInr, formatInstant;
import '../../core/utils/vendors.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../../widgets/vendor_compliance_card.dart';
import 'portal_parts.dart';

/// The vendor's portal: what to do next, the stall (buy or view), payments and food safety.
class VendorPortalSection extends StatefulWidget {
  /// `overview`, `stall`, `payments` or `compliance`.
  final String section;
  final Json profile;

  /// Changes when the dashboard was loaded again, so the stalls and payments follow.
  final int version;
  final VoidCallback onChanged;
  final VoidCallback onEdit;
  final VoidCallback onSupport;
  final ValueChanged<String> onOpen;
  const VendorPortalSection({
    super.key,
    required this.section,
    required this.profile,
    required this.version,
    required this.onChanged,
    required this.onEdit,
    required this.onSupport,
    required this.onOpen,
  });

  @override
  State<VendorPortalSection> createState() => _VendorPortalSectionState();
}

class _VendorPortalSectionState extends State<VendorPortalSection> {
  final _api = ApiClient();
  late final Razorpay _razorpay;

  /// GET partners/vendor/products: the list must be approved before a stall can be paid for.
  Json? _products;
  bool get _canPay => _products == null || _products!['canPay'] == true;
  bool get _needsPower => _p['electricPowerRequired'] == true;
  bool _loading = true;
  bool _paying = false;
  String? _error;
  String _filter = 'eligible';
  Json _data = const {};
  List<Json> _orders = const [];
  NoticeCard? _result;

  Json get _p => widget.profile;
  Json? get _stall =>
      (_data['allocatedStall'] as Map?)?.cast<String, dynamic>();
  String get _status => '${_data['vendorStatus'] ?? _p['status'] ?? 'pending'}';
  bool get _food => isFoodVendor(_p['stallCategory'], _p['stallSize']);
  bool get _needsFssai => _food && '${_p['fssaiNumber'] ?? ''}'.isEmpty;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaid)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, _onPayError);
    _load();
  }

  @override
  void didUpdateWidget(VendorPortalSection old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait<Object>([
        _api.getVendorStalls(),
        _api.getVendorOrders(),
      ]);
      Json? products;
      try {
        products = await _api.getVendorProducts();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _data = r[0] as Json;
        _orders = r[1] as List<Json>;
        _products = products;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _finish(NoticeTone tone, String title, String message) {
    if (!mounted) return;
    setState(() {
      _paying = false;
      _result = NoticeCard(tone: tone, title: title, message: message);
    });
  }

  Future<void> _onPaid(PaymentSuccessResponse res) async {
    try {
      final r = await _api.verifyVendorStallPayment(
        orderId: res.orderId ?? '',
        paymentId: res.paymentId ?? '',
        signature: res.signature ?? '',
      );
      // The payment can succeed after the stall was given to someone else.
      if (r['status'] == 'CONFIRMED') {
        final zone = '${r['expoZone'] ?? ''}';
        _finish(
          NoticeTone.success,
          'Stall booked',
          'Stall ${r['stallNumber'] ?? ''}${zone.isEmpty ? '' : ' ($zone)'} is now locked for your business.',
        );
      } else {
        _finish(
          NoticeTone.warning,
          'Payment received, refund on its way',
          '${filled(r['message'], 'This stall could not be confirmed.')} The organisers will refund it in full. You can follow it under Payments.',
        );
      }
    } catch (e) {
      _finish(
        NoticeTone.error,
        'We could not check your payment',
        '${errorText(e)} If money was deducted, it is confirmed automatically within a few minutes. Check Payments.',
      );
    }
    if (mounted) widget.onChanged();
  }

  void _onPayError(PaymentFailureResponse res) {
    if (!mounted) return;
    if (res.code == Razorpay.PAYMENT_CANCELLED) {
      setState(() => _paying = false);
      showSnack(context, 'Payment cancelled. Nothing was charged.');
      return;
    }
    final reason = '${res.error?['description'] ?? ''}';
    _finish(
      NoticeTone.error,
      'The payment did not go through',
      reason.isEmpty || reason == 'undefined' ? 'Please try again.' : reason,
    );
  }

  Future<void> _buy(Json stall) async {
    setState(() {
      _paying = true;
      _result = null;
    });
    try {
      final order = await _api.createVendorStallOrder('${stall['id']}');
      final key = '${order['keyId'] ?? ''}';
      final orderId = '${order['orderId'] ?? ''}';
      if (key.isEmpty || orderId.isEmpty) {
        throw ApiException(message: 'Payments are not available right now.');
      }
      _razorpay.open({
        'key': key,
        'amount': order['amountPaise'],
        'currency': order['currency'] ?? 'INR',
        'name': 'Rajgir Marathon',
        'description': 'Expo stall ${stall['stallNumber']}',
        'order_id': orderId,
        'prefill': (order['prefill'] as Map?) ?? const {},
        'theme': {'color': '#E31B23'},
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _paying = false);
      showSnack(context, errorText(e), error: true);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.section == 'compliance') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TabIntro(
            'Food safety',
            subtitle: 'FSSAI details and certificate for food stalls.',
          ),
          VendorComplianceCard(
            profile: _p,
            onChanged: widget.onChanged,
            onEdit: widget.onEdit,
          ),
        ],
      );
    }
    if (_loading) return const SkeletonList(count: 2);
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (widget.section) {
        'stall' => [
          const TabIntro(
            'Your stall',
            subtitle: 'Book a released stall and see your move-in details.',
          ),
          ..._stallView(),
        ],
        'payments' => [
          const TabIntro(
            'Payments & receipts',
            subtitle: 'Stall payments, refunds and GST receipts.',
          ),
          ..._paymentsView(),
        ],
        _ => _overview(),
      },
    );
  }

  // ------------------------------------------------------------------ overview

  List<Widget> _overview() {
    final stall = _stall;
    final verified = _p['complianceVerifiedAt'] != null;
    final hasDoc = _p['hasFssaiDocument'] == true;
    final paid = _orders.where((o) => o['status'] == 'PAID');
    final refunds = _orders.where((o) => o['status'] == 'REFUND_DUE').length;
    final booked = stall != null || _status == 'stall_allocated';

    final steps =
        <
          ({
            String title,
            String detail,
            bool? done,
            String? action,
            VoidCallback? onTap,
          })
        >[
          (
            title: 'Application approved',
            detail: switch (_status) {
              'pending' => 'The expo team is reviewing your application. You will be notified.',
              'rejected' =>
                'Your application was not approved. Contact the expo desk.',
              _ => 'Your vendor account is active.',
            },
            done: _status != 'pending' && _status != 'rejected',
            action: _status == 'rejected' ? 'Contact expo desk' : null,
            onTap: widget.onSupport,
          ),
          (
            title: 'Food-safety compliance',
            detail: !_food
                ? 'Not needed for your category.'
                : verified
                ? 'FSSAI ${_p['fssaiNumber'] ?? ''} verified by the expo team.'
                : _needsFssai
                ? 'Add your 14-digit FSSAI number.'
                : !hasDoc
                ? 'Upload your FSSAI certificate for verification.'
                : 'Certificate uploaded. The expo team still has to verify it.',
            done: !_food || verified,
            action: _food && !verified ? 'Open food safety' : null,
            onTap: () => widget.onOpen('compliance'),
          ),
          (
            title: 'Stall booked',
            detail: stall != null
                ? 'Stall ${stall['stallNumber']} in ${stall['expoZone']}.'
                : booked
                ? 'Your stall has been allocated by the organisers.'
                : _status == 'approved'
                ? 'Pick a released stall and pay online to lock it.'
                : 'Opens once you are approved.',
            done: booked ? true : (_status == 'approved' ? false : null),
            action: booked
                ? 'View my stall'
                : _status == 'approved'
                ? 'Book a stall'
                : null,
            onTap: () => widget.onOpen('stall'),
          ),
          (
            title: 'Move-in and setup',
            detail: booked
                ? 'Report for setup: ${_moveIn(stall)} at $expoVenue.'
                : 'Shown here once your stall is confirmed.',
            done: booked ? true : null,
            action: null,
            onTap: null,
          ),
        ];
    final text = Theme.of(context).textTheme;
    return [
      if (refunds > 0)
        NoticeCard(
          title: '$refunds payment${refunds == 1 ? '' : 's'} will be refunded',
          actionLabel: 'See payments',
          onAction: () => widget.onOpen('payments'),
        ),
      CountGrid([
        (
          label: 'My stall',
          value: stall != null ? '${stall['stallNumber']}' : 'Not booked',
          hint: stall != null
              ? '${stall['expoZone'] ?? ''}'
              : vendorCategoryLabel(_p['stallCategory'], _p['categoryOther']),
          onTap: () => widget.onOpen('stall'),
        ),
        (
          label: 'Payments',
          value: paid.isEmpty
              ? 'None yet'
              : formatInr(paid.fold<num>(0, (n, o) => n + intOf(o['amount']))),
          hint: refunds > 0 ? '$refunds refund due' : '${paid.length} paid',
          onTap: () => widget.onOpen('payments'),
        ),
      ]),
      const SizedBox(height: 2),
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your expo checklist', style: text.titleMedium),
            for (final (i, s) in steps.indexed) ...[
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    s.done == true
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    semanticLabel: s.done == true ? 'Done' : 'Not done',
                    color: switch (s.done) {
                      true => AppTheme.successGreen,
                      false => AppTheme.warningOrange,
                      null => AppTheme.coolGrey,
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${i + 1}. ${s.title}', style: text.titleSmall),
                        const SizedBox(height: 2),
                        Text(s.detail, style: const TextStyle(fontSize: 14)),
                        if (s.action != null)
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                            ),
                            onPressed: s.onTap,
                            child: Text(s.action!),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      FactsCard(
        title: 'Registration summary',
        rows: [
          ('Business name', _p['businessName']),
          (
            'Category',
            vendorCategoryLabel(_p['stallCategory'], _p['categoryOther']),
          ),
          ('Requested size', _p['stallSize']),
          (
            'Electrical power',
            _p['electricPowerRequired'] == true ? 'Requested' : 'Not needed',
          ),
          (
            'FSSAI number',
            filled(
              _p['fssaiNumber'],
              _food ? 'Missing, required' : 'Not applicable',
            ),
          ),
        ],
        actionLabel: 'Edit business profile',
        onAction: widget.onEdit,
      ),
    ];
  }

  String _moveIn(Json? stall) =>
      filled(stall?['moveInSlot'], filled(_p['moveInSlot'], defaultMoveIn));

  // ------------------------------------------------------------------ stall

  List<Widget> _stallView() {
    final stall = _stall;
    if (stall != null || _status == 'stall_allocated') {
      return [
        if (_result != null) _result!,
        if (stall == null)
          const NoticeCard(
            tone: NoticeTone.success,
            title: 'You already have a stall',
            message: 'Your stall has been allocated by the organisers.',
          ),
        if (stall != null)
          FactsCard(
            title: 'Stall ${stall['stallNumber'] ?? ''}',
            rows: [
              ('Business', _p['businessName']),
              ('Expo zone', stall['expoZone']),
              ('Stall size', stall['stallSize']),
              (
                'Category',
                vendorCategoryLabel(_p['stallCategory'], _p['categoryOther']),
              ),
              if (stall['allocatedAt'] != null)
                ('Booked on', formatDay(stall['allocatedAt'])),
            ],
          ),
        FactsCard(
          title: 'Move-in and expo days',
          subtitle: 'Provisional until the organisers publish the exhibitor handbook.',
          rows: [
            ('Move-in slot', _moveIn(stall)),
            ('Expo venue', expoVenue),
            ('Expo day 1', expoDays[0]),
            ('Expo day 2', expoDays[1]),
            (
              'Power required',
              _p['electricPowerRequired'] == true ? 'Yes, 220V supply' : 'No',
            ),
            ('Coordinator notes', _p['adminNotes']),
            ('Stall includes', stall?['notes']),
          ],
          actionLabel: 'Update power needs',
          onAction: widget.onEdit,
        ),
      ];
    }
    if (_status == 'pending') {
      return const [
        EmptyState(
          icon: Icons.hourglass_empty_rounded,
          title: 'Your application is in review',
          message: 'You can book a stall once the organisers approve it.',
        ),
      ];
    }
    if (_status == 'rejected') {
      return [
        EmptyState(
          icon: Icons.block_rounded,
          title: 'Your application was not approved',
          message: 'Contact the expo desk if you have questions.',
          actionLabel: 'Contact expo desk',
          onAction: widget.onSupport,
        ),
      ];
    }
    final all = rowsOf(_data['availableStalls'])
      ..sort((a, b) => _rank(a).compareTo(_rank(b)));
    final shown = all.where(
      (s) => switch (_filter) {
        'eligible' => s['eligible'] != false,
        'size' => s['eligible'] != false && s['matchesRequestedSize'] == true,
        _ => true,
      },
    );
    return [
      if (_result != null) _result!,
      if (!_canPay)
        NoticeCard(
          title: 'Get your product list approved first',
          message:
              '${switch ('${_products?['status'] ?? 'DRAFT'}') {
                'SUBMITTED' => 'Your products are in review.',
                'CHANGES_REQUESTED' => 'The organisers asked for changes to your products.',
                _ => 'Add what you will sell and send it for review.',
              }} You can pay for a stall once it is approved.',
          actionLabel: 'Open products',
          onAction: () => widget.onOpen('products'),
        ),
      if (_needsFssai)
        NoticeCard(
          title: 'FSSAI number needed first',
          message: 'Food and drink vendors must add their 14-digit FSSAI number before booking.',
          actionLabel: 'Add FSSAI number',
          onAction: widget.onEdit,
        ),
      if (all.isEmpty)
        const EmptyState(
          icon: Icons.storefront_outlined,
          title: 'No stalls on sale right now',
          message:
              'You will get a notification when the organisers release stalls.',
        )
      else ...[
        Wrap(
          spacing: 8,
          children: [
            for (final f in {
              'eligible': 'Open to my category',
              'size': 'My category and size',
              'all': 'All released (${all.length})',
            }.entries)
              ChoiceChip(
                label: Text(f.value),
                selected: _filter == f.key,
                onSelected: (_) => setState(() => _filter = f.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          const EmptyState(
            icon: Icons.filter_alt_outlined,
            title: 'No stalls match this filter',
            message: 'Try another filter.',
          ),
      ],
      for (final s in shown) _stallCard(s),
    ];
  }

  /// Stalls the vendor can buy come first, then those in the size they asked for.
  int _rank(Json s) =>
      (s['eligible'] != false ? 0 : 2) +
      (s['matchesRequestedSize'] == true ? 0 : 1);

  Widget _stallCard(Json s) {
    final text = Theme.of(context).textTheme;
    final eligible = s['eligible'] != false;
    final reserved = '${s['allowedCategory'] ?? ''}';
    final facts = [
      s['expoZone'],
      s['stallSize'],
      if ('${s['moveInSlot'] ?? ''}'.isNotEmpty) 'Move in ${s['moveInSlot']}',
    ].where((f) => f != null && '$f'.isNotEmpty);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Stall ${s['stallNumber'] ?? ''}',
                    style: text.titleMedium,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatInr(
                        ((s['fee'] as num?) ?? 0) +
                            (_needsPower ? ((s['powerFee'] as num?) ?? 0) : 0),
                      ),
                      style: text.titleMedium,
                    ),
                    Text(
                      _needsPower && s['powerFee'] != null
                          ? 'incl. power & GST'
                          : 'incl. GST',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(facts.join(' · '), style: text.bodySmall),
            const SizedBox(height: 8),
            Text(
              reserved.isEmpty
                  ? 'Open to all vendor categories'
                  : 'Reserved for ${vendorCategoryLabel(reserved)}',
            ),
            if ('${s['notes'] ?? ''}'.isNotEmpty) Text('${s['notes']}'),
            if (s['matchesRequestedSize'] == true)
              const Text('This is the size you asked for.'),
            if (_needsPower && s['powerFee'] == null)
              Text(
                'No power point at this stall. Pick one with power, or untick "Electricity needed" on your profile.',
                style: TextStyle(color: AppTheme.warningOrange),
              )
            else if (s['powerFee'] != null)
              Text(
                'Power point available (+${formatInr(s['powerFee'] as num)})',
              ),
            if (eligible) ...[
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed:
                    _needsFssai ||
                        _paying ||
                        !_canPay ||
                        (_needsPower && s['powerFee'] == null)
                    ? null
                    : () => _buy(s),
                child: Text(
                  s['heldByMe'] == true ? 'Finish payment' : 'Pay and book',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ payments

  List<Widget> _paymentsView() {
    if (_orders.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'No payments yet',
          message:
              'Your stall payment will appear here after you book a stall.',
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          'Stall fees include 18% GST. Keep the payment ID for any query with the expo desk.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
      for (final o in _orders) _orderCard(o),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: widget.onSupport,
          child: const Text('Ask about a payment'),
        ),
      ),
    ];
  }

  Widget _orderCard(Json o) {
    final status = '${o['status']}';
    final amount = intOf(o['amount']);
    final gst = o['gstAmount'];
    final zone = '${o['expoZone'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              switch (status) {
                'PAID' => 'Paid',
                'REFUND_DUE' => 'Refund due',
                'REFUNDED' => 'Refunded',
                _ => 'Not completed',
              },
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: switch (status) {
                  'PAID' => AppTheme.successGreen,
                  'REFUND_DUE' => AppTheme.warningOrange,
                  _ => AppTheme.slateMuted,
                },
              ),
            ),
            Text(
              '${formatInr(amount)} for stall ${o['stallNumber'] ?? ''}${zone.isEmpty ? '' : ', $zone'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (status == 'REFUND_DUE') ...[
              const SizedBox(height: 4),
              Text(
                '${filled(o['failureReason'], 'The stall could not be confirmed.')} The organisers refund it in full to the original payment method.',
              ),
            ],
            const SizedBox(height: 8),
            FactRows([
              if (gst is num) ...[
                ('Taxable value', formatInr(amount - gst)),
                ('GST (18%)', formatInr(gst)),
              ],
              ('Paid on', formatInstant(o['paidAt'])),
              ('Receipt', o['receipt']),
              ('Payment ID', o['providerPaymentId']),
              ('Method', o['method']),
              if (status == 'REFUNDED') ...[
                ('Refunded on', formatInstant(o['refundedAt'])),
                ('Refund reference', o['refundReference']),
              ],
            ]),
          ],
        ),
      ),
    );
  }
}
