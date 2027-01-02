import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  String _reviewFilter = 'all';
  String? _replyingReviewId;
  final _replyCtrl = TextEditingController();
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
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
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
    final statusColor = status == 'APPROVED'
        ? AppTheme.successGreen
        : status == 'REJECTED' || status == 'HIDDEN'
        ? AppTheme.errorRed
        : AppTheme.warningOrange;
    final statusText = [
      packageStatusLabels[status] ?? status,
      if (p['featured'] == true) 'Featured',
    ].join(' · ');
    final cap = p['capacityPerDay'];
    final capLabel = cap is num
        ? '$cap ${p['kind'] == 'STAY' ? (cap == 1 ? 'room a night' : 'rooms a night') : (cap == 1 ? 'place a day' : 'places a day')}'
        : null;
    final kindLabel = tourismKinds[p['kind']] ?? '${p['kind'] ?? ''}'.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: StatusCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image.isNotEmpty)
              Stack(
                children: [
                  SizedBox(
                    height: 185,
                    width: double.infinity,
                    child: TourismPhoto(url: image),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.45),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            statusText,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (kindLabel.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.58),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              kindLabel,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (image.isEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        StatusPill(statusText, color: statusColor),
                        if (kindLabel.isNotEmpty)
                          StatusPill(kindLabel, color: AppTheme.slateMuted),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    '${p['title'] ?? ''}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  PriceText(package: p),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 14,
                        color: AppTheme.slateMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${formatDay(p['availableFrom'])} to ${formatDay(p['availableTo'])}',
                          style: small,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        p['kind'] == 'STAY'
                            ? Icons.bed_outlined
                            : Icons.groups_outlined,
                        size: 15,
                        color: AppTheme.slateMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          [
                            if (capLabel != null) capLabel,
                            if (waiting > 0) '$waiting waiting for you',
                            if (confirmed > 0) '$confirmed confirmed',
                          ].join(' · '),
                          style: small,
                        ),
                      ),
                    ],
                  ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.stupaGoldLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'From the organisers: $note',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.charcoalBody,
                        ),
                      ),
                    ),
                  ],
                  if (canSubmit && !_approved) ...[
                    const SizedBox(height: 8),
                    Text(
                      'You can send this for review after your account is approved.',
                      style: small,
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (canSubmit && _approved) ...[
                        Expanded(
                          child: FilledButton(
                            onPressed: _busy
                                ? null
                                : () => _do(
                                    () => _api.submitTourismPartnerPackage(id),
                                    'Sent for review.',
                                  ),
                            child: const Text('Send for review'),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (status == 'APPROVED') ...[
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    TourismPackageScreen(package: p),
                              ),
                            ),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: const Text('View live'),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _editPackage(p),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.obsidianHeadings,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _busy ? null : () => _photo(id),
                        icon: Icon(
                          image.isEmpty
                              ? Icons.add_photo_alternate_outlined
                              : Icons.photo_camera_outlined,
                          size: 15,
                        ),
                        label: Text(image.isEmpty ? 'Add photo' : 'New photo'),
                      ),
                      if (image.isNotEmpty)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.slateMuted,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _busy
                              ? null
                              : () => _do(
                                  () => _api.deleteTourismPackagePhoto(id),
                                  'Photo removed.',
                                ),
                          icon: const Icon(
                            Icons.hide_image_outlined,
                            size: 15,
                          ),
                          label: const Text('Remove photo'),
                        ),
                      if (status == 'PENDING' || status == 'APPROVED')
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.errorRed,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _busy
                              ? null
                              : () => _do(
                                  () => _api.withdrawTourismPartnerPackage(id),
                                  'Package moved back to draft.',
                                ),
                          icon: const Icon(Icons.undo_rounded, size: 15),
                          label: const Text('Withdraw'),
                        ),
                      if (canSubmit)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: AppTheme.errorRed,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: _busy ? null : () => _deletePackage(p),
                          icon: const Icon(Icons.delete_outline, size: 15),
                          label: const Text('Delete'),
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

  static bool _isAnswered(Json r) =>
      rowsOf(r['replies']).any((m) => '${m['authorRole']}' == 'OWNER') ||
      '${r['partnerReply'] ?? ''}'.trim().isNotEmpty;

  static String _initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _openInlineReply(Json review, {String? mentionName}) {
    final id = '${review['id']}';
    final prefix = (mentionName ?? '').trim().isNotEmpty
        ? '@${mentionName!.trim()} '
        : '';
    setState(() {
      _replyingReviewId = id;
      _replyCtrl.text = prefix;
      _replyCtrl.selection = TextSelection.collapsed(
        offset: _replyCtrl.text.length,
      );
    });
  }

  void _closeInlineReply() {
    setState(() {
      _replyingReviewId = null;
      _replyCtrl.clear();
    });
  }

  Future<void> _submitInlineReply(Json review) async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);
    final ok = await runWithSnack(
      context,
      () => _api.replyTourismReview('${review['id']}', text),
      success: 'Reply posted.',
    );
    if (mounted) {
      setState(() => _busy = false);
      if (ok) {
        _closeInlineReply();
        await _load();
      }
    }
  }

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
    final unanswered = rows
        .where((r) => r['hidden'] != true && !_isAnswered(r))
        .toList();
    final hidden = rows.where((r) => r['hidden'] == true).toList();
    final shown = switch (_reviewFilter) {
      'unanswered' => unanswered,
      'hidden' => hidden,
      _ => rows,
    };
    final tabs = [
      ('all', 'All (${rows.length})'),
      ('unanswered', 'Waiting for your reply (${unanswered.length})'),
      ('hidden', 'Removed by the organisers (${hidden.length})'),
    ];
    return [
      if (ratingLine(_reviews).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Rated ${ratingLine(_reviews)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (key, label) in tabs)
              ChoiceChip(
                label: Text(label),
                selected: _reviewFilter == key,
                showCheckmark: false,
                selectedColor: AppTheme.obsidianHeadings,
                side: BorderSide(
                  color: _reviewFilter == key
                      ? AppTheme.obsidianHeadings
                      : AppTheme.borderLight,
                  width: 1,
                ),
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _reviewFilter == key
                      ? Colors.white
                      : AppTheme.charcoalBody,
                ),
                onSelected: (_) => setState(() => _reviewFilter = key),
              ),
          ],
        ),
      ),
      if (shown.isEmpty)
        EmptyState(
          icon: Icons.check_circle_outline_rounded,
          title: _reviewFilter == 'unanswered'
              ? 'All caught up'
              : 'Nothing here',
          message: _reviewFilter == 'unanswered'
              ? 'You have replied to every review.'
              : 'No reviews match this filter.',
        )
      else
        for (final r in shown) _reviewCard(r),
    ];
  }

  Widget _reviewCard(Json r) {
    final small = Theme.of(context).textTheme.bodySmall;
    final reply = '${r['partnerReply'] ?? ''}';
    final why = '${r['hiddenReason'] ?? ''}';
    final replies = rowsOf(r['replies']);
    final isHidden = r['hidden'] == true;
    final isReplying = _replyingReviewId == '${r['id']}';
    final packageId = '${r['packageId'] ?? ''}'.trim();
    final isAnswered = _isAnswered(r);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isHidden)
              _statusLine(
                'Hidden by the organisers${why.isEmpty ? '' : ': $why'}',
                AppTheme.errorRed,
              ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StarRow(rating: intOf(r['rating'])),
                Text(
                  '${r['authorName'] ?? 'Guest'}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (!isHidden && !isAnswered)
                  StatusPill('Waiting for your reply', color: AppTheme.warningOrange),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                '${r['packageTitle'] ?? ''}',
                if (r['bookingReference'] != null)
                  'Ref ${r['bookingReference']}',
                if (r['stayDate'] != null) formatDay(r['stayDate']),
              ].where((s) => s.isNotEmpty).join(' · '),
              style: small,
            ),
            if (packageId.isNotEmpty && !isHidden) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () {
                    final pkg = _packages.firstWhere(
                      (p) => '${p['id']}' == packageId,
                      orElse: () => {
                        'id': packageId,
                        'title': '${r['packageTitle'] ?? ''}',
                      },
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TourismPackageScreen(package: pkg),
                      ),
                    );
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: const Text('See it on your listing'),
                ),
              ),
            ],
            if ('${r['comment'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('${r['comment']}', style: const TextStyle(fontSize: 14.5)),
            ],
            if (!isHidden) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _openInlineReply(r),
                    icon: const Icon(Icons.mode_comment_outlined, size: 16),
                    label: Text(
                      replies.isEmpty ? 'Reply' : 'Reply (${replies.length})',
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.slateMuted,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _report(r),
                    icon: const Icon(Icons.outlined_flag_rounded, size: 16),
                    label: const Text('Report'),
                  ),
                ],
              ),
            ],
            if (reply.isNotEmpty && replies.isEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Your reply${r['partnerRepliedAt'] == null ? '' : ', ${formatInstant(r['partnerRepliedAt'])}'}',
                style: small,
              ),
              Text(reply),
            ],
            for (final m in replies) _replyTile(r, m),
            if (isReplying && !isHidden) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: AppTheme.baseCanvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border(
                    left: BorderSide(color: AppTheme.crimsonPrimary, width: 3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Reply as the host (shown with a Host badge)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _replyCtrl,
                      builder: (_, val, _) => TextField(
                        controller: _replyCtrl,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 1000,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: 'Write your reply…',
                          counterText: '${val.text.length}/1000',
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _replyCtrl,
                          builder: (_, val, _) => FilledButton(
                            onPressed: _busy || val.text.trim().isEmpty
                                ? null
                                : () => _submitInlineReply(r),
                            child: Text(_busy ? 'Posting...' : 'Post reply'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _busy ? null : _closeInlineReply,
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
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
  Widget _replyTile(Json review, Json m) {
    final mine = '${m['authorRole']}' == 'OWNER';
    final role = switch ('${m['authorRole']}') {
      'OWNER' => 'Host',
      'ADMIN' => 'Organisers',
      _ => 'Guest',
    };
    final author = '${m['authorName'] ?? role}'.trim();
    final isHidden = review['hidden'] == true;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: mine ? AppTheme.crimsonSoft : AppTheme.inputFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: mine
                ? AppTheme.crimsonPrimary.withValues(alpha: 0.14)
                : AppTheme.borderLight,
            child: Text(
              _initialsOf(author),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: mine
                    ? AppTheme.crimsonPrimary
                    : AppTheme.obsidianHeadings,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      author,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (mine) StatusPill('Host', color: AppTheme.crimsonPrimary),
                    Text(
                      '${formatInstant(m['createdAt'])}${m['editedAt'] == null ? '' : ' · edited'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text('${m['body'] ?? ''}', style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 4,
                  children: [
                    if (!isHidden)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () =>
                            _openInlineReply(review, mentionName: author),
                        icon: const Icon(
                          Icons.mode_comment_outlined,
                          size: 14,
                        ),
                        label: const Text('Reply'),
                      ),
                    if (mine) ...[
                      _textAction('Edit', () => _editReply(m)),
                      _textAction('Delete', () => _deleteReply(m)),
                    ] else
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.slateMuted,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          minimumSize: const Size(0, 30),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _reportReply(m),
                        icon: const Icon(
                          Icons.outlined_flag_rounded,
                          size: 14,
                        ),
                        label: const Text('Report'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final cols = box.maxWidth >= 560 ? 3 : 2;
      final gap = 10.0;
      final itemW = (box.maxWidth - (gap * (cols - 1))) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: 4,
        children: [
          for (final a in tourismAmenities.entries)
            SizedBox(
              width: itemW,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  selected.contains(a.key)
                      ? selected.remove(a.key)
                      : selected.add(a.key);
                  onChanged();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: selected.contains(a.key),
                          activeColor: AppTheme.crimsonPrimary,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          side: BorderSide(
                            color: AppTheme.slateMuted.withValues(alpha: 0.7),
                            width: 1.4,
                          ),
                          onChanged: (on) {
                            on == true
                                ? selected.add(a.key)
                                : selected.remove(a.key);
                            onChanged();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          a.value,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.charcoalBody,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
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
  static const _maxIncludes = 8;
  static const _maxIncludeLen = 80;

  final _form = GlobalKey<FormState>();
  late final Json _p = widget.package ?? const {};
  late String _kind = '${_p['kind'] ?? 'STAY'}';
  late final _title = _text('title');
  late final _summary = _text('summary');
  late final _about = _text('description');
  late final _policy = _text('cancellationPolicy');
  late final List<TextEditingController> _includeCtrls = _initIncludes();
  late final _price = _text('priceInr', '0');
  late final _discount = _text('runnerDiscountPct', '0');
  late final _capacity = _text('capacityPerDay', '1');
  late final _guests = _text('maxGuestsPerUnit', '2');
  late final _nights = _text('durationNights', '1');
  late final _min = _text('minNights', '1');
  late final _max = _text('maxNights', '3');
  final _reason = TextEditingController();
  late final Set<String> _amenities = {
    for (final a in (_p['amenities'] as List?) ?? const []) '$a',
  };
  late DateTime? _from = parseDay(_p['availableFrom']);
  late DateTime? _to = parseDay(_p['availableTo']);
  bool _saving = false;
  String? _error;

  List<TextEditingController> _initIncludes() {
    final existing = ((_p['includes'] as List?) ?? const [])
        .map((e) => '$e'.trim())
        .where((e) => e.isNotEmpty)
        .take(_maxIncludes)
        .toList();
    if (existing.isEmpty) {
      return [TextEditingController()];
    }
    return existing.map((t) => TextEditingController(text: t)).toList();
  }

  TextEditingController _text(String key, [String fallback = '']) =>
      TextEditingController(text: '${_p[key] ?? fallback}');

  static String _kindHelper(String kind) => switch (kind) {
    'STAY' => 'A room type, priced per room per night.',
    'PACKAGE' => 'A bundled stay and experience, priced per person.',
    'TRANSPORT' => 'A transfer or shuttle, priced per seat.',
    'TOUR' => 'A guided tour or experience, priced per person.',
    _ => 'A visitor service, priced per person.',
  };

  static String _kindLabel(String kind) => switch (kind) {
    'STAY' => 'Stay',
    'PACKAGE' => 'Stay package',
    'TRANSPORT' => 'Transport',
    'TOUR' => 'Guided tour',
    _ => 'Other',
  };

  static String _dmy(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd-$mm-${d.year}';
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _summary,
      _about,
      _policy,
      ..._includeCtrls,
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

  Future<void> _pickSingleDate({required bool isFrom}) async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final last = DateTime(now.year + 2, 12, 31);
    final current = isFrom ? _from : _to;
    final initialBase = current != null
        ? DateTime(current.year, current.month, current.day)
        : (!isFrom && _from != null
              ? DateTime(_from!.year, _from!.month, _from!.day)
              : first);
    final clamped = initialBase.isBefore(first)
        ? first
        : (initialBase.isAfter(last) ? last : initialBase);
    final picked = await showDatePicker(
      context: context,
      firstDate: !isFrom && _from != null
          ? (DateTime(_from!.year, _from!.month, _from!.day).isBefore(first)
                ? first
                : DateTime(_from!.year, _from!.month, _from!.day))
          : first,
      lastDate: last,
      initialDate: clamped,
      helpText: isFrom ? 'Available from' : 'Available to (last date)',
    );
    if (picked == null || !mounted) return;
    setState(() {
      final utc = DateTime.utc(picked.year, picked.month, picked.day);
      if (isFrom) {
        _from = utc;
        if (_to != null && _to!.isBefore(utc)) {
          _to = utc;
        }
      } else {
        _to = utc;
      }
      _error = null;
    });
  }

  void _addIncludeItem() {
    if (_includeCtrls.length >= _maxIncludes) return;
    setState(() => _includeCtrls.add(TextEditingController()));
  }

  void _removeIncludeItem(int index) {
    final ctrl = _includeCtrls.removeAt(index);
    ctrl.dispose();
    setState(() {});
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_from == null || _to == null) {
      setState(() => _error = 'Choose both available dates.');
      return;
    }
    if (_to!.isBefore(_from!)) {
      setState(() => _error = 'Last date must not be before the start date.');
      return;
    }
    int n(TextEditingController c) => int.parse(c.text.trim());
    final stay = _kind == 'STAY';
    if (stay && n(_max) < n(_min)) {
      setState(
        () => _error = 'Maximum nights must be at least minimum nights.',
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

  List<String> _lines() => _includeCtrls
      .map((c) => c.text.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Widget _sectionLabel(String label, {bool required = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.obsidianHeadings,
            ),
          ),
        ),
        if (required)
          Text(
            ' *',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.crimsonPrimary,
            ),
          ),
      ],
    ),
  );

  Widget _field(
    TextEditingController c,
    String label,
    int min,
    int max, {
    int lines = 1,
    String? hint,
    String? helper,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(label, required: true),
        TextFormField(
          controller: c,
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines + 3,
          decoration: InputDecoration(
            hintText: hint,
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
      ],
    ),
  );

  void _stepNumber(TextEditingController c, int delta, int min, int max) {
    final current = int.tryParse(c.text.trim()) ?? min;
    final next = (current + delta).clamp(min, max);
    if (next == current) return;
    HapticFeedback.selectionClick();
    c.text = '$next';
    c.selection = TextSelection.collapsed(offset: c.text.length);
  }

  Widget _number(
    TextEditingController c,
    String label,
    int min,
    int max, {
    int step = 1,
    String? helper,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionLabel(label, required: true),
      TextFormField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          helperText: helper,
          helperMaxLines: 2,
          contentPadding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 34,
            maxWidth: 34,
            minHeight: 44,
          ),
          suffixIcon: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
                onTap: () => _stepNumber(c, step, min, max),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 18,
                    color: AppTheme.slateMuted,
                  ),
                ),
              ),
              InkWell(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(6),
                ),
                onTap: () => _stepNumber(c, -step, min, max),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: AppTheme.slateMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        validator: (v) {
          final n = int.tryParse((v ?? '').trim());
          return n == null || n < min || n > max
              ? 'Enter $min to $max'
              : null;
        },
      ),
    ],
  );

  Widget _dateBox({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
    String? helper,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _sectionLabel(label, required: true),
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: AppTheme.inputFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  date == null ? 'dd-mm-yyyy' : _dmy(date),
                  style: TextStyle(
                    fontSize: 14,
                    color: date == null
                        ? AppTheme.slateMuted
                        : AppTheme.obsidianHeadings,
                  ),
                ),
              ),
              Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: AppTheme.slateMuted,
              ),
            ],
          ),
        ),
      ),
      if (helper != null) ...[
        const SizedBox(height: 5),
        Text(
          helper,
          style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final stay = _kind == 'STAY';
    final isNew = widget.package == null;
    final live = widget.onSave == null && _p['status'] == 'APPROVED';
    return Scaffold(
      backgroundColor: AppTheme.surfaceElevated,
      appBar: AppBar(
        title: Text(isNew ? 'New package' : 'Edit package'),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceElevated,
            border: Border(top: BorderSide(color: AppTheme.borderLight)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(
                    _saving
                        ? 'Saving...'
                        : (isNew ? 'Save draft' : 'Save'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            if (live)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.stupaGoldLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'This package is live. Changing what guests see or pay sends it back for review and hides it until it is approved. Changing only the number of rooms or places keeps it live.',
                  style: TextStyle(fontSize: 13, color: AppTheme.charcoalBody),
                ),
              ),
            _sectionLabel('What are you offering?', required: true),
            DropdownButtonFormField<String>(
              initialValue: _kind,
              isExpanded: true,
              decoration: InputDecoration(
                helperText: _kindHelper(_kind),
                helperMaxLines: 2,
              ),
              items: [
                for (final k in tourismKinds.keys)
                  DropdownMenuItem(value: k, child: Text(_kindLabel(k))),
              ],
              onChanged: (v) => setState(() => _kind = v ?? _kind),
            ),
            const SizedBox(height: 16),
            _field(
              _title,
              'Title',
              3,
              120,
              hint: stay
                  ? 'Deluxe double room near the Stupa'
                  : 'e.g. Rajgir Heritage Guided Tour',
            ),
            _field(
              _summary,
              'Short summary',
              10,
              280,
              lines: 2,
              helper:
                  'One or two lines shown on the Tourism page (10–280 characters).',
            ),
            _field(
              _about,
              'Full description',
              20,
              4000,
              lines: 4,
              helper:
                  'Rooms, amenities, timings, pick-up points... (at least 20 characters).',
            ),
            _sectionLabel("What's included"),
            for (var i = 0; i < _includeCtrls.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _includeCtrls[i],
                        builder: (_, val, _) => TextFormField(
                          controller: _includeCtrls[i],
                          maxLength: _maxIncludeLen,
                          decoration: InputDecoration(
                            hintText: i == 0
                                ? 'Item 1 (e.g. Breakfast)'
                                : 'Item ${i + 1} (e.g. Race-morning shuttle)',
                            counterText:
                                '${val.text.length}/$_maxIncludeLen',
                            isDense: true,
                          ),
                        ),
                      ),
                    ),
                    if (_includeCtrls.length > 1) ...[
                      const SizedBox(width: 8),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: () => _removeIncludeItem(i),
                          child: const Text('Remove'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _includeCtrls.length >= _maxIncludes
                    ? null
                    : _addIncludeItem,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  'Add item (${_includeCtrls.length}/$_maxIncludes)',
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Up to $_maxIncludes items, max $_maxIncludeLen characters each (e.g. Breakfast, Race-morning shuttle).',
              style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
            ),
            const SizedBox(height: 20),
            _sectionLabel(
              stay ? 'Amenities of this room' : 'Amenities included',
            ),
            Text(
              'Guests can filter on these. Property-wide amenities are set in Partner Profile & Settings.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (_, box) {
                final cols = box.maxWidth >= 560 ? 3 : 2;
                final itemW = (box.maxWidth - (8 * (cols - 1))) / cols;
                return Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final a in tourismAmenities.entries)
                      SizedBox(
                        width: itemW,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setState(() {
                            if (_amenities.contains(a.key)) {
                              _amenities.remove(a.key);
                            } else {
                              _amenities.add(a.key);
                            }
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: Checkbox(
                                    value: _amenities.contains(a.key),
                                    activeColor: AppTheme.crimsonPrimary,
                                    onChanged: (on) => setState(() {
                                      if (on == true) {
                                        _amenities.add(a.key);
                                      } else {
                                        _amenities.remove(a.key);
                                      }
                                    }),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    a.value,
                                    style: const TextStyle(fontSize: 13),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _number(
                    _price,
                    switch (_kind) {
                      'STAY' => 'Price (₹ / room / night)',
                      'TRANSPORT' => 'Price (₹ / seat)',
                      _ => 'Price (₹ / person)',
                    },
                    1,
                    1000000,
                    step: 100,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _number(
                    _discount,
                    'Runner discount (%)',
                    0,
                    90,
                    helper: 'For runners with a paid race entry.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _number(
                    _capacity,
                    stay ? 'Rooms per night' : 'Places per day',
                    1,
                    1000,
                    helper: 'How many you can sell for each date.',
                  ),
                ),
                if (stay) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _number(_guests, 'Guests per room', 1, 20),
                  ),
                ],
              ],
            ),
            if (stay) ...[
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _number(_min, 'Minimum nights', 1, 30)),
                  const SizedBox(width: 12),
                  Expanded(child: _number(_max, 'Maximum nights', 1, 30)),
                ],
              ),
            ],
            if (_kind == 'PACKAGE') ...[
              const SizedBox(height: 16),
              _number(
                _nights,
                'Nights included (0 for a day trip)',
                0,
                14,
              ),
            ],
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _dateBox(
                    label: 'Available from',
                    date: _from,
                    onTap: () => _pickSingleDate(isFrom: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dateBox(
                    label: 'Available to (last date)',
                    date: _to,
                    onTap: () => _pickSingleDate(isFrom: false),
                    helper: 'The last night guests can stay.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _field(
              _policy,
              'Cancellation policy',
              10,
              2000,
              lines: 3,
              hint:
                  'Free cancellation until 7 days before arrival. 50% refund after that. No refund for no-shows.',
              helper:
                  'Shown to guests before they book. Refunds follow this policy.',
            ),
            if (widget.askReason)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextFormField(
                  controller: _reason,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Reason for the change',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) {
                    final l = (v ?? '').trim().length;
                    if (l < 3) return 'Enter at least 3 characters';
                    return l > 500 ? 'Use at most 500 characters' : null;
                  },
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _error!,
                  style: TextStyle(color: AppTheme.errorRed, fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
