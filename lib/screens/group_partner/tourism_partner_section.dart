import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../tourism/tourism_package_screen.dart';
import 'portal_parts.dart';
import 'tourism_partner_payments.dart';

/// The tourism partner's tools: verification, packages, guest bookings and reviews.
class TourismPartnerPortalSection extends StatefulWidget {
  /// `overview`, `packages`, `bookings` or `reviews`.
  final String section;
  final Json profile;

  /// Changes when the dashboard was loaded again.
  final int version;
  final VoidCallback onEdit;
  final ValueChanged<String> onOpen;
  const TourismPartnerPortalSection({
    super.key,
    required this.section,
    required this.profile,
    required this.version,
    required this.onEdit,
    required this.onOpen,
  });

  @override
  State<TourismPartnerPortalSection> createState() =>
      _TourismPartnerPortalSectionState();
}

const _bookingGroups = {
  'action': ('Needs your reply', {'REQUESTED'}),
  'upcoming': ('Accepted and confirmed', {'AWAITING_PAYMENT', 'CONFIRMED'}),
  'past': (
    'Past and closed',
    {'CHECKED_IN', 'NO_SHOW', 'DECLINED', 'CANCELLED', 'EXPIRED'},
  ),
};

class _TourismPartnerPortalSectionState
    extends State<TourismPartnerPortalSection> {
  final _api = ApiClient();
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _group;
  Json _details = const {};
  Json _reviews = const {};
  List<Json> _packages = const [];
  List<Json> _bookings = const [];

  /// Only approved partners can send packages for review.
  bool get _approved => widget.profile['status'] == 'approved';
  int _count(List<Json> rows, String status) =>
      rows.where((r) => r['status'] == status).length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TourismPartnerPortalSection old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait<Object>([
        _api.getTourismPartnerPackages(),
        _api.getTourismPartnerBookings(),
        _api.getTourismPartnerDetails(),
        _api.getTourismPartnerReviews(),
      ]);
      if (!mounted) return;
      setState(() {
        _packages = r[0] as List<Json>;
        _bookings = r[1] as List<Json>;
        _details = r[2] as Json;
        _reviews = r[3] as Json;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _do(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await runWithSnack(context, action, success: success);
    if (mounted) setState(() => _busy = false);
    if (ok && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SkeletonList(count: 2);
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        ...switch (widget.section) {
          'packages' => [
            const TabIntro(
              'Packages',
              subtitle: 'Stays, tours and transfers you offer to runners.',
            ),
            ..._packagesView(),
          ],
          'bookings' => [
            const TabIntro(
              'Bookings',
              subtitle: 'Reply to requests and track confirmed guests.',
            ),
            ..._bookingsView(),
          ],
          'payments' => [TourismPartnerPaymentsView(bookings: _bookings)],
          'reviews' => [
            const TabIntro(
              'Reviews',
              subtitle: 'What guests said about their stay.',
            ),
            ..._reviewsView(),
          ],
          _ => _overview(),
        },
      ],
    );
  }

  // ------------------------------------------------------------------ overview

  List<Widget> _overview() {
    final p = widget.profile;
    final waiting = _count(_bookings, 'REQUESTED');
    final inReview = _count(_packages, 'PENDING');
    return [
      if (!_approved) _approvalNotice(),
      if (waiting > 0)
        NoticeCard(
          tone: NoticeTone.info,
          title:
              '$waiting booking request${waiting == 1 ? '' : 's'} waiting for your reply',
          message: 'Requests expire if not answered within 48 hours.',
          actionLabel: 'Answer now',
          onAction: () => widget.onOpen('bookings'),
        ),
      CountGrid([
        (
          label: 'Live packages',
          value: '${_count(_packages, 'APPROVED')}',
          hint: inReview > 0 ? '$inReview in review' : 'On the tourism page',
          onTap: () => widget.onOpen('packages'),
        ),
        (
          label: 'Confirmed bookings',
          value: '${_count(_bookings, 'CONFIRMED')}',
          hint: 'Paid and upcoming',
          onTap: () => widget.onOpen('bookings'),
        ),
      ]),
      const SizedBox(height: 2),
      _verificationCard(),
      const SizedBox(height: 12),
      FactsCard(
        title: 'Partner profile',
        rows: [
          ('Business', p['businessName']),
          ('Service', p['serviceType']),
          ('Location', p['location']),
          ('From the start line', p['distanceFromStartLine']),
          ('Capacity', p['inventoryCapacity']),
          ('Runner offer', p['discountOffering']),
        ],
        actionLabel: 'Edit partner profile',
        onAction: widget.onEdit,
      ),
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'How bookings work',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final (i, step) in const [
              'Add a package and send it for review. The organisers check it before it appears on the tourism page.',
              'Guests send a booking request. Nothing is charged yet and the dates are held for 48 hours.',
              'You accept or decline. Accepted guests get 24 hours to pay online. The booking is confirmed once paid.',
              'On the day, mark the guest as checked in or as a no-show. If you must cancel a paid booking, the guest is refunded in full.',
            ].indexed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${i + 1}.  '),
                    Expanded(child: Text(step)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _approvalNotice() => widget.profile['status'] == 'rejected'
      ? const NoticeCard(
          tone: NoticeTone.error,
          title: 'Your partner application was not approved',
          message: 'Contact support if you think this is a mistake.',
        )
      : const NoticeCard(
          title: 'Your partner account is awaiting approval',
          message: 'You can prepare packages now. You can send them for review once the organisers approve your account.',
        );

  // ------------------------------------------------------------------ verification

  Widget _verificationCard() {
    final v = (_details['verification'] as Map?) ?? const {};
    final state = '${v['state'] ?? 'NOT_REQUESTED'}';
    final verified = state == 'VERIFIED';
    final docs = rowsOf(v['documents']);
    final text = Theme.of(context).textTheme;
    final facilities = (_details['amenities'] as List?) ?? const [];
    final hasPin = _details['latitude'] is num;
    String on(String key) =>
        v[key] == null ? '' : ' on ${formatInstant(v[key])}';
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(switch (state) {
            'VERIFIED' => 'You are a verified partner',
            'REQUESTED' => 'Verification in review',
            'NEEDS_CHANGES' => 'Verification needs changes',
            _ => 'Get verified',
          }, style: text.titleMedium),
          const SizedBox(height: 4),
          Text(switch (state) {
            'VERIFIED' =>
              'Verified${on('verifiedAt')}. Guests see the verified mark on your packages.',
            'REQUESTED' =>
              'Sent${on('requestedAt')}. The organisers are checking your documents.',
            'NEEDS_CHANGES' =>
              '${v['note'] ?? 'Update your documents and ask again.'}',
            _ => 'Add your business documents, then ask the organisers to check them.',
          }, style: const TextStyle(fontSize: 14)),
          for (final d in docs)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          partnerDocTypes[d['docType']] ?? '${d['docType']}',
                          style: const TextStyle(fontSize: 14),
                        ),
                        if (d['uploadedAt'] != null)
                          Text(
                            'Added ${formatInstant(d['uploadedAt'])}',
                            style: text.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (!verified)
                    TextButton(
                      onPressed: () => _do(
                        () => _api.deleteTourismPartnerDocument('${d['id']}'),
                        'Document removed.',
                      ),
                      child: const Text('Remove'),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (docs.length < 10)
                OutlinedButton(
                  onPressed: _busy ? null : () => _addDocument(verified),
                  child: const Text('Add document'),
                ),
              if (docs.isNotEmpty &&
                  (state == 'NOT_REQUESTED' || state == 'NEEDS_CHANGES'))
                ElevatedButton(
                  onPressed: _busy
                      ? null
                      : () => _do(
                          _api.requestTourismPartnerVerification,
                          'Sent to the organisers.',
                        ),
                  child: const Text('Ask for review'),
                ),
            ],
          ),
          const Divider(height: 32),
          Text('Facilities and map pin', style: text.titleMedium),
          const SizedBox(height: 4),
          Text(
            [
              facilities.isEmpty
                  ? 'No facilities listed'
                  : facilities
                        .map((a) => tourismAmenities[a] ?? '$a')
                        .join(', '),
              hasPin
                  ? 'Map pin set${_details['distanceKm'] is num ? ', about ${_details['distanceKm']} km from the start line' : ''}'
                  : 'No map pin yet, so guests cannot sort you by distance',
            ].join('. '),
            style: const TextStyle(fontSize: 14),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _editDetails,
              child: const Text('Edit'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addDocument(bool verified) async {
    if (verified &&
        !await confirmDialog(
          context,
          title: 'Add a new document?',
          message: 'The organisers check you again, and guests do not see the verified mark until they finish.',
          confirm: 'Continue',
        )) {
      return;
    }
    if (!mounted) return;
    final type = await showAppSheet<String>(
      context,
      title: 'Which document is it?',
      builder: (ctx) => Column(
        children: [
          for (final t in partnerDocTypes.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.value),
              onTap: () => Navigator.pop(ctx, t.key),
            ),
        ],
      ),
    );
    if (type == null) return;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null || !mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      showSnack(context, 'The file must be 5 MB or smaller.', error: true);
      return;
    }
    await _do(
      () => _api.uploadTourismPartnerDocument(type, bytes, file.name),
      'Document added.',
    );
  }

  Future<void> _editDetails() async {
    final result = await showAppSheet<Json>(
      context,
      title: 'Facilities and map pin',
      builder: (_) => _DetailsForm(details: _details),
    );
    if (result == null || !mounted) return;
    await _do(() => _api.updateTourismPartnerDetails(result), 'Saved.');
  }

  // ------------------------------------------------------------------ packages

  List<Widget> _packagesView() => [
    if (!_approved) _approvalNotice(),
    ElevatedButton(onPressed: _editPackage, child: const Text('Add package')),
    const SizedBox(height: 16),
    if (_packages.isEmpty)
      const EmptyState(
        icon: Icons.hotel_outlined,
        title: 'No packages yet',
        message: 'Add a room, tour or transfer, then send it for review.',
      ),
    for (final p in _packages) _packageCard(p),
  ];

  Widget _packageCard(Json p) {
    final id = '${p['id']}';
    final status = '${p['status'] ?? 'DRAFT'}';
    final note = '${p['adminNote'] ?? ''}';
    final image = '${p['imageUrl'] ?? ''}';
    final canSubmit = const {'DRAFT', 'REJECTED', 'HIDDEN'}.contains(status);
    final counts = (p['bookingCounts'] as Map?) ?? const {};
    final waiting = intOf(counts['REQUESTED']);
    final confirmed = intOf(counts['CONFIRMED']);
    final small = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image.isNotEmpty) TourismPhoto(url: image),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _statusLine(
                    [
                      packageStatusLabels[status] ?? status,
                      if (p['featured'] == true) 'Featured',
                    ].join(' · '),
                    status == 'APPROVED'
                        ? AppTheme.successGreen
                        : status == 'REJECTED' || status == 'HIDDEN'
                        ? AppTheme.errorRed
                        : AppTheme.warningOrange,
                  ),
                  Text(
                    '${p['title'] ?? ''}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  PriceText(package: p),
                  Text(
                    '${formatDay(p['availableFrom'])} to ${formatDay(p['availableTo'])}',
                    style: small,
                  ),
                  Text(
                    [
                      if (p['capacityPerDay'] is num)
                        '${p['capacityPerDay']} ${p['kind'] == 'STAY' ? 'rooms a night' : 'places a day'}',
                      if (waiting > 0) '$waiting waiting for you',
                      if (confirmed > 0) '$confirmed confirmed',
                    ].join(' · '),
                    style: small,
                  ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('From the organisers: $note'),
                  ],
                  if (canSubmit && !_approved) ...[
                    const SizedBox(height: 8),
                    Text(
                      'You can send this for review after your account is approved.',
                      style: small,
                    ),
                  ],
                  Wrap(
                    children: [
                      if (canSubmit && _approved)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _do(
                                  () => _api.submitTourismPartnerPackage(id),
                                  'Sent for review.',
                                ),
                          child: const Text('Send for review'),
                        ),
                      if (status == 'APPROVED')
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TourismPackageScreen(package: p),
                            ),
                          ),
                          child: const Text('View live'),
                        ),
                      TextButton(
                        onPressed: () => _editPackage(p),
                        child: const Text('Edit'),
                      ),
                      TextButton(
                        onPressed: _busy ? null : () => _photo(id),
                        child: Text(image.isEmpty ? 'Add photo' : 'New photo'),
                      ),
                      if (image.isNotEmpty)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _do(
                                  () => _api.deleteTourismPackagePhoto(id),
                                  'Photo removed.',
                                ),
                          child: const Text('Remove photo'),
                        ),
                      if (status == 'PENDING' || status == 'APPROVED')
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _do(
                                  () => _api.withdrawTourismPartnerPackage(id),
                                  'Package moved back to draft.',
                                ),
                          child: const Text('Withdraw'),
                        ),
                      if (canSubmit)
                        TextButton(
                          onPressed: _busy ? null : () => _deletePackage(p),
                          child: const Text('Delete'),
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

  Widget _statusLine(String label, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      label,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
    ),
  );

  Future<void> _deletePackage(Json p) async {
    if (await confirmDialog(
      context,
      title: 'Delete ${p['title']}?',
      message: 'Packages that already have bookings cannot be deleted.',
      confirm: 'Delete',
    )) {
      await _do(
        () => _api.deleteTourismPartnerPackage('${p['id']}'),
        'Package deleted.',
      );
    }
  }

  Future<void> _photo(String id) async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 3 * 1024 * 1024) {
      showSnack(context, 'The photo must be 3 MB or smaller.', error: true);
      return;
    }
    await _do(
      () => _api.uploadTourismPackagePhoto(id, bytes, f.name),
      'Photo updated.',
    );
  }

  Future<void> _editPackage([Json? p]) async {
    final saved = await Navigator.of(context).push<Object>(
      MaterialPageRoute(builder: (_) => TourismPackageForm(package: p)),
    );
    if (saved == null || !mounted) return;
    final backInReview =
        p?['status'] == 'APPROVED' &&
        saved is Map &&
        saved['status'] == 'PENDING';
    showSnack(
      context,
      p == null
          ? 'Saved as a draft.'
          : backInReview
          ? 'Saved. Guests would see different details, so the package is back in review and hidden until it is approved.'
          : 'Changes saved.',
    );
    await _load();
  }

  // ------------------------------------------------------------------ bookings

  List<Widget> _bookingsView() {
    int count(Set<String> statuses) =>
        _bookings.where((b) => statuses.contains(b['status'])).length;
    final group =
        _group ?? (_count(_bookings, 'REQUESTED') > 0 ? 'action' : 'upcoming');
    final shown = _bookings.where(
      (b) => _bookingGroups[group]!.$2.contains(b['status']),
    );
    return [
      Wrap(
        spacing: 8,
        children: [
          for (final g in _bookingGroups.entries)
            ChoiceChip(
              label: Text('${g.value.$1} (${count(g.value.$2)})'),
              selected: group == g.key,
              onSelected: (_) => setState(() => _group = g.key),
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (shown.isEmpty)
        EmptyState(
          icon: Icons.luggage_outlined,
          title: group == 'action' ? 'No requests waiting' : 'Nothing here yet',
          message: group == 'action'
              ? 'New booking requests appear here. You also get a notification.'
              : 'Bookings move here as they progress.',
        ),
      for (final b in shown) _bookingCard(b),
    ];
  }

  Widget _bookingCard(Json b) {
    final id = '${b['id']}';
    final status = '${b['status']}';
    final total = intOf(b['totalInr']);
    final discount = intOf(b['discountPct']);
    final small = Theme.of(context).textTheme.bodySmall;
    final phone = '${b['guestPhone'] ?? ''}';
    final email = '${b['guestEmail'] ?? ''}';
    final today = dayKey(
      DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30)),
    );
    final started = '${b['startDate'] ?? ''}'.compareTo(today) <= 0;
    final reason = '${b['cancelReason'] ?? ''}';
    final by = '${b['cancelledBy'] ?? ''}'.toLowerCase();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _statusLine(
              switch (status) {
                'REQUESTED' => 'Waiting for your answer',
                'AWAITING_PAYMENT' => 'Waiting for payment',
                _ => bookingStatusLabels[status] ?? status,
              },
              switch (status) {
                'CONFIRMED' || 'CHECKED_IN' => AppTheme.successGreen,
                'REQUESTED' || 'AWAITING_PAYMENT' => AppTheme.warningOrange,
                _ => AppTheme.slateMuted,
              },
            ),
            Text(
              '${b['guestName'] ?? 'Guest'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              [
                '${b['packageTitle'] ?? ''}',
                '${b['reference'] ?? ''}',
              ].where((s) => s.isNotEmpty).join(' · '),
              style: small,
            ),
            const SizedBox(height: 8),
            FactRows([
              ('Dates', bookingDates(b)),
              (
                b['kind'] == 'STAY' ? 'Rooms' : 'Places',
                b['kind'] == 'STAY'
                    ? '${b['units']} for ${b['guests']} guest${b['guests'] == 1 ? '' : 's'}'
                    : b['units'],
              ),
              (
                'Total',
                [
                  formatInr(total),
                  if (b['unitPriceInr'] is num)
                    '(${b['units']} × ${formatInr(b['unitPriceInr'] as num)}${discount > 0 ? ', $discount% runner discount' : ''})',
                ].join(' '),
              ),
              if (status == 'REQUESTED')
                ('Answer by', formatInstant(b['respondBy'])),
              if (status == 'AWAITING_PAYMENT')
                ('Guest pays by', formatInstant(b['payBy'])),
              ('Paid', formatInstant(b['paidAt'])),
              ('Guest asks', b['specialRequests']),
              ('Your note', b['partnerNote']),
              if (reason.isNotEmpty)
                (by.isEmpty ? 'Cancelled' : 'Cancelled by $by', reason),
              if ('${b['refundStatus'] ?? ''}'.isNotEmpty)
                (
                  'Refund',
                  b['refundStatus'] == 'DUE'
                      ? 'Due from the organisers'
                      : 'Completed',
                ),
            ]),
            if (phone.isNotEmpty || email.isNotEmpty)
              ContactLinks(phone: phone, email: email)
            else if (status == 'REQUESTED')
              Text('Contact details are shared once you accept.', style: small),
            if (status == 'REQUESTED') ...[
              const SizedBox(height: 12),
              _pair(
                'Decline',
                () => _withReason(
                  'Decline this request?',
                  'The guest is told you cannot take this booking, with your reason. Nothing has been charged.',
                  'Decline',
                  (r) => _api.declineTourismBooking(id, r),
                  'Request declined.',
                ),
                'Accept',
                () => _accept(b),
              ),
            ],
            if (status == 'CONFIRMED' && started) ...[
              const SizedBox(height: 12),
              _pair(
                'No-show',
                () => _noShow(b),
                'Check in',
                () => _do(
                  () => _api.checkInTourismBooking(id),
                  'Guest checked in.',
                ),
              ),
            ],
            if (status == 'AWAITING_PAYMENT')
              _textAction(
                'Withdraw acceptance',
                () => _withReason(
                  'Withdraw your acceptance?',
                  'The guest is told you cannot take this booking, with your reason. Nothing has been charged.',
                  'Withdraw',
                  (r) => _api.declineTourismBooking(id, r),
                  'Acceptance withdrawn.',
                ),
              ),
            if (status == 'CONFIRMED')
              _textAction(
                'Cancel booking',
                () => _withReason(
                  'Cancel this booking?',
                  total > 0
                      ? 'The guest has paid. Cancelling gives them a full refund, handled by the organisers. Please only cancel if you truly cannot host them.'
                      : 'The guest is told, with your reason. Please only cancel if you truly cannot host them.',
                  'Cancel booking',
                  (r) => _api.partnerCancelTourismBooking(id, r),
                  'Booking cancelled.',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _textAction(String label, VoidCallback onTap) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      style: TextButton.styleFrom(padding: EdgeInsets.zero),
      onPressed: _busy ? null : onTap,
      child: Text(label),
    ),
  );

  Widget _pair(
    String left,
    VoidCallback onLeft,
    String right,
    VoidCallback onRight,
  ) => Row(
    children: [
      Expanded(
        child: OutlinedButton(
          onPressed: _busy ? null : onLeft,
          child: Text(left),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: ElevatedButton(
          onPressed: _busy ? null : onRight,
          child: Text(right),
        ),
      ),
    ],
  );

  Future<void> _noShow(Json b) async {
    if (await confirmDialog(
      context,
      title: 'Mark as a no-show?',
      message: '${b['guestName']} (${b['reference']}) did not arrive.',
      confirm: 'Mark as no-show',
    )) {
      await _do(
        () => _api.noShowTourismBooking('${b['id']}'),
        'Marked as a no-show.',
      );
    }
  }

  Future<void> _accept(Json b) async {
    final total = intOf(b['totalInr']);
    final note = await askText(
      context,
      title: 'Accept this request?',
      message: total == 0
          ? 'This booking is free, so accepting confirms it straight away.'
          : '${b['guestName'] ?? 'The guest'} will be asked to pay ${formatInr(total)} within 24 hours. The booking is confirmed once paid.',
      label: 'Note for the guest (optional)',
      submit: 'Accept',
    );
    if (note == null) return;
    await _do(
      () => _api.acceptTourismBooking('${b['id']}', note: note),
      total == 0
          ? 'Accepted. The booking is confirmed.'
          : 'Accepted. The guest has been asked to pay.',
    );
  }

  Future<void> _withReason(
    String title,
    String message,
    String submit,
    Future<void> Function(String reason) action,
    String success,
  ) async {
    final reason = await askText(
      context,
      title: title,
      message: message,
      label: 'Reason, shown to the guest',
      submit: submit,
      min: 3,
    );
    if (reason == null) return;
    await _do(() => action(reason), success);
  }

  // ------------------------------------------------------------------ reviews

  List<Widget> _reviewsView() {
    final rows = rowsOf(_reviews['reviews']);
    if (rows.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.star_border_rounded,
          title: 'No reviews yet',
          message: 'Guests can write one after their visit.',
        ),
      ];
    }
    return [
      if (ratingLine(_reviews).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Rated ${ratingLine(_reviews)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      for (final r in rows) _reviewCard(r),
    ];
  }

  Widget _reviewCard(Json r) {
    final small = Theme.of(context).textTheme.bodySmall;
    final reply = '${r['partnerReply'] ?? ''}';
    final why = '${r['hiddenReason'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (r['hidden'] == true)
              _statusLine(
                'Hidden by the organisers${why.isEmpty ? '' : ': $why'}',
                AppTheme.errorRed,
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: StarRow(rating: intOf(r['rating'])),
            ),
            const SizedBox(height: 4),
            Text(
              '${r['authorName'] ?? 'Guest'}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              [
                '${r['packageTitle'] ?? ''}',
                if (r['stayDate'] != null) formatDay(r['stayDate']),
                if (r['bookingReference'] != null)
                  'Ref ${r['bookingReference']}',
              ].where((s) => s.isNotEmpty).join(' · '),
              style: small,
            ),
            if ('${r['comment'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('${r['comment']}'),
            ],
            if (reply.isNotEmpty && rowsOf(r['replies']).isEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Your reply${r['partnerRepliedAt'] == null ? '' : ', ${formatInstant(r['partnerRepliedAt'])}'}',
                style: small,
              ),
              Text(reply),
            ],
            for (final m in rowsOf(r['replies'])) _replyTile(m),
            _textAction('Reply', () => _reply(r)),
            _textAction('Report to organisers', () => _report(r)),
          ],
        ),
      ),
    );
  }

  Future<void> _report(Json r) async {
    final reason = await askText(
      context,
      title: 'Report this review',
      message: 'The organisers check reported reviews and hide ones that break the rules.',
      label: 'What is wrong with it?',
      submit: 'Report',
      min: 5,
      max: 500,
    );
    if (reason == null) return;
    await _do(
      () => _api.reportTourismReview('${r['id']}', reason),
      'Reported to the organisers.',
    );
  }

  /// One message in the conversation under a review.
  Widget _replyTile(Json m) {
    final mine = m['authorRole'] == 'OWNER';
    final role = switch ('${m['authorRole']}') {
      'OWNER' => 'You',
      'ADMIN' => 'Organisers',
      _ => 'Guest',
    };
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: mine ? AppTheme.crimsonSoft : AppTheme.inputFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${m['authorName'] ?? role} · $role · ${formatInstant(m['createdAt'])}${m['editedAt'] == null ? '' : ' · edited'}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text('${m['body'] ?? ''}'),
          Wrap(
            children: mine
                ? [
                    _textAction('Edit', () => _editReply(m)),
                    _textAction('Delete', () => _deleteReply(m)),
                  ]
                : [_textAction('Report', () => _reportReply(m))],
          ),
        ],
      ),
    );
  }

  Future<void> _reply(Json r) async {
    final reply = await askText(
      context,
      title: 'Reply to ${r['authorName'] ?? 'the guest'}',
      message: 'Everyone can see it.',
      label: 'Your reply',
      submit: 'Send',
      min: 1,
      max: 1000,
    );
    if (reply == null) return;
    await _do(
      () => _api.replyTourismReview('${r['id']}', reply),
      'Reply posted.',
    );
  }

  Future<void> _editReply(Json m) async {
    final body = await askText(
      context,
      title: 'Edit your reply',
      label: 'Your reply',
      submit: 'Save',
      min: 1,
      max: 1000,
      initial: '${m['body'] ?? ''}',
    );
    if (body == null) return;
    await _do(
      () => _api.editTourismReviewReply('${m['id']}', body),
      'Reply saved.',
    );
  }

  Future<void> _deleteReply(Json m) async {
    if (!await confirmDialog(
      context,
      title: 'Delete your reply?',
      message: 'It is removed from the conversation.',
      confirm: 'Delete',
    )) {
      return;
    }
    await _do(
      () => _api.deleteTourismReviewReply('${m['id']}'),
      'Reply deleted.',
    );
  }

  Future<void> _reportReply(Json m) async {
    final reason = await askText(
      context,
      title: 'Report this reply',
      label: 'What is wrong with it?',
      submit: 'Report',
      min: 5,
      max: 500,
    );
    if (reason == null) return;
    await _do(
      () => _api.reportTourismReviewReply('${m['id']}', reason),
      'Reported to the organisers.',
    );
  }
}

