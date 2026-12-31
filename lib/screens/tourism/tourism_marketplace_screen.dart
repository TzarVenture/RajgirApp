import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/registration_guard.dart';
import '../../core/utils/tourism.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'tourism_package_screen.dart';
import 'trip_voucher_screen.dart';
import 'visitor_guide.dart';

/// Stays, packages, transport and tours from local partners, the guest's own bookings and the
/// visitor guide (tabs 0, 1 and 2).
class TourismMarketplaceScreen extends StatefulWidget {
  final int initialTab;
  const TourismMarketplaceScreen({super.key, this.initialTab = 0});

  @override
  State<TourismMarketplaceScreen> createState() =>
      _TourismMarketplaceScreenState();
}

class _TourismMarketplaceScreenState extends State<TourismMarketplaceScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  late final TabController _tabCtrl;
  late final Razorpay _razorpay;

  List<Json>? _packages;
  List<Json>? _bookings;
  String? _packagesError;
  String? _bookingsError;
  Object? _startLine;
  TourismFilters _filters = const TourismFilters();
  bool _runnerDiscount = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaySuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPayError);
    _loadPackages();
    _loadBookings();
    _loadDiscount();
    _loadStartLine();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadPackages() async {
    try {
      final rows = await _api.getTourismPackages();
      if (mounted) {
        setState(() {
          _packages = rows;
          _packagesError = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _packagesError = errorText(e));
    }
  }

  Future<void> _loadBookings() async {
    try {
      final rows = await _api.getMyTourismBookings();
      if (mounted) {
        setState(() {
          _bookings = rows;
          _bookingsError = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _bookingsError = errorText(e));
    }
  }

  /// Runners with a paid registration get the runner price. Only for the preview: the server decides.
  Future<void> _loadDiscount() async {
    try {
      final me = await _api.getRunnerMeOverview();
      final paid = me.registrations.any((r) => r.paymentStatus == 'CONFIRMED');
      if (mounted) setState(() => _runnerDiscount = paid);
    } catch (_) {
      // Not a runner: no discount to show.
    }
  }

  Future<void> _loadStartLine() async {
    try {
      final meta = await _api.getTourismMeta();
      if (mounted) setState(() => _startLine = meta['startLine']);
    } catch (_) {
      // Only a map link: the page works without it.
    }
  }

  Future<void> _tell(String title, String message) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );

  // ------------------------------------------------------------------ payment

  Future<void> _pay(Json booking) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final order = await _api.createTourismOrder('${booking['id']}');
      final key = '${order['keyId'] ?? order['key'] ?? ''}';
      final orderId = '${order['orderId'] ?? order['id'] ?? ''}';
      if (key.isEmpty || orderId.isEmpty) {
        throw ApiException(message: 'Could not start the payment.');
      }
      final prefill = (order['prefill'] as Map?) ?? const {};
      _razorpay.open({
        'key': key,
        'amount': order['amountPaise'] ?? order['amount'] ?? 0,
        'currency': order['currency'] ?? 'INR',
        'name': 'Rajgir Marathon Tourism',
        'description': '${booking['packageTitle'] ?? 'Booking'}',
        'order_id': orderId,
        'prefill': {
          'name': prefill['name'] ?? '',
          'email': prefill['email'] ?? '',
          'contact': prefill['contact'] ?? '',
        },
        'theme': {'color': '#E31B23'},
      });
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(
          context,
          errorText(e, 'Could not start the payment.'),
          error: true,
        );
      }
    }
  }

  Future<void> _onPaySuccess(PaymentSuccessResponse res) async {
    if (!mounted) return;
    ({String title, String text})? refund;
    try {
      final result = await _api.verifyTourismPayment(
        orderId: res.orderId ?? '',
        paymentId: res.paymentId ?? '',
        signature: res.signature ?? '',
      );
      if (result['status'] == 'CONFIRMED') {
        if (mounted) showSnack(context, 'Payment received. You are booked.');
      } else {
        refund = (
          title: 'Payment will be refunded',
          text: result['message'] as String? ?? 'This booking could not be confirmed; you will be refunded in full.',
        );
      }
    } catch (e) {
      if (mounted) {
        // The money may have been taken, so never tell the guest to simply pay again.
        showSnack(
          context,
          '${errorText(e, 'We could not confirm the payment yet.')} If money was deducted, wait a few minutes and refresh before paying again.',
          error: true,
        );
      }
    }
    if (refund != null && mounted) await _tell(refund.title, refund.text);
    if (mounted) {
      setState(() => _busy = false);
      await _loadBookings();
    }
  }

  void _onPayError(PaymentFailureResponse res) {
    if (!mounted) return;
    setState(() => _busy = false);
    showSnack(
      context,
      res.code == Razorpay.PAYMENT_CANCELLED
          ? 'Payment cancelled. Your booking is still held until the deadline.'
          : 'The payment did not go through. You can try again.',
      error: true,
    );
  }

  // ------------------------------------------------------------------ booking actions

  Future<void> _cancel(Json b) async {
    final paid = b['status'] == 'CONFIRMED';
    final policy = '${b['cancellationPolicy'] ?? ''}';
    final reason = await askText(
      context,
      title: paid ? 'Cancel this booking?' : 'Cancel this request?',
      message: paid
          ? 'This booking is paid. The refund follows the partner\'s cancellation policy and is sent by the organisers.${policy.isEmpty ? '' : '\n\n$policy'}'
          : 'Nothing has been charged.',
      label: 'Reason (optional)',
      submit: paid ? 'Cancel booking' : 'Cancel request',
    );
    if (reason == null || !mounted) return;
    var refundDue = false;
    if (await runWithSnack(context, () async {
      refundDue = await _api.cancelMyTourismBooking('${b['id']}', note: reason);
    })) {
      if (!mounted) return;
      showSnack(
        context,
        refundDue
            ? 'Your booking is cancelled. The organisers will refund you as per the cancellation policy.'
            : 'Cancelled. Nothing was charged.',
      );
      await _loadBookings();
    }
  }

  Future<void> _review(Json b) async {
    final old = b['review'] as Map?;
    final result = await showAppSheet<({int rating, String comment})>(
      context,
      title: old == null ? 'How was it?' : 'Edit your review',
      builder: (_) => _ReviewForm(
        rating: (old?['rating'] as num?)?.toInt() ?? 0,
        comment: '${old?['comment'] ?? ''}',
      ),
    );
    if (result == null || !mounted) return;
    if (await runWithSnack(
      context,
      () => _api.reviewTourismBooking(
        '${b['id']}',
        rating: result.rating,
        comment: result.comment,
      ),
      success: 'Thank you for your review.',
    )) {
      await _loadBookings();
    }
  }

  void _voucher(Json b) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => TripVoucherScreen(booking: b)),
  );

  Future<void> _open(Json p) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            TourismPackageScreen(package: p, runnerDiscount: _runnerDiscount),
      ),
    );
    if (sent == true && mounted) {
      showSnack(context, 'Request sent. You pay once the partner accepts.');
      _tabCtrl.animateTo(1);
      await _loadBookings();
    }
  }

  Future<void> _openFilters() async {
    final result = await showAppSheet<TourismFilters>(
      context,
      title: 'Filter and sort',
      builder: (_) => _FilterForm(initial: _filters),
    );
    if (result != null && mounted) setState(() => _filters = result);
  }

  // ------------------------------------------------------------------ view

  @override
  Widget build(BuildContext context) {
    final count = _bookings?.length ?? 0;
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Stays and tours'),
        bottom: TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            const Tab(text: 'Explore'),
            Tab(text: count == 0 ? 'My bookings' : 'My bookings ($count)'),
            const Tab(text: 'Visitor guide'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [_exploreTab(), _bookingsTab(), const VisitorGuide()],
      ),
    );
  }

  Widget _page({
    required Future<void> Function() onRefresh,
    required List<Widget> children,
  }) => RefreshIndicator(
    onRefresh: onRefresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: children,
    ),
  );

  Widget _exploreTab() {
    final all = _packages;
    if (all == null) {
      return _packagesError == null
          ? const SkeletonList(height: 160)
          : _page(
              onRefresh: _loadPackages,
              children: [
                ErrorState(message: _packagesError!, onRetry: _loadPackages),
              ],
            );
    }
    final rows = filterPackages(all, _filters);
    final kinds = tourismKinds.entries.where(
      (k) => all.any((p) => p['kind'] == k.key),
    );
    return _page(
      onRefresh: _loadPackages,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 150),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(18),
          alignment: Alignment.bottomLeft,
          decoration: BoxDecoration(
            color: const Color(0xFF15151B),
            borderRadius: BorderRadius.circular(AppTheme.rXl - 4),
            image: const DecorationImage(
              image: AssetImage('assets/images/tile-valley.jpg'),
              fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(
                Color(0x99100A0C),
                BlendMode.darken,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Stay in Rajgir',
                style: TextStyle(
                  fontFamily: AppTheme.displayFamily,
                  fontSize: 24,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                  color: Colors.white,
                ),
              ),
              Text(
                '${all.length} stays, tours and transfers for race weekend',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xD9FFFFFF)),
              ),
            ],
          ),
        ),
        if (all.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.tune_rounded, size: 16),
                  label: Text(
                    _filters.activeCount == 0
                        ? 'Filters'
                        : 'Filters (${_filters.activeCount})',
                  ),
                  onPressed: _openFilters,
                ),
                for (final k in [
                  const MapEntry<String?, String>(null, 'All'),
                  ...kinds,
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(k.value),
                      selected: _filters.kind == k.key,
                      onSelected: (_) =>
                          setState(() => _filters = _filters.withKind(k.key)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (all.isEmpty)
          const EmptyState(
            icon: Icons.hotel_outlined,
            title: 'No stays or tours yet',
            message: 'Local partners are adding their offers. Check back soon.',
          )
        else if (rows.isEmpty)
          EmptyState(
            icon: Icons.search_off_rounded,
            title: 'Nothing matches these filters',
            actionLabel: 'Clear filters',
            onAction: () => setState(() => _filters = const TourismFilters()),
          ),
        for (final p in rows)
          TourismPackageCard(package: p, onTap: () => _open(p)),
        StartLineLink(startLine: _startLine),
        if (AuthProvider().currentUser?.role == null)
          TextButton(
            onPressed: () => RegistrationGuard.openGroupPartnerRegistration(
              context,
              initialTrack: 'tourism',
            ),
            child: const Text('Own a hotel or run tours? Become a partner'),
          ),
      ],
    );
  }

  Widget _bookingsTab() {
    final rows = _bookings;
    if (rows == null && _bookingsError == null) return const SkeletonList();
    return _page(
      onRefresh: _loadBookings,
      children: [
        if (_bookingsError != null)
          ErrorState(message: _bookingsError!, onRetry: _loadBookings)
        else if (rows!.isEmpty)
          EmptyState(
            icon: Icons.luggage_outlined,
            title: 'No bookings yet',
            message: 'Find a place to stay for race weekend.',
            actionLabel: 'Explore stays',
            onAction: () => _tabCtrl.animateTo(0),
          )
        else
          for (final b in rows) _bookingCard(b),
      ],
    );
  }

  Widget _bookingCard(Json b) {
    final text = Theme.of(context).textTheme;
    final status = '${b['status']}';
    final payBy = formatInstant(b['payBy']);
    final respondBy = formatInstant(b['respondBy']);
    final note = '${b['partnerNote'] ?? ''}';
    final reason = '${b['cancelReason'] ?? ''}';
    final image = '${b['imageUrl'] ?? ''}';
    final policy = '${b['cancellationPolicy'] ?? ''}';
    final discount = (b['discountPct'] as num?)?.toInt() ?? 0;
    final guests = (b['guests'] as num?)?.toInt() ?? 0;
    final contact = b['partnerContact'];
    final payment = b['payment'] as Map?;
    final reference = payment?['refundReference'];
    final refund = switch (b['refundStatus']) {
      'DUE' => 'A refund is being processed by the organisers. Banks take 5 to 7 working days once it is sent.',
      'REFUNDED' => 'Refunded${reference == null ? '' : ' (ref $reference)'}.',
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image.isNotEmpty) TourismPhoto(url: image),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    bookingStatusLabels[status] ?? status,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: switch (status) {
                        'CONFIRMED' || 'CHECKED_IN' => AppTheme.successGreen,
                        'REQUESTED' ||
                        'AWAITING_PAYMENT' => AppTheme.warningOrange,
                        _ => AppTheme.slateMuted,
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${b['packageTitle'] ?? 'Booking'}',
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '${b['partnerName'] ?? ''}',
                      '${b['location'] ?? ''}',
                      if (b['reference'] != null) 'Ref ${b['reference']}',
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(bookingDates(b)),
                  Text(
                    [
                      bookedUnits(b),
                      if (b['kind'] == 'STAY' && guests > 0)
                        '$guests guest${guests == 1 ? '' : 's'}',
                      '${formatInr((b['totalInr'] as num?) ?? 0)}${discount > 0 ? ' ($discount% runner discount included)' : ''}',
                    ].join(' · '),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    guestNextStep(status),
                    style: const TextStyle(fontSize: 14),
                  ),
                  if (status == 'REQUESTED' && respondBy.isNotEmpty)
                    Text(
                      'Partner answers by $respondBy.',
                      style: text.bodySmall,
                    ),
                  if (status == 'AWAITING_PAYMENT' && payBy.isNotEmpty)
                    Text(
                      'Pay by $payBy.',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                  if (note.isNotEmpty) Text('Note from the partner: $note'),
                  if (reason.isNotEmpty && status == 'CANCELLED')
                    Text('Reason: $reason'),
                  if (refund.isNotEmpty) Text(refund),
                  if (status == 'CONFIRMED' && policy.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Cancellation: $policy', style: text.bodySmall),
                  ],
                  if (contact is Map)
                    Wrap(
                      children: [
                        for (final (scheme, value, icon) in [
                          ('tel', contact['phone'], Icons.call_outlined),
                          (
                            'mailto',
                            contact['email'],
                            Icons.mail_outline_rounded,
                          ),
                        ])
                          if ('${value ?? ''}'.isNotEmpty)
                            TextButton.icon(
                              onPressed: () => launchUrl(
                                Uri(scheme: scheme, path: '$value'),
                              ),
                              icon: Icon(icon, size: 18),
                              label: Text('$value'),
                            ),
                      ],
                    ),
                  if (b['review'] is Map) _ownReview(b),
                  if (status == 'AWAITING_PAYMENT') ...[
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _busy ? null : () => _pay(b),
                      child: Text(
                        'Pay ${formatInr((b['totalInr'] as num?) ?? 0)}',
                      ),
                    ),
                  ],
                  Wrap(
                    children: [
                      if (b['hasVoucher'] == true || payment != null)
                        TextButton(
                          onPressed: () => _voucher(b),
                          child: Text(
                            b['hasVoucher'] == true
                                ? 'Voucher and receipt'
                                : 'Payment receipt',
                          ),
                        ),
                      if (b['packageId'] != null)
                        TextButton(
                          onPressed: () => _open({
                            'id': b['packageId'],
                            'kind': b['kind'],
                            'title': b['packageTitle'],
                          }),
                          child: const Text('See the offer'),
                        ),
                      if (b['canReview'] == true &&
                          (b['review'] as Map?)?['hidden'] != true)
                        TextButton(
                          onPressed: () => _review(b),
                          child: Text(
                            b['review'] == null
                                ? 'Write a review'
                                : 'Edit review',
                          ),
                        ),
                      if (canGuestCancel(b))
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.slateMuted,
                          ),
                          onPressed: () => _cancel(b),
                          child: Text(
                            status == 'CONFIRMED'
                                ? 'Cancel booking'
                                : 'Cancel request',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ownReview(Json b) {
    final small = Theme.of(context).textTheme.bodySmall;
    final review = b['review'] as Map;
    final comment = '${review['comment'] ?? ''}';
    final hiddenReason = '${review['hiddenReason'] ?? ''}';
    final reply = '${review['partnerReply'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your review', style: small),
          StarRow(rating: (review['rating'] as num?)?.round() ?? 0),
          if (comment.isNotEmpty) Text(comment),
          if (review['hidden'] == true)
            Text(
              'Removed by the organisers.${hiddenReason.isEmpty ? '' : ' Reason: $hiddenReason'}',
              style: small,
            ),
          if (reply.isNotEmpty &&
              (review['replies'] as List? ?? const []).isEmpty)
            Text(
              '${b['partnerName'] ?? 'Partner'} replied: $reply',
              style: small,
            ),
          ReviewReplies(review: review),
          if (review['hidden'] != true && review['id'] != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () async {
                  final text = await askText(
                    context,
                    title: 'Reply in this conversation',
                    label: 'Your reply',
                    submit: 'Send',
                    min: 1,
                    max: 1000,
                  );
                  if (text == null || !mounted) return;
                  if (await runWithSnack(
                    context,
                    () => _api.replyTourismReview('${review['id']}', text),
                    success: 'Reply posted.',
                  )) {
                    _loadBookings();
                  }
                },
                child: const Text('Reply'),
              ),
            ),
          if (review['id'] != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: AppTheme.errorRed),
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    title: 'Delete your review?',
                    message: 'Your rating, comment and the replies to it will be removed.',
                    confirm: 'Delete',
                  );
                  if (!ok || !mounted) return;
                  if (await runWithSnack(
                    context,
                    () => _api.deleteTourismReview('${review['id']}'),
                    success: 'Review deleted.',
                  )) {
                    _loadBookings();
                  }
                },
                child: const Text('Delete review'),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterForm extends StatefulWidget {
  final TourismFilters initial;
  const _FilterForm({required this.initial});

  @override
  State<_FilterForm> createState() => _FilterFormState();
}

class _FilterFormState extends State<_FilterForm> {
  late String _sort = widget.initial.sort;
  late int? _price = widget.initial.maxPrice;
  late int? _km = widget.initial.maxDistanceKm;
  late String? _date = widget.initial.date;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final old = parseDay(_date);
    final picked = await showDatePicker(
      context: context,
      firstDate: old != null && old.isBefore(today) ? old : today,
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDate: old == null ? null : DateTime(old.year, old.month, old.day),
      helpText: 'Available on',
    );
    if (picked != null && mounted) setState(() => _date = dayKey(picked));
  }

  late final _amenities = {...widget.initial.amenities};

  Widget _choices<T>(
    String title,
    Map<T, String> options,
    T value,
    ValueChanged<T> onChanged,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      Wrap(
        spacing: 8,
        children: [
          for (final o in options.entries)
            ChoiceChip(
              label: Text(o.value),
              selected: value == o.key,
              onSelected: (_) => setState(() => onChanged(o.key)),
            ),
        ],
      ),
      const SizedBox(height: 16),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _choices('Sort by', tourismSorts, _sort, (v) => _sort = v),
      _choices<int?>(
        'Price up to',
        const {
          null: 'Any',
          1000: '₹1,000',
          2500: '₹2,500',
          5000: '₹5,000',
          10000: '₹10,000',
        },
        _price,
        (v) => _price = v,
      ),
      _choices<int?>(
        'Distance from the start line',
        const {null: 'Any', 2: '2 km', 5: '5 km', 10: '10 km', 25: '25 km'},
        _km,
        (v) => _km = v,
      ),
      Text('Available on', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(_date == null ? 'Any date' : formatDay(_date)),
            ),
          ),
          if (_date != null)
            IconButton(
              tooltip: 'Any date',
              onPressed: () => setState(() => _date = null),
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text('Facilities', style: Theme.of(context).textTheme.titleMedium),
      Wrap(
        spacing: 8,
        children: [
          for (final a in tourismAmenities.entries)
            FilterChip(
              label: Text(a.value),
              selected: _amenities.contains(a.key),
              onSelected: (on) => setState(
                () => on ? _amenities.add(a.key) : _amenities.remove(a.key),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      ElevatedButton(
        onPressed: () => Navigator.pop(
          context,
          TourismFilters(
            kind: widget.initial.kind,
            date: _date,
            maxPrice: _price,
            maxDistanceKm: _km,
            amenities: _amenities,
            sort: _sort,
          ),
        ),
        child: const Text('Show results'),
      ),
      TextButton(
        onPressed: () =>
            Navigator.pop(context, TourismFilters(kind: widget.initial.kind)),
        child: const Text('Clear filters'),
      ),
    ],
  );
}

class _ReviewForm extends StatefulWidget {
  final int rating;
  final String comment;
  const _ReviewForm({required this.rating, required this.comment});

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late int _rating = widget.rating;
  late final _comment = TextEditingController(text: widget.comment);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: StarRow(
          rating: _rating,
          onChanged: (v) => setState(() => _rating = v),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _comment,
        minLines: 3,
        maxLines: 6,
        maxLength: 1000,
        decoration: const InputDecoration(
          labelText: 'What should other runners know? (optional)',
          helperText: 'Shown publicly with your first name.',
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 12),
      ElevatedButton(
        onPressed: _rating == 0
            ? null
            : () => Navigator.pop(context, (
                rating: _rating,
                comment: _comment.text.trim(),
              )),
        child: const Text('Save review'),
      ),
    ],
  );
}
