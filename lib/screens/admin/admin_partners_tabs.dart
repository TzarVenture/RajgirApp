import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import '../../core/utils/vendors.dart';
import 'admin_widgets.dart';

String _biz(Json? r) => '${r?['businessName'] ?? 'the vendor'}';

/// What sponsors offered to provide.
class AdminSponsorsTab extends StatefulWidget {
  const AdminSponsorsTab({super.key});

  @override
  State<AdminSponsorsTab> createState() => _AdminSponsorsTabState();
}

class _AdminSponsorsTabState extends AdminState<AdminSponsorsTab> {
  Future<List<Json>> _submissions(String key) async => [
    for (final e
        in ((await api.getAdminSponsorSubmissions())[key] as List?) ?? const [])
      (e as Map).cast<String, dynamic>(),
  ];

  static bool _open(Json r) =>
      const {'PENDING', 'IN_DISCUSSION'}.contains('${r['status']}');

  AdminSection _section(String label, String key, {required bool offer}) =>
      AdminSection(
        label: label,
        load: () => _submissions(key),
        waiting: _open,
        card: (r) => _card(r, offer: offer),
        empty: offer ? 'No sponsor offers yet' : 'No giveaways yet',
        searchHint: 'Brand or title',
        search: (r) => [r['brandName'], r['title'], contactOf(r)['email']],
        filters: {
          'All': (_) => true,
          'To decide': _open,
          'Approved': (r) => r['status'] == 'APPROVED',
          'Rejected': (r) => r['status'] == 'REJECTED',
        },
      );

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      _section('Sponsor offers', 'offers', offer: true),
      _section('Giveaways', 'giveaways', offer: false),
    ],
  );

  Widget _card(Json r, {required bool offer}) {
    final id = '${r['id']}';
    final status = '${r['status']}';
    final note = '${r['adminNote'] ?? ''}';
    void decide(String decision, String title, String submit, String done) =>
        noteRun(
          title,
          'Note for the sponsor (optional)',
          submit,
          (note) => offer
              ? api.reviewAdminSponsorOffer(id, decision, note: note)
              : api.reviewAdminSponsorGiveaway(
                  id,
                  decision,
                  note: note,
                  isActive: decision == 'approve' ? true : null,
                ),
          done,
          max: 500,
          initial: note,
        );
    return AdminCard(
      title: '${r['title'] ?? ''}',
      status: status,
      facts: adminFacts([
        r['brandName'],
        if (r['tierInterest'] != null) '${r['tierInterest']} tier',
        if (offer) r['offerCategory'] else adminLabel(r['distributionChannel']),
        r['estimatedValue'],
        if (r['quantity'] != null) 'Quantity: ${r['quantity']}',
        if (r['targetAudience'] != null) 'For ${r['targetAudience']}',
        if (r['couponCode'] != null) 'Code ${r['couponCode']}',
        contactOf(r)['email'],
        formatInstant(r['createdAt']),
      ]),
      body: [
        '${r['description'] ?? ''}',
        if (note.isNotEmpty) 'Your note: $note',
      ].where((t) => t.isNotEmpty).join('\n\n'),
      actions: [
        adminAction(
          'Delete',
          () => confirmRun(
            'Delete "${r['title']}"?',
            '${r['brandName'] ?? 'The sponsor'} is told that it was removed.',
            'Delete',
            () => offer
                ? api.deleteAdminSponsorOffer(id)
                : api.deleteAdminSponsorGiveaway(id),
            offer ? 'Offer deleted.' : 'Giveaway deleted.',
          ),
        ),
        if (status != 'REJECTED')
          adminAction(
            'Reject',
            () => decide('reject', 'Reject this?', 'Reject', 'Rejected.'),
          ),
        if (status != 'IN_DISCUSSION')
          adminAction(
            'Discuss',
            () => decide(
              'discuss',
              'Start a discussion?',
              'Send',
              'Marked as in discussion.',
            ),
          ),
        if (status != 'APPROVED')
          adminAction(
            'Approve',
            () => decide('approve', 'Approve this?', 'Approve', 'Approved.'),
            primary: true,
          ),
      ],
    );
  }
}

/// Expo vendors, the stalls they book and what they paid.
class AdminVendorsTab extends StatefulWidget {
  const AdminVendorsTab({super.key});

