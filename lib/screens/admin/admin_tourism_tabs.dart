import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import '../../core/utils/tourism.dart';
import '../group_partner/tourism_partner_section.dart' show TourismPackageForm;
import 'admin_widgets.dart';

Json _map(Object? v) => ((v as Map?) ?? const {}).cast<String, dynamic>();

/// Packages, bookings, checked partners and guest reviews.
class AdminTourismTab extends StatefulWidget {
  const AdminTourismTab({super.key});

  @override
  State<AdminTourismTab> createState() => _AdminTourismTabState();
}

class _AdminTourismTabState extends AdminState<AdminTourismTab> {
  static bool _refund(Json r) => r['refundStatus'] == 'DUE';
  static bool _open(Json r) => const {
    'REQUESTED',
    'AWAITING_PAYMENT',
    'CONFIRMED',
  }.contains('${r['status']}');
  static bool Function(Json) _is(String status) =>
      (r) => '${r['status']}' == status;
  static String _check(Json r) =>
      '${_map(r['verification'])['state'] ?? 'NOT_REQUESTED'}';

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Packages',
        load: api.getAdminTourismPackages,
        waiting: _is('PENDING'),
        card: _package,
        empty: 'No tourism packages yet',
        searchHint: 'Package or partner',
        search: (r) => [r['title'], _map(r['partner'])['businessName']],
        filters: {
          'All': (_) => true,
          'To review': _is('PENDING'),
          'Live': _is('APPROVED'),
          'Not live': (r) =>
              !const {'PENDING', 'APPROVED'}.contains('${r['status']}'),
        },
        export: (
          name: 'tourism-packages',
          header: const [
            'Title',
            'Partner',
            'Kind',
            'Price',
            'Discount %',
            'From',
            'To',
            'Status',
          ],
          row: (r) => [
            r['title'],
            _map(r['partner'])['businessName'],
            r['kind'],
            r['priceInr'],
            r['runnerDiscountPct'],
            r['availableFrom'],
            r['availableTo'],
            r['status'],
          ],
        ),
      ),
      AdminSection(
        label: 'Bookings',
        load: api.getAdminTourismBookings,
        waiting: _refund,
        card: _booking,
        empty: 'No bookings yet',
        searchHint: 'Reference, guest, package or partner',
        search: (r) => [
          r['reference'],
          r['guestName'],
          r['guestEmail'],
          r['guestPhone'],
          r['packageTitle'],
          r['partnerName'],
        ],
        filters: {'All': (_) => true, 'Open': _open, 'Refund due': _refund},
        export: (
          name: 'tourism-bookings',
          header: const [
            'Reference',
            'Package',
            'Partner',
            'Guest',
            'Phone',
            'Email',
            'From',
            'To',
            'Units',
            'Guests',
            'Total',
            'Status',
            'Payment ID',
            'Refund',
          ],
          row: (r) => [
            r['reference'],
            r['packageTitle'],
            r['partnerName'],
            r['guestName'],
            r['guestPhone'],
            r['guestEmail'],
            r['startDate'],
            r['endDate'],
            r['units'],
            r['guests'],
            r['totalInr'],
            r['status'],
            _map(r['payment'])['paymentId'],
            r['refundStatus'],
          ],
        ),
      ),
      AdminSection(
        label: 'Verification',
        load: api.getAdminTourismPartners,
        waiting: (r) => _check(r) == 'REQUESTED',
        card: _partner,
        empty: 'No tourism partners yet',
        searchHint: 'Business, place or contact',
        search: (r) => [
          r['businessName'],
          r['location'],
          r['contactName'],
          r['contactEmail'],
        ],
        filters: {
          'All': (_) => true,
          'To check': (r) => _check(r) == 'REQUESTED',
          'Verified': (r) => _check(r) == 'VERIFIED',
          'Must fix': (r) => _check(r) == 'NEEDS_CHANGES',
        },
      ),
      AdminSection(
        label: 'Reviews',
        load: api.getAdminTourismReviews,
        card: _review,
        empty: 'No reviews yet',
        searchHint: 'Guest, package or partner',
        search: (r) => [
          r['authorName'],
          r['packageTitle'],
          r['partnerName'],
          r['comment'],
        ],
        filters: {
          'All': (_) => true,
          'Shown': (r) => r['hidden'] != true,
          'Hidden': (r) => r['hidden'] == true,
        },
      ),
    ],
  );

  // ── Packages ──────────────────────────────────────────────────────────────
  Widget _package(Json r) {
    final id = '${r['id']}';
    final status = '${r['status']}';
    final featured = r['featured'] == true;
    final partner = _map(r['partner']);
    final bookings = _map(r['bookingCounts']);
    void refuse(String decision, String title, String submit, String done) =>
        noteRun(
          title,
          'What to change, shown to the partner',
          submit,
          (note) => api.reviewAdminTourismPackage(id, decision, note: note),
          done,
          min: 3,
          max: 500,
        );
    return AdminCard(
      title: '${r['title'] ?? ''}',
      status: packageStatusLabels[status] ?? status,
      statusColor: adminStatusColor(status),
      image: '${r['imageUrl'] ?? ''}',
      facts: adminFacts([
        partner['businessName'],
        tourismKinds[r['kind']] ?? r['kind'],
        '${formatInr((r['priceInr'] as num?) ?? 0)} ${r['unitLabel'] ?? ''}',
        '${formatDay(r['availableFrom'])} to ${formatDay(r['availableTo'])}',
        if (featured) 'Featured',
        if (partner['accountSuspended'] == true) 'Partner suspended',
      ]),
      body: [
        '${r['summary'] ?? ''}',
        if (r['adminNote'] != null) 'Your note: ${r['adminNote']}',
      ].where((t) => t.isNotEmpty).join('\n\n'),
      actions: [
        adminAction(
          'Details',
          () => showAdminDetails(context, '${r['title']}', {
            'Partner': adminFacts([
              partner['businessName'],
              partner['serviceType'],
              partner['location'],
            ]),
            'Contact': adminFacts([
              partner['contactName'],
              partner['contactPhone'],
              partner['contactEmail'],
            ]),
            'Description': r['description'],
            'Includes': ((r['includes'] as List?) ?? const []).join(', '),
            'Amenities': [
              for (final a in (r['amenities'] as List?) ?? const [])
                tourismAmenities[a] ?? '$a',
            ].join(', '),
            'Runner discount': '${asInt(r['runnerDiscountPct'])}%',
            'Available each day': r['capacityPerDay'],
            'Guests for each': r['maxGuestsPerUnit'],
            if (r['kind'] == 'STAY')
              'Nights': '${r['minNights']} to ${r['maxNights']}',
            if (r['kind'] == 'PACKAGE') 'Nights ': r['durationNights'],
            'Cancellation': r['cancellationPolicy'],
            'Bookings': [
              for (final b in bookings.entries)
                '${bookingStatusLabels[b.key] ?? adminLabel(b.key)}: ${b.value}',
            ].join(', '),
            'Sent for review': formatInstant(r['submittedAt']),
          }),
        ),
        adminAction('Edit', () async {
          final saved = await Navigator.push<Object>(
            context,
            MaterialPageRoute(
              builder: (_) => TourismPackageForm(
                package: r,
                askReason: true,
                onSave: (body) => api.updateAdminTourismPackage(id, body),
              ),
            ),
          );
          if (saved != null) await list.currentState?.reload();
        }),
        if (status == 'PENDING')
          adminAction(
            'Reject',
            () => refuse('reject', 'Send it back?', 'Reject', 'Sent back.'),
          ),
        if (status == 'APPROVED') ...[
          adminAction(
            featured ? 'Stop featuring' : 'Feature',
            () => run(
              () => api.featureAdminTourismPackage(id, !featured),
              featured ? 'No longer featured.' : 'Package featured.',
            ),
          ),
          adminAction(
            'Hide',
            () => refuse('hide', 'Hide this package?', 'Hide', 'Hidden.'),
          ),
        ],
        adminAction(
          'Delete',
          () => confirmRun(
            'Delete "${r['title']}"?',
            'Guests can no longer find it. A package with open bookings cannot be deleted.',
            'Delete',
            () => api.deleteAdminTourismPackage(id),
            'Package deleted.',
          ),
        ),
        if (status == 'PENDING' || status == 'HIDDEN')
          adminAction(
            status == 'PENDING' ? 'Approve' : 'Put live',
            () => run(
              () => api.reviewAdminTourismPackage(id, 'approve'),
              'Package is live.',
            ),
            primary: true,
          ),
      ],
    );
  }

  // ── Bookings ──────────────────────────────────────────────────────────────
  Widget _booking(Json r) {
    final id = '${r['id']}';
    final status = '${r['status']}';
    final payment = _map(r['payment']);
    final canEdit = _open(r) || status == 'CHECKED_IN';
    return AdminCard(
      title: '${r['guestName'] ?? 'Guest'}: ${r['packageTitle'] ?? ''}',
      status: _refund(r) ? 'Refund due' : bookingStatusLabels[status] ?? status,
      statusColor: adminStatusColor(_refund(r) ? 'REFUND_DUE' : status),
      facts: adminFacts([
        r['reference'],
        r['partnerName'],
        bookingDates(r),
        formatInr((r['totalInr'] as num?) ?? 0),
        r['guestPhone'],
        r['guestEmail'],
      ]),
      body: [
        if ('${r['specialRequests'] ?? ''}'.isNotEmpty)
          'Asked for: ${r['specialRequests']}',
        if (r['cancelReason'] != null)
          'Cancelled by ${adminLabel(r['cancelledBy']).toLowerCase()}: ${r['cancelReason']}',
        if (payment['refundReference'] != null)
          'Refunded, reference ${payment['refundReference']}',
      ].join('\n'),
      actions: [
        adminAction(
          'Details',
          () => showAdminDetails(context, 'Booking ${r['reference']}', {
            'Dates': bookingDates(r),
            'Units and guests': '${r['units']} for ${r['guests']} guests',
            'Price for each': formatInr((r['unitPriceInr'] as num?) ?? 0),
            'Discount': '${asInt(r['discountPct'])}%',
            'Asked on': formatInstant(r['createdAt']),
            'Partner answers by': formatInstant(r['respondBy']),
            'Accepted': formatInstant(r['acceptedAt']),
            'Guest pays by': formatInstant(r['payBy']),
            'Paid': formatInstant(r['paidAt']),
            'Payment ID': payment['paymentId'],
            'Payment method': payment['method'],
            'Partner note': r['partnerNote'],
          }),
        ),
        if (canEdit)
          adminAction(
            'Edit',
            () => _editBooking(r, guestOnly: status == 'CHECKED_IN'),
          ),
        if (canEdit)
          adminAction(
            'Cancel booking',
            () => noteRun(
              'Cancel this booking?',
              'Reason, shown to the guest and partner',
              'Cancel booking',
              (reason) => api.cancelAdminTourismBooking(id, reason),
              'Booking cancelled.',
              message: payment.isEmpty
                  ? null
                  : 'The guest has paid. The amount is listed as a refund due.',
              min: 3,
              max: 500,
            ),
          ),
        if (_refund(r))
          adminAction(
            'Record the refund',
            () => form(
              'Record the refund',
              AdminForm(
                submit: 'Mark as refunded',
                intro: 'Send the money first, for example in Razorpay. This only records it.',
                fields: const [
                  AdminField('reference', 'Refund reference', min: 3, max: 80),
                  AdminField('note', 'Note (optional)', min: 0, max: 300),
                ],
                save: (v) => api.refundAdminTourismBooking(id, v),
              ),
              'Refund recorded.',
            ),
            primary: true,
          ),
      ],
    );
  }

  void _editBooking(Json r, {required bool guestOnly}) {
    final stay = r['kind'] == 'STAY';
    final paid = r['paidAt'] != null || r['payment'] != null;
    final fields = [
      if (!guestOnly) ...[
        AdminField.date('startDate', 'First day', initial: r['startDate']),
        if (stay)
          AdminField.date('endDate', 'Check-out day', initial: r['endDate']),
        AdminField.number('units', 'Units', 1, 10, initial: r['units']),
        if (stay)
          AdminField.number('guests', 'Guests', 1, 200, initial: r['guests']),
        if (!paid) ...[
          AdminField.number(
            'unitPriceInr',
            'Price for each (₹)',
            0,
            10000000,
            initial: r['unitPriceInr'],
          ),
          AdminField.number(
            'discountPct',
            'Discount (%)',
            0,
            90,
            initial: r['discountPct'],
          ),
        ],
      ],
      AdminField(
        'guestName',
        'Guest name',
        min: 2,
        max: 120,
        initial: r['guestName'],
      ),
      AdminField(
        'guestPhone',
        'Guest mobile',
        max: 16,
        initial: r['guestPhone'],
      ),
      AdminField(
        'specialRequests',
        'Special requests (optional)',
        min: 0,
        max: 500,
        lines: 2,
        initial: r['specialRequests'],
      ),
      const AdminField(
        'reason',
        'Reason, shown to the guest and partner',
        min: 3,
        max: 500,
        lines: 2,
      ),
    ];
    form(
      'Edit booking ${r['reference']}',
      AdminForm(
        submit: 'Save',
        intro: guestOnly
            ? 'The guest has checked in, so only their details can change.'
            : paid
            ? 'This booking is paid, so its price stays the same.'
            : null,
        fields: fields,
        save: (v) {
          final changed = {
            for (final e in v.entries)
              if (e.key == 'reason' || '${e.value}' != '${r[e.key] ?? ''}')
                e.key: e.value,
          };
          if (changed.length < 2) {
            throw const InputProblem('Nothing has changed.');
          }
          return api.updateAdminTourismBooking('${r['id']}', changed);
        },
      ),
      'Booking saved.',
    );
  }

  // ── Partners ──────────────────────────────────────────────────────────────
  Widget _partner(Json r) {
    final id = '${r['id']}';
    final name = '${r['businessName'] ?? 'Partner'}';
    final check = _map(r['verification']);
    final state = _check(r);
    final documents = [
      for (final d in (check['documents'] as List?) ?? const []) _map(d),
    ];
    final km = r['distanceKm'] as num?;
    return AdminCard(
      title: name,
      status:
          const {
            'VERIFIED': 'Verified',
            'REQUESTED': 'Waiting for a check',
            'NEEDS_CHANGES': 'Must fix documents',
          }[state] ??
          'Not verified',
      statusColor: adminStatusColor(
        state == 'NOT_REQUESTED' ? 'DISABLED' : state,
      ),
      facts: adminFacts([
        r['serviceType'],
        r['location'],
        if (km != null) '${km.toStringAsFixed(1)} km from the start',
        '${asInt(r['packageCount'])} packages',
        '${asInt(r['bookingCount'])} bookings',
        r['contactName'],
        r['contactPhone'],
        r['contactEmail'],
        if (r['accountSuspended'] == true) 'Account suspended',
      ]),
      body: [
        if (documents.isEmpty) 'No documents uploaded yet.',
        if (check['requestedAt'] != null)
          'Asked on ${formatInstant(check['requestedAt'])}',
        if ('${check['note'] ?? ''}'.isNotEmpty) 'Your note: ${check['note']}',
      ].join('\n'),
      actions: [
        for (final d in documents)
          adminAction(
            partnerDocTypes[d['docType']] ?? adminLabel(d['docType']),
            () => openAdminFile(
              context,
              name,
              () => api.getBytes(
                'admin/tourism/partners/$id/documents/${d['id']}',
              ),
            ),
          ),
        adminAction(
          state == 'VERIFIED' ? 'Remove the badge' : 'Ask to fix',
          () => noteRun(
            state == 'VERIFIED'
                ? 'Remove the verified badge?'
                : 'What must $name fix?',
            'Shown to the partner',
            state == 'VERIFIED' ? 'Remove' : 'Send',
            (note) => api.verifyAdminTourismPartner(id, false, note),
            'The partner was told.',
            min: 3,
            max: 500,
          ),
        ),
        if (state != 'VERIFIED' && documents.isNotEmpty)
          adminAction(
            'Verify',
            () => run(
              () => api.verifyAdminTourismPartner(id, true, ''),
              '$name is verified.',
            ),
            primary: true,
          ),
      ],
    );
  }

  // ── Reviews ───────────────────────────────────────────────────────────────
  Widget _review(Json r) {
    final id = '${r['id']}';
    final hidden = r['hidden'] == true;
    return AdminCard(
      title: '${r['rating']} of 5 from ${r['authorName'] ?? 'a guest'}',
      status: hidden ? 'Hidden' : 'Shown',
      statusColor: adminStatusColor(hidden ? 'HIDDEN' : 'ACTIVE'),
      facts: adminFacts([
        r['packageTitle'],
        r['partnerName'],
        r['bookingReference'],
        formatInstant(r['createdAt']),
      ]),
      body: [
        '${r['comment'] ?? ''}',
        if (r['partnerReply'] != null) 'Partner: ${r['partnerReply']}',
        if (hidden && r['hiddenReason'] != null)
          'Hidden because: ${r['hiddenReason']}',
      ].where((t) => t.isNotEmpty).join('\n\n'),
      actions: [
        if (hidden)
          adminAction(
            'Show again',
            () => run(
              () => api.setAdminTourismReviewHidden(id, false),
              'The review is shown again.',
            ),
          )
        else
          adminAction(
            'Hide',
            () => noteRun(
              'Hide this review?',
              'Reason, shown to the guest and partner',
              'Hide',
              (reason) => api.setAdminTourismReviewHidden(id, true, reason),
              'Review hidden.',
              min: 3,
            ),
          ),
      ],
    );
  }
}
