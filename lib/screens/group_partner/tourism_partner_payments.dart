import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_theme.dart';
import '../../core/utils/tourism.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

/// Payment ledger & revenue tab for `TOURISM_PARTNER`, matching the website's
/// `/dashboard/tourism/payments` (`PartnerPayments.tsx`).
class TourismPartnerPaymentsView extends StatefulWidget {
  final List<Json> bookings;
  const TourismPartnerPaymentsView({super.key, required this.bookings});

  @override
  State<TourismPartnerPaymentsView> createState() =>
      _TourismPartnerPaymentsViewState();
}

enum _PayFilter { all, pending, paid, refundDue, refunded, cancelled }

class _TourismPartnerPaymentsViewState
    extends State<TourismPartnerPaymentsView> {
  _PayFilter _filter = _PayFilter.all;
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _exporting = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static Json? _paymentOf(Json b) =>
      (b['payment'] as Map?)?.cast<String, dynamic>();

  static _PayFilter _stateOf(Json b) {
    final pay = _paymentOf(b);
    final refundStatus = '${b['refundStatus'] ?? ''}';
    final payStatus = '${pay?['status'] ?? ''}';
    final status = '${b['status'] ?? ''}';
    if (refundStatus == 'REFUNDED' || payStatus == 'REFUNDED') {
      return _PayFilter.refunded;
    }
    if (refundStatus == 'DUE' || payStatus == 'REFUND_DUE') {
      return _PayFilter.refundDue;
    }
    if (payStatus == 'PAID' ||
        b['paidAt'] != null ||
        status == 'CONFIRMED' ||
        status == 'CHECKED_IN' ||
        status == 'NO_SHOW') {
      return _PayFilter.paid;
    }
    if (status == 'AWAITING_PAYMENT') return _PayFilter.pending;
    return _PayFilter.cancelled;
  }

  static (String, Color) _badgeOf(_PayFilter st) => switch (st) {
    _PayFilter.pending => ('Pending payment', AppTheme.warningOrange),
    _PayFilter.paid => ('Paid', AppTheme.successGreen),
    _PayFilter.refundDue => ('Refund due', AppTheme.errorRed),
    _PayFilter.refunded => ('Refunded', AppTheme.slateMuted),
    _PayFilter.cancelled => ('Cancelled / Unpaid', AppTheme.slateMuted),
    _PayFilter.all => ('All', AppTheme.obsidianHeadings),
  };

  static String _formatInstant(Object? raw) {
    final s = '$raw'.trim();
    if (s.isEmpty || raw == null) return '';
    final dt = DateTime.tryParse(s)?.toLocal();
    if (dt == null) return s;
    return DateFormat('d MMM yyyy, h:mm a').format(dt);
  }

  static String _formatDates(Json b) {
    final from = '${b['checkIn'] ?? b['startDate'] ?? ''}'.trim();
    final to = '${b['checkOut'] ?? b['endDate'] ?? ''}'.trim();
    final nights = (b['nights'] as num?)?.toInt();
    final fromDt = DateTime.tryParse(from)?.toLocal();
    final toDt = DateTime.tryParse(to)?.toLocal();
    if (fromDt != null && toDt != null) {
      final fmt = DateFormat('EEE, d MMM, yyyy');
      final base = '${fmt.format(fromDt)} → ${fmt.format(toDt)}';
      if (nights != null && nights > 0) {
        return '$base ($nights ${nights == 1 ? 'night' : 'nights'})';
      }
      return base;
    }
    if (fromDt != null) return DateFormat('EEE, d MMM, yyyy').format(fromDt);
    return '';
  }

  static num _amountOf(Json b) {
    final pay = _paymentOf(b);
    return (pay?['amountInr'] as num?) ?? (b['totalInr'] as num?) ?? 0;
  }

  static String _kindLabel(Object? kind) => switch ('$kind') {
    'STAY' => 'Stay package',
    'TOUR' => 'Tour',
    'TRANSFER' => 'Transfer',
    _ => '$kind'.replaceAll('_', ' '),
  };

  bool _matches(Json b, String q) {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return true;
    final pay = _paymentOf(b);
    final hay = [
      b['reference'],
      b['packageTitle'],
      b['guestName'],
      b['guestEmail'],
      b['guestPhone'],
      pay?['paymentId'],
      pay?['receipt'],
      pay?['method'],
    ].map((e) => '${e ?? ''}'.toLowerCase()).join(' ');
    return hay.contains(needle);
  }

  List<Json> get _relevant => widget.bookings
      .where(
        (b) =>
            '${b['status'] ?? ''}' != 'REQUESTED' ||
            _paymentOf(b) != null ||
            b['paidAt'] != null ||
            b['refundStatus'] != null,
      )
      .toList();

  Future<void> _exportCsv(List<Json> rows) async {
    if (rows.isEmpty || _exporting) return;
    setState(() => _exporting = true);
    try {
      final data = <List<dynamic>>[
        const [
          'Reference',
          'Package',
          'Kind',
          'Guest',
          'Dates',
          'Units',
          'Unit Price INR',
          'Discount %',
          'Booking Total INR',
          'Paid Amount INR',
          'Payment State',
          'Method',
          'Payment ID',
          'Paid At',
          'Refund Ref',
          'Refunded At',
        ],
        for (final b in rows)
          [
            b['reference'] ?? '',
            b['packageTitle'] ?? '',
            b['kind'] ?? '',
            b['guestName'] ?? '',
            _formatDates(b),
            b['units'] ?? '',
            b['unitPriceInr'] ?? '',
            b['discountPct'] ?? 0,
            b['totalInr'] ?? '',
            _paymentOf(b)?['amountInr'] ?? '',
            _badgeOf(_stateOf(b)).$1,
            _paymentOf(b)?['method'] ?? '',
            _paymentOf(b)?['paymentId'] ?? '',
            _paymentOf(b)?['paidAt'] ?? b['paidAt'] ?? '',
            _paymentOf(b)?['refundReference'] ?? '',
            _paymentOf(b)?['refundedAt'] ?? '',
          ],
      ];
      final csvText = '\uFEFF${const ListToCsvConverter().convert(data)}';
      final bytes = Uint8List.fromList(utf8.encode(csvText));
      final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'text/csv',
              name: 'tourism-payments-$date.csv',
            ),
          ],
          subject: 'Tourism payments export ($date)',
        ),
      );
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final relevant = _relevant;
    int count(_PayFilter f) => f == _PayFilter.all
        ? relevant.length
        : relevant.where((b) => _stateOf(b) == f).length;

    final filtered = relevant
        .where(
          (b) =>
              (_filter == _PayFilter.all || _stateOf(b) == _filter) &&
              _matches(b, _query),
        )
        .toList();

    final collected = relevant
        .where((b) => _stateOf(b) == _PayFilter.paid)
        .fold<num>(0, (s, b) => s + _amountOf(b));
    final pendingTotal = relevant
        .where((b) => _stateOf(b) == _PayFilter.pending)
        .fold<num>(0, (s, b) => s + _amountOf(b));
    final refundDueTotal = relevant
        .where((b) => _stateOf(b) == _PayFilter.refundDue)
        .fold<num>(0, (s, b) => s + _amountOf(b));

    final filters = [
      (_PayFilter.all, 'All (${count(_PayFilter.all)})'),
      (_PayFilter.pending, 'Pending payment (${count(_PayFilter.pending)})'),
      (_PayFilter.paid, 'Paid (${count(_PayFilter.paid)})'),
      (_PayFilter.refundDue, 'Refund due (${count(_PayFilter.refundDue)})'),
      (_PayFilter.refunded, 'Refunded (${count(_PayFilter.refunded)})'),
      (
        _PayFilter.cancelled,
        'Cancelled / Unpaid (${count(_PayFilter.cancelled)})',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.crimsonSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Visitor Stays & Experiences',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.crimsonPrimary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Payments & Revenue',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Track collected payments, net revenue, pending checkouts, refunds and payment trends across all your listings.',
          style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _kpiTile(
                label: 'Collected',
                value: formatInr(collected),
                hint: '${count(_PayFilter.paid)} paid',
                selected: _filter == _PayFilter.paid,
                accent: AppTheme.successGreen,
                onTap: () => setState(
                  () => _filter = _filter == _PayFilter.paid
                      ? _PayFilter.all
                      : _PayFilter.paid,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _kpiTile(
                label: 'Pending',
                value: formatInr(pendingTotal),
                hint: '${count(_PayFilter.pending)} awaiting',
                selected: _filter == _PayFilter.pending,
                accent: AppTheme.warningOrange,
                onTap: () => setState(
                  () => _filter = _filter == _PayFilter.pending
                      ? _PayFilter.all
                      : _PayFilter.pending,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _kpiTile(
                label: 'Refund due',
                value: formatInr(refundDueTotal),
                hint: '${count(_PayFilter.refundDue)} open',
                selected: _filter == _PayFilter.refundDue,
                accent: AppTheme.errorRed,
                onTap: () => setState(
                  () => _filter = _filter == _PayFilter.refundDue
                      ? _PayFilter.all
                      : _PayFilter.refundDue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (key, label) in filters)
                    ChoiceChip(
                      label: Text(label),
                      selected: _filter == key,
                      showCheckmark: false,
                      selectedColor: AppTheme.obsidianHeadings,
                      side: BorderSide(
                        color: _filter == key
                            ? AppTheme.obsidianHeadings
                            : AppTheme.borderLight,
                        width: 1,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _filter == key
                            ? Colors.white
                            : AppTheme.charcoalBody,
                      ),
                      onSelected: (_) => setState(() => _filter = key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Ref, guest, payment ID…',
                        isDense: true,
                        prefixIcon: const Icon(Icons.search_rounded, size: 19),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: filtered.isEmpty || _exporting
                        ? null
                        : () => _exportCsv(filtered),
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: Text(_exporting ? 'Exporting…' : 'CSV'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          const EmptyState(
            icon: Icons.credit_card_outlined,
            title: 'No payment records match',
            message:
                'Pending payments, completed payments, refunds and cancelled unpaid bookings appear here.',
          )
        else
          for (final b in filtered) _paymentCard(b),
      ],
    );
  }

  Widget _paymentCard(Json b) {
    final text = Theme.of(context).textTheme;
    final st = _stateOf(b);
    final badge = _badgeOf(st);
    final pay = _paymentOf(b);
    final amount = _amountOf(b);
    final units = (b['units'] as num?)?.toInt() ?? 1;
    final unitPrice = (b['unitPriceInr'] as num?) ?? 0;
    final discountPct = (b['discountPct'] as num?) ?? 0;
    final dates = _formatDates(b);
    final paidAt = _formatInstant(pay?['paidAt'] ?? b['paidAt']);
    final createdAt = _formatInstant(b['createdAt']);
    final refundedAt = _formatInstant(pay?['refundedAt']);
    final cancelledAt = _formatInstant(b['cancelledAt']);
    final payBy = _formatInstant(b['payBy']);
    final guestContact = '${b['guestEmail'] ?? b['guestPhone'] ?? ''}'.trim();
    final payId = '${pay?['paymentId'] ?? ''}'.trim();
    final method = '${pay?['method'] ?? ''}'.trim();
    final refundRef = '${pay?['refundReference'] ?? ''}'.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        onTap: () => _showPaymentDetail(b),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${b['reference'] ?? ''}',
                        style: text.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${b['packageTitle'] ?? 'Package'}',
                        style: text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (dates.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '${_kindLabel(b['kind'])} · $dates',
                          style: text.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatInr(amount),
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '$units × ${formatInr(unitPrice)}${discountPct > 0 ? ' · $discountPct% off' : ''}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusPill(badge.$1, color: badge.$2),
                if (st == _PayFilter.pending && payBy.isNotEmpty)
                  Text('Due by $payBy', style: text.bodySmall),
                if (refundRef.isNotEmpty)
                  Text(
                    'Ref: $refundRef',
                    style: text.bodySmall?.copyWith(fontFamily: 'monospace'),
                  ),
              ],
            ),
            const Divider(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('GUEST', style: _metaLabel),
                      const SizedBox(height: 2),
                      Text(
                        '${b['guestName'] ?? '—'}',
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        guestContact.isNotEmpty
                            ? guestContact
                            : 'Shared after acceptance',
                        style: text.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PAYMENT ID / METHOD', style: _metaLabel),
                      const SizedBox(height: 2),
                      Text(
                        payId.isNotEmpty ? payId : '—',
                        style: text.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: AppTheme.obsidianHeadings,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        method.isNotEmpty
                            ? method.toUpperCase()
                            : (st == _PayFilter.pending
                                  ? 'PENDING CHECKOUT'
                                  : '—'),
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 2,
              children: [
                if (paidAt.isNotEmpty)
                  Text('Paid $paidAt', style: text.bodySmall)
                else if (createdAt.isNotEmpty)
                  Text('Created $createdAt', style: text.bodySmall),
                if (refundedAt.isNotEmpty)
                  Text('Refunded $refundedAt', style: text.bodySmall),
                if (cancelledAt.isNotEmpty)
                  Text('Cancelled $cancelledAt', style: text.bodySmall),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'Tap for receipt details ›',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.crimsonPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpiTile({
    required String label,
    required String value,
    required String hint,
    required bool selected,
    required Color accent,
    required VoidCallback onTap,
  }) => StatusCard(
    onTap: onTap,
    padding: const EdgeInsets.all(12),
    border: Border.all(
      color: selected ? accent : AppTheme.borderLight,
      width: 1.2,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? accent : AppTheme.slateMuted,
          ),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: AppTheme.display(20, height: 1.1)),
        ),
        const SizedBox(height: 2),
        Text(
          hint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: AppTheme.slateMuted),
        ),
      ],
    ),
  );

  void _showPaymentDetail(Json b) {
    final st = _stateOf(b);
    final badge = _badgeOf(st);
    final pay = _paymentOf(b);
    final amount = _amountOf(b);
    final units = (b['units'] as num?)?.toInt() ?? 1;
    final unitPrice = (b['unitPriceInr'] as num?) ?? 0;
    final discountPct = (b['discountPct'] as num?) ?? 0;
    final payId = '${pay?['paymentId'] ?? ''}'.trim();
    final receipt = '${pay?['receipt'] ?? ''}'.trim();
    final method = '${pay?['method'] ?? ''}'.trim();
    final refundRef = '${pay?['refundReference'] ?? ''}'.trim();
    final guestEmail = '${b['guestEmail'] ?? ''}'.trim();
    final guestPhone = '${b['guestPhone'] ?? ''}'.trim();
    final dates = _formatDates(b);
    final paidAt = _formatInstant(pay?['paidAt'] ?? b['paidAt']);
    final createdAt = _formatInstant(b['createdAt']);
    final refundedAt = _formatInstant(pay?['refundedAt']);
    final cancelledAt = _formatInstant(b['cancelledAt']);
    final payBy = _formatInstant(b['payBy']);

    Widget row(String k, String v, {bool mono = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.slateMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: TextStyle(
                fontSize: 13.5,
                fontFamily: mono ? 'monospace' : null,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ),
        ],
      ),
    );

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Payment receipt',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  StatusPill(badge.$1, color: badge.$2),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                formatInr(amount),
                style: AppTheme.display(30, height: 1.1),
              ),
              const SizedBox(height: 2),
              Text(
                '${b['packageTitle'] ?? 'Package'} · ${_kindLabel(b['kind'])}',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              if (dates.isNotEmpty)
                Text(dates, style: Theme.of(ctx).textTheme.bodySmall),
              const Divider(height: 24),
              row('Booking ref', '${b['reference'] ?? '—'}', mono: true),
              row('Guest', '${b['guestName'] ?? '—'}'),
              if (guestEmail.isNotEmpty) row('Email', guestEmail),
              if (guestPhone.isNotEmpty) row('Phone', guestPhone),
              row(
                'Breakdown',
                '$units × ${formatInr(unitPrice)}${discountPct > 0 ? ' · $discountPct% off' : ''}',
              ),
              if (payId.isNotEmpty) row('Payment ID', payId, mono: true),
              if (receipt.isNotEmpty) row('Receipt', receipt, mono: true),
              if (method.isNotEmpty) row('Method', method.toUpperCase()),
              if (refundRef.isNotEmpty)
                row('Refund ref', refundRef, mono: true),
              if (paidAt.isNotEmpty) row('Paid at', paidAt),
              if (createdAt.isNotEmpty) row('Created at', createdAt),
              if (st == _PayFilter.pending && payBy.isNotEmpty)
                row('Due by', payBy),
              if (refundedAt.isNotEmpty) row('Refunded at', refundedAt),
              if (cancelledAt.isNotEmpty) row('Cancelled at', cancelledAt),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (payId.isNotEmpty) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: payId));
                          Navigator.pop(ctx);
                          showSnack(context, 'Payment ID copied.');
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Copy ID'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle get _metaLabel => TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
    color: AppTheme.slateMuted,
  );
}