  @override
  State<AdminVendorsTab> createState() => _AdminVendorsTabState();
}

class _AdminVendorsTabState extends AdminState<AdminVendorsTab> {
  static bool Function(Json) _is(String status) =>
      (r) => '${r['status']}' == status;
  static bool _food(Json r) => isFoodVendor(r['stallCategory'], r['stallSize']);
  static bool _toVerify(Json r) =>
      _food(r) &&
      r['complianceVerifiedAt'] == null &&
      r['status'] != 'rejected';
  static bool _refund(Json r) => r['status'] == 'REFUND_DUE';

  /// available, checkout, allocated or disabled.
  static String _state(Json s) =>
      s['status'] == 'ALLOCATED' || s['vendorId'] != null
      ? 'allocated'
      : s['inCheckout'] == true
      ? 'checkout'
      : s['status'] == 'DISABLED'
      ? 'disabled'
      : 'available';

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Vendors',
        load: () async => [
          for (final r in await api.getAdminApplications())
            if (r['type'] == 'vendor') r,
        ],
        waiting: _is('pending'),
        card: _vendor,
        empty: 'No vendors yet',
        searchHint: 'Business, contact, email or stall',
        search: (r) => [
          r['businessName'],
          contactOf(r)['fullName'],
          contactOf(r)['email'],
          contactOf(r)['phone'],
          r['stallNumber'],
          r['stallCategory'],
        ],
        filters: {
          'All': (_) => true,
          'Pending': _is('pending'),
          'FSSAI to verify': _toVerify,
          'Approved': _is('approved'),
          'Has a stall': _is('stall_allocated'),
          'Rejected': _is('rejected'),
        },
      ),
      AdminSection(
        label: 'Expo stalls',
        load: api.getAdminStalls,
        card: _stall,
        empty: 'No stalls yet',
        searchHint: 'Stall, zone or vendor',
        search: (r) => [
          r['stallNumber'],
          r['expoZone'],
          (r['vendor'] as Map?)?['businessName'],
        ],
        filters: {
          'All': (_) => true,
          'On sale': (r) => _state(r) == 'available',
          'Booked': (r) => _state(r) == 'allocated',
          'Being paid': (r) => _state(r) == 'checkout',
          'Off sale': (r) => _state(r) == 'disabled',
        },
        actions: [adminAction('Add stalls', _addStalls, primary: true)],
      ),
      AdminSection(
        label: 'Stall payments',
        load: api.getAdminStallOrders,
        waiting: _refund,
        card: _order,
        empty: 'No stall payments yet',
        searchHint: 'Receipt, vendor, stall or payment ID',
        search: (r) => [
          r['receipt'],
          _orderVendor(r),
          r['payerEmail'],
          r['stallNumber'],
          r['providerPaymentId'],
        ],
        filters: {
          'All': (_) => true,
          'Refund due': _refund,
          'Paid': _is('PAID'),
          'Refunded': _is('REFUNDED'),
        },
        header: (rows) {
          num sum(Iterable<Json> of, String key) =>
              of.fold<num>(0, (n, r) => n + ((r[key] as num?) ?? 0));
          final paid = rows.where(_is('PAID'));
          return AdminFigures([
            (
              label: 'Collected',
              value: formatInr(sum(paid, 'amount')),
              onTap: null,
            ),
            (
              label: 'of which GST',
              value: formatInr(sum(paid, 'gstAmount')),
              onTap: null,
            ),
            (
              label: 'Refunds due',
              value: formatInr(sum(rows.where(_refund), 'amount')),
              onTap: null,
            ),
          ]);
        },
        export: (
          name: 'stall-payments',
          header: const [
            'Receipt',
            'Vendor',
            'Stall',
            'Amount',
            'GST',
            'Status',
            'Payment ID',
            'Method',
            'Paid at',
            'Refund reference',
          ],
          row: (r) => [
            r['receipt'],
            _orderVendor(r),
            r['stallNumber'],
            r['amount'],
            r['gstAmount'],
            r['status'],
            r['providerPaymentId'],
            r['method'],
            formatInstant(r['paidAt']),
            r['refundReference'],
          ],
        ),
      ),
    ],
  );

  // ── Vendors ───────────────────────────────────────────────────────────────
  Widget _vendor(Json r) {
    final id = '${r['id']}';
    final name = _biz(r);
    final status = '${r['status'] ?? 'pending'}';
    final contact = contactOf(r);
    final verified = r['complianceVerifiedAt'] != null;
    final stall = '${r['stallNumber'] ?? ''}';
    final paid = asInt(r['paidStallOrders']) > 0;
    Future<void> review(String decision) =>
        api.reviewAdminApplication('vendor', id, decision: decision);
    return AdminCard(
      title: name,
      status: status,
      facts: adminFacts([
        vendorCategoryLabel(r['stallCategory'], r['categoryOther']),
        if (stall.isNotEmpty) 'Stall $stall, ${r['expoZone'] ?? ''}',
        if (_food(r) || r['fssaiNumber'] != null)
          verified
              ? 'FSSAI verified'
              : r['hasFssaiDocument'] == true
              ? 'FSSAI to verify'
              : 'No FSSAI certificate yet',
        if (asInt(r['refundDueOrders']) > 0) 'Refund due',
        if (r['accountStatus'] == 'SUSPENDED') 'Account suspended',
        contact['fullName'],
        contact['phone'],
      ]),
      body: !verified && r['complianceNote'] != null
          ? 'Asked to fix: ${r['complianceNote']}'
          : '',
      actions: [
        adminAction(
          'Details',
          () => showAdminDetails(context, name, {
            'Contact': adminFacts([
              contact['fullName'],
              contact['email'],
              contact['phone'],
            ]),
            'Applied': formatInstant(r['submittedAt']),
            'Category': adminFacts([r['stallCategory'], r['categoryOther']]),
            'Size asked for': r['stallSize'],
            'Power': r['electricPowerRequired'] == true ? 'Needed' : 'No',
            'FSSAI number': r['fssaiNumber'],
            'FSSAI verified': formatInstant(r['complianceVerifiedAt']),
            'Move-in': r['moveInSlot'],
            'Notes': r['adminNotes'],
          }),
        ),
        if (r['hasFssaiDocument'] == true)
          adminAction(
            'View certificate',
            () => openAdminFile(
              context,
              'FSSAI, $name',
              () => api.getBytes('admin/vendors/$id/fssai-document'),
            ),
          ),
        if (status != 'rejected' && (_food(r) || r['fssaiNumber'] != null)) ...[
          adminAction(
            'Ask to fix FSSAI',
            () => noteRun(
              'What must $name fix?',
              'Shown to the vendor',
              'Send',
              (note) => api.setAdminVendorCompliance(id, false, note: note),
              'The vendor was asked to fix it.',
              min: 3,
            ),
          ),
          if (!verified)
            adminAction(
              'Verify FSSAI',
              () => run(
                () => api.setAdminVendorCompliance(id, true),
                'FSSAI verified.',
              ),
            ),
        ],
        if (status != 'rejected')
          adminAction(
            'Reject',
            () => confirmRun(
              'Reject $name?',
              [
                'Their account is suspended.',
                if (stall.isNotEmpty) 'Stall $stall goes back on sale.',
                if (paid) 'Their payment is listed under Stall payments as a refund due.',
              ].join(' '),
              'Reject',
              () => review('reject'),
              '$name rejected.',
            ),
          ),
        if (status == 'approved' || status == 'stall_allocated')
          adminAction(
            stall.isEmpty ? 'Give a stall' : 'Move to another stall',
            () => _allocate(r),
            primary: stall.isEmpty,
          )
        else
          adminAction(
            status == 'rejected' ? 'Approve again' : 'Approve',
            () => run(() => review('approve'), '$name approved.'),
            primary: true,
          ),
      ],
    );
  }

  Future<void> _allocate(Json r) async {
    final List<Json> stalls;
    try {
      stalls = await api.getAdminStalls();
    } catch (_) {
      // The list shows its own error; a new number can still be typed.
      return run(
        () async => throw const InputProblem(
          'The stalls could not be loaded. Please try again.',
        ),
        '',
      );
    }
    if (!mounted) return;
    const other = '+';
    final current = '${r['stallNumber'] ?? ''}';
    final free = [
      for (final s in stalls)
        if (_state(s) == 'available' || _state(s) == 'disabled')
          if ('${s['stallNumber']}' != current) s,
    ];
    bool isNew(Json v) => v['stall'] == other;
    await form(
      'Stall for ${_biz(r)}',
      AdminForm(
        submit: 'Save',
        intro:
            'For a free stall or one paid for outside the app. The vendor asked for: ${r['stallSize'] ?? 'any size'}.',
        fields: [
          AdminField.choice(
            'stall',
            'Stall',
            {
              if (current.isNotEmpty) current: '$current (now)',
              for (final s in free)
                '${s['stallNumber']}': adminFacts([
                  s['stallNumber'],
                  s['expoZone'],
                  s['stallSize'],
                ]),
              other: 'A new stall number',
            },
            initial: current.isNotEmpty
                ? current
                : '${free.firstOrNull?['stallNumber'] ?? other}',
          ),
          AdminField('stallNumber', 'New stall number', max: 32, when: isNew),
          AdminField(
            'expoZone',
            'Expo zone',
            max: 64,
            initial: 'Main Expo Hall',
            when: isNew,
          ),
          AdminField.number(
            'fee',
            'Fee (₹)',
            1,
            1000000,
            initial: 5000,
            when: isNew,
          ),
          AdminField(
            'moveInSlot',
            'Move-in time (optional)',
            min: 0,
            max: 80,
            initial: r['moveInSlot'],
          ),
          AdminField(
            'adminNotes',
            'Note for the vendor (optional)',
            min: 0,
            max: 300,
            lines: 2,
            initial: r['adminNotes'],
          ),
        ],
        save: (v) => api.allocateAdminStall('${r['id']}', {
          'stallNumber': isNew(v) ? v['stallNumber'] : v['stall'],
          'expoZone': v['expoZone'],
          'fee': v['fee'],
          'moveInSlot': v['moveInSlot'],
          'adminNotes': v['adminNotes'],
        }),
      ),
      'Stall saved.',
    );
  }

  // ── Stalls ────────────────────────────────────────────────────────────────
  Widget _stall(Json r) {
    final id = '${r['id']}';
    final number = '${r['stallNumber'] ?? ''}';
    final state = _state(r);
    final vendor = (r['vendor'] as Map?)?.cast<String, dynamic>();
    return AdminCard(
      title: 'Stall $number',
      status: const {
        'available': 'On sale',
        'allocated': 'Booked',
        'checkout': 'Being paid',
        'disabled': 'Off sale',
      }[state],
      statusColor: adminStatusColor(
        const {
          'available': 'ACTIVE',
          'allocated': 'ACTIVE',
          'disabled': 'DISABLED',
        }[state],
      ),
      facts: adminFacts([
        r['expoZone'],
        r['stallSize'],
        formatInr((r['fee'] as num?) ?? 0),
        r['allowedCategory'] == null ? null : 'Only ${r['allowedCategory']}',
        if (r['moveInSlot'] != null) 'Move-in ${r['moveInSlot']}',
        if (vendor != null) _biz(vendor),
        if (state == 'allocated' && r['allocatedAt'] != null)
          'since ${formatInstant(r['allocatedAt'])}',
      ]),
      body: '${r['notes'] ?? ''}',
      actions: [
        if (state == 'allocated') ...[
          adminAction(
            'Take back',
            () => confirmRun(
              'Take stall $number back without a refund?',
              'The stall goes back on sale and ${_biz(vendor)} loses it. Use this '
                  'when you will move the vendor to another stall.',
              'Take back',
              () => api.unassignAdminStall(id, refund: false),
              'Stall $number taken back.',
            ),
          ),
          adminAction(
            'Take back and refund',
            () => confirmRun(
              'Take stall $number back and refund?',
              'The stall goes back on sale. The payment of ${_biz(vendor)} is '
                  'listed under Stall payments as a refund due.',
              'Take back and refund',
              () => api.unassignAdminStall(id, refund: true),
              'Stall $number taken back.',
            ),
          ),
        ],
        if (state == 'available' || state == 'disabled') ...[
          adminAction(
            'Delete',
            () => confirmRun(
              'Delete stall $number?',
              'Earlier payments for it are kept.',
              'Delete',
              () => api.deleteAdminStall(id),
              'Stall $number deleted.',
            ),
          ),
          adminAction(
            state == 'disabled' ? 'Put on sale' : 'Take off sale',
            () => run(
              () => api.setAdminStallStatus(
                id,
                state == 'disabled' ? 'AVAILABLE' : 'DISABLED',
              ),
              'Stall updated.',
            ),
          ),
        ],
      ],
    );
  }

  void _addStalls() => form(
    'Add stalls',
    AdminForm(
      submit: 'Put on sale',
      fields: [
        const AdminField(
          'numbers',
          'Stall numbers, such as A-12, A-13',
          max: 3500,
          lines: 2,
          hint: 'Separate them with commas, spaces or new lines.',
        ),
        const AdminField(
          'expoZone',
          'Expo zone',
          max: 64,
          initial: 'Main Expo Hall',
        ),
        AdminField.choice('stallSize', 'Size', {
          for (final (value, label) in vendorStallSizes) value: label,
        }, initial: vendorStallSizes.first.$1),
        const AdminField.number(
          'fee',
          'Fee with GST (₹)',
          1,
          1000000,
          initial: 5000,
        ),
        AdminField.choice('allowedCategory', 'Who can book', {
          '': 'Every vendor',
          for (final (value, label) in vendorCategories)
            value: value == otherVendorCategory
                ? 'Only other goods'
                : 'Only $label',
        }, initial: ''),
        const AdminField(
          'moveInSlot',
          'Move-in time (optional)',
          min: 0,
          max: 80,
        ),
        const AdminField(
          'notes',
          'What the stall includes (optional)',
          min: 0,
          max: 300,
          lines: 2,
        ),
      ],
      save: (v) async {
        final numbers = {
          for (final n in '${v['numbers']}'.split(RegExp(r'[\s,;]+')))
            if (n.isNotEmpty) n,
        }.toList();
        if (numbers.isEmpty || numbers.length > 100) {
          throw const InputProblem('Add 1 to 100 stalls at a time.');
        }
        if (numbers.any((n) => n.length > 32)) {
          throw const InputProblem('Keep each stall number to 32 characters.');
        }
        await api.releaseAdminStalls({
          for (final e in v.entries)
            if (e.key != 'numbers') e.key: e.value == '' ? null : e.value,
          'stallNumbers': numbers,
        });
        return numbers.length == 1
            ? 'The stall is on sale.'
            : '${numbers.length} stalls are on sale.';
      },
    ),
    'Stalls are on sale.',
  );

  // ── Stall payments ────────────────────────────────────────────────────────
  static String _orderVendor(Json r) =>
      '${(r['vendor'] as Map?)?['businessName'] ?? r['businessName'] ?? 'Vendor'}';

  Widget _order(Json r) => AdminCard(
    title: '${formatInr((r['amount'] as num?) ?? 0)} from ${_orderVendor(r)}',
    status: r['status'] == 'CREATED' ? 'Not paid' : '${r['status']}',
    statusColor: adminStatusColor(r['status']),
    facts: adminFacts([
      if (r['stallNumber'] != null) 'Stall ${r['stallNumber']}',
      'GST ${formatInr((r['gstAmount'] as num?) ?? 0)}',
      r['method'],
      r['providerPaymentId'],
      r['receipt'],
      formatInstant(r['paidAt'] ?? r['createdAt']),
    ]),
    body: [
      if (r['failureReason'] != null) '${r['failureReason']}',
      if (r['refundReference'] != null)
        'Refunded ${formatInstant(r['refundedAt'])}, reference ${r['refundReference']}',
    ].join('\n'),
    actions: [
      if (_refund(r))
        adminAction(
          'Record the refund',
          () => form(
            'Record the refund',
            AdminForm(
              submit: 'Mark as refunded',
              intro: 'Send the money first, for example in Razorpay. This only records it.',
              fields: const [
                AdminField('reference', 'Refund reference', max: 80),
                AdminField('note', 'Note (optional)', min: 0, max: 300),
              ],
              save: (v) => api.refundAdminStallOrder('${r['id']}', v),
            ),
            'Refund recorded.',
          ),
          primary: true,
        ),
    ],
  );
}