class _DetailsForm extends StatefulWidget {
  final Json details;
  const _DetailsForm({required this.details});

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  late final Set<String> _amenities = {
    for (final a in (widget.details['amenities'] as List?) ?? const []) '$a',
  };
  late final _pin = TextEditingController(
    text: widget.details['latitude'] is num
        ? '${widget.details['latitude']}, ${widget.details['longitude']}'
        : '',
  );
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _save() {
    double? lat, lng;
    final text = _pin.text.trim();
    if (text.isNotEmpty) {
      final parts = text.split(RegExp(r'[,\s]+'));
      lat = parts.length == 2 ? double.tryParse(parts[0]) : null;
      lng = parts.length == 2 ? double.tryParse(parts[1]) : null;
      if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) {
        setState(() => _error = 'Use two numbers, such as 25.0302, 85.4207');
        return;
      }
    }
    Navigator.pop<Json>(context, {
      'amenities': _amenities.toList(),
      'latitude': lat,
      'longitude': lng,
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AmenityPicker(selected: _amenities, onChanged: () => setState(() {})),
      const SizedBox(height: 16),
      TextField(
        controller: _pin,
        decoration: InputDecoration(
          labelText: 'Map pin (latitude, longitude)',
          hintText: '25.0302, 85.4207',
          helperText: 'In Google Maps, press and hold on your place and copy the numbers.',
          helperMaxLines: 2,
          errorText: _error,
        ),
      ),
      const SizedBox(height: 16),
      ElevatedButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}

class AmenityPicker extends StatelessWidget {
  final Set<String> selected;
  final VoidCallback onChanged;
  const AmenityPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final a in tourismAmenities.entries)
        FilterChip(
          label: Text(a.value),
          selected: selected.contains(a.key),
          onSelected: (on) {
            on ? selected.add(a.key) : selected.remove(a.key);
            onChanged();
          },
        ),
    ],
  );
}

/// Create or edit a package. A partner's save pops the saved package. With [onSave] the caller
/// does the saving (staff edits) and the form pops `true`.
class TourismPackageForm extends StatefulWidget {
  final Json? package;
  final Future<void> Function(Json body)? onSave;

  /// Adds a required reason, sent as `reason`.
  final bool askReason;
  const TourismPackageForm({
    super.key,
    this.package,
    this.onSave,
    this.askReason = false,
  });

  @override
  State<TourismPackageForm> createState() => _TourismPackageFormState();
}

class _TourismPackageFormState extends State<TourismPackageForm> {
  final _form = GlobalKey<FormState>();
  late final Json _p = widget.package ?? const {};
  late String _kind = '${_p['kind'] ?? 'STAY'}';
  late final _title = _text('title');
  late final _summary = _text('summary');
  late final _about = _text('description');
  late final _policy = _text('cancellationPolicy');
  late final _includes = TextEditingController(
    text: ((_p['includes'] as List?) ?? const []).join('\n'),
  );
  late final _price = _text('priceInr');
  late final _discount = _text('runnerDiscountPct', '0');
  late final _capacity = _text('capacityPerDay');
  late final _guests = _text('maxGuestsPerUnit', '2');
  late final _nights = _text('durationNights', '1');
  late final _min = _text('minNights', '1');
  late final _max = _text('maxNights', '4');
  final _reason = TextEditingController();
  late final Set<String> _amenities = {
    for (final a in (_p['amenities'] as List?) ?? const []) '$a',
  };
  late DateTime? _from = parseDay(_p['availableFrom']);
  late DateTime? _to = parseDay(_p['availableTo']);
  bool _saving = false;
  String? _error;

  TextEditingController _text(String key, [String fallback = '']) =>
      TextEditingController(text: '${_p[key] ?? fallback}');

  @override
  void dispose() {
    for (final c in [
      _title,
      _summary,
      _about,
      _policy,
      _includes,
      _price,
      _discount,
      _capacity,
      _guests,
      _nights,
      _min,
      _max,
      _reason,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDates() async {
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final last = DateTime(now.year + 2, 12, 31);
    final keep =
        _from != null &&
        _to != null &&
        !local(_from!).isBefore(first) &&
        !local(_to!).isAfter(last);
    final range = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      helpText: 'When guests can book',
      initialDateRange: keep
          ? DateTimeRange(start: local(_from!), end: local(_to!))
          : null,
    );
    if (range == null || !mounted) return;
    setState(() {
      _from = DateTime.utc(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      _to = DateTime.utc(range.end.year, range.end.month, range.end.day);
      _error = null;
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_from == null || _to == null) {
      setState(() => _error = 'Choose the dates guests can book.');
      return;
    }
    int n(TextEditingController c) => int.parse(c.text.trim());
    final stay = _kind == 'STAY';
    if (stay && n(_max) < n(_min)) {
      setState(
        () => _error = 'Most nights must be at least the fewest nights.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = <String, dynamic>{
      'kind': _kind,
      'title': _title.text.trim(),
      'summary': _summary.text.trim(),
      'description': _about.text.trim(),
      'includes': _lines(),
      'amenities': _amenities.toList(),
      'priceInr': n(_price),
      'runnerDiscountPct': n(_discount),
      'capacityPerDay': n(_capacity),
      'maxGuestsPerUnit': stay ? n(_guests) : 1,
      'durationNights': _kind == 'PACKAGE' ? n(_nights) : 0,
      'minNights': stay ? n(_min) : 1,
      'maxNights': stay ? n(_max) : 1,
      'availableFrom': dayKey(_from!),
      'availableTo': dayKey(_to!),
      'cancellationPolicy': _policy.text.trim(),
      if (widget.askReason) 'reason': _reason.text.trim(),
    };
    try {
      Object result = true;
      if (widget.onSave != null) {
        await widget.onSave!(payload);
      } else if (widget.package == null) {
        await ApiClient().createTourismPartnerPackage(payload);
      } else {
        result = await ApiClient().updateTourismPartnerPackage(
          '${_p['id']}',
          payload,
        );
      }
      if (mounted) Navigator.pop<Object>(context, result);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e);
        });
      }
    }
  }

  List<String> _lines() => _includes.text
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Widget _field(
    TextEditingController c,
    String label,
    int min,
    int max, {
    int lines = 1,
    String? helper,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: c,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 3,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        alignLabelWithHint: true,
      ),
      validator: (v) {
        final l = (v ?? '').trim().length;
        if (l < min) return 'Enter at least $min characters';
        return l > max ? 'Use at most $max characters' : null;
      },
    ),
  );

  Widget _number(TextEditingController c, String label, int min, int max) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextFormField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label),
          validator: (v) {
            final n = int.tryParse((v ?? '').trim());
            return n == null || n < min || n > max
                ? 'Enter $min to $max'
                : null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final stay = _kind == 'STAY';
    final live = widget.onSave == null && _p['status'] == 'APPROVED';
    return Scaffold(
      backgroundColor: AppTheme.surfaceElevated,
      appBar: AppBar(
        title: Text(widget.package == null ? 'Add package' : 'Edit package'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (live)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text(
                  'This package is live. Changing what guests see or pay sends it back for review and hides it until it is approved. Changing only the number of rooms or places keeps it live.',
                ),
              ),
            Wrap(
              spacing: 8,
              children: [
                for (final k in tourismKinds.entries)
                  ChoiceChip(
                    label: Text(k.value),
                    selected: _kind == k.key,
                    onSelected: (_) => setState(() => _kind = k.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _field(_title, 'Title', 3, 120),
            _field(_summary, 'Short summary', 10, 280, lines: 2),
            _field(_about, 'Full description', 20, 4000, lines: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextFormField(
                controller: _includes,
                minLines: 3,
                maxLines: 12,
                decoration: const InputDecoration(
                  labelText: 'What is included, one per line',
                  alignLabelWithHint: true,
                ),
                validator: (_) {
                  final lines = _lines();
                  if (lines.length > 12) return 'List at most 12 things';
                  return lines.any((l) => l.length > 80)
                      ? 'Keep each line under 80 characters'
                      : null;
                },
              ),
            ),
            _number(
              _price,
              switch (_kind) {
                'STAY' => 'Price per room per night (₹)',
                'TRANSPORT' => 'Price per seat (₹)',
                _ => 'Price per person (₹)',
              },
              1,
              1000000,
            ),
            _number(_discount, 'Discount for paid runners (%)', 0, 90),
            _number(
              _capacity,
              stay ? 'Rooms available each night' : 'Places available each day',
              1,
              1000,
            ),
            if (stay) ...[
              _number(_guests, 'Most guests in a room', 1, 20),
              _number(_min, 'Fewest nights', 1, 30),
              _number(_max, 'Most nights', 1, 30),
            ],
            if (_kind == 'PACKAGE')
              _number(_nights, 'Nights included (0 for a day trip)', 0, 14),
            OutlinedButton.icon(
              onPressed: _pickDates,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(
                _from == null || _to == null
                    ? 'Dates guests can book'
                    : '${formatDay(dayKey(_from!))} to ${formatDay(dayKey(_to!))}',
              ),
            ),
            const SizedBox(height: 16),
            _field(
              _policy,
              'Cancellation policy',
              10,
              2000,
              lines: 2,
              helper: 'Say until when guests can cancel and what is refunded.',
            ),
            Text('Facilities', style: Theme.of(context).textTheme.titleMedium),
            AmenityPicker(
              selected: _amenities,
              onChanged: () => setState(() {}),
            ),
            if (widget.askReason) ...[
              const SizedBox(height: 16),
              _field(_reason, 'Reason for the change', 3, 500, lines: 2),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: TextStyle(color: AppTheme.errorRed)),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
