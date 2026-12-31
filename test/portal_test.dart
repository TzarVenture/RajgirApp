import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rajgir_marathon/config/app_theme.dart';
import 'package:rajgir_marathon/core/api/api_client.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/screens/group_partner/bulk_runner_upload_sheet.dart';
import 'package:rajgir_marathon/screens/group_partner/business_profile_screen.dart';
import 'package:rajgir_marathon/screens/group_partner/group_partner_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/group_partner/group_partner_registration_screen.dart';
import 'package:rajgir_marathon/screens/group_partner/portal_profile_screen.dart';
import 'package:rajgir_marathon/screens/group_partner/tourism_partner_section.dart';
import 'package:rajgir_marathon/widgets/ui.dart';

import 'support/fixtures.dart' as shared;
import 'support/harness.dart';

/// The group and partner portals: every tab on every device, and the rules of the server.

typedef Json = Map<String, dynamic>;

const _long = 'The Ancient Nalanda Heritage Residency, Restaurant and Spa';
const _identity = {
  'firstName': 'Venkatanarasimha',
  'lastName': 'Rajuvaripeta',
  'fullName': 'Venkatanarasimha Rajuvaripeta',
  'email': 'venkatanarasimharajuvaripeta@example-organisation.com',
  'phone': '9876543210',
};

Json _runner([Json more = const {}]) => {
  'userId': 'u1',
  ..._identity,
  'registrationNumber': 'RJM27-FULL-000123',
  'initialTempPassword': 'Rajgir-8421-Xy',
  'distance': '42.2 KM',
  'ageOnRaceDay': 34,
  'bibName': 'VENKATANARASIMHA RAJ',
  'tshirtSize': 'XXL',
  'paymentStatus': 'CONFIRMED',
  'registrationSource': 'CORPORATE_REGISTERED',
  'dateOfBirth': '1993-02-01T00:00:00Z',
  'gender': 'Male',
  'bloodGroup': 'O+',
  'emergencyName': 'Sunita Devi',
  'emergencyRelation': 'Mother',
  'emergencyPhone': '9876543211',
  'medicalNotes': 'Asthma',
  'estimatedFinishTime': '4:30',
  'city': 'Patna',
  'state': 'Bihar',
  'pincode': '800001',
  ...more,
};

Json _group(String role, Json profile, {int left = 0, Json? runner}) => {
  'role': role,
  'identity': _identity,
  'profile': profile,
  'quota': {
    'used': 50 - left,
    'maxRunnerQuota': 50,
    'remaining': left,
    'appealStatus': 'REJECTED',
  },
  'runners': [runner ?? _runner()],
};

final _corporate = _group('CORPORATE_MANAGER', {
  'companyName': _long,
  'officialEmailDomain': 'the-ancient-nalanda-heritage.example',
  'designation': 'Head of employee wellness',
  'estimatedPasses': 50,
  'gstin': null,
  'csrFocus': 'Employee Health & Wellness',
});
final _school = _group('SCHOOL_COORDINATOR', {
  'schoolName': _long,
  'boardAffiliation': 'Bihar State Board (BSEB)',
  'teacherInCharge': 'Venkatanarasimha Rajuvaripeta',
  'teacherDesignation': 'Physical Education Head',
  'parentalConsentAgreed': false,
  'city': 'Rajgir',
}, left: 10);
final _team = _group('TEAM_CAPTAIN', {
  'teamName': _long,
  'teamJoinCode': 'RAJ-4821',
  'city': 'Patna',
  'estimatedMembers': 40,
}, left: 10);

Json _partner(String role, Json profile) => {
  'role': role,
  'accountStatus': 'ACTIVE',
  'identity': _identity,
  'profile': profile,
};

const _vendorProfile = {
  'businessName': _long,
  'stallCategory': 'Street Food & Snacks',
  'stallSize': 'Outdoor Food Kiosk Space',
  'electricPowerRequired': true,
  'adminNotes': 'Bring your own fire extinguisher and a spare cable.',
  'hasFssaiDocument': true,
  'fssaiDocUploadedAt': '2027-02-01T10:00:00Z',
  'status': 'approved',
};
const _stall = {
  'id': 's1',
  'stallNumber': 'A-12',
  'expoZone': 'Main expo hall',
  'stallSize': 'Outdoor Food Kiosk Space',
  'fee': 125000,
  'powerFee': 0,
  'eligible': true,
  'matchesRequestedSize': true,
  'notes': 'Includes one table, two chairs and a 220V socket.',
};
const _orders = [
  {
    'id': 'x1',
    'receipt': 'STALL-A-12-abcd1234',
    'stallNumber': 'A-12',
    'expoZone': 'Main expo hall',
    'amount': 125000,
    'gstAmount': 19068,
    'status': 'REFUND_DUE',
    'failureReason': 'The stall was given to another vendor.',
    'providerPaymentId': 'pay_ABCDEFGHIJKLMN',
    'paidAt': '2027-10-01T10:00:00Z',
  },
  {
    'id': 'x2',
    'receipt': 'STALL-B-1-abcd1234',
    'stallNumber': 'B-1',
    'amount': 5000,
    'gstAmount': 763,
    'status': 'REFUNDED',
    'refundReference': 'rfnd_ABCDEFGHIJKLMN',
    'refundedAt': '2027-10-02T10:00:00Z',
  },
];
Json _stalls({Object? mine, String status = 'approved'}) => {
  'vendorStatus': status,
  'allocatedStall': mine,
  'availableStalls': [
    _stall,
    {
      ..._stall,
      'id': 's2',
      'stallNumber': 'B-1',
      'eligible': false,
      'allowedCategory': 'Sports Tech & Wearables',
    },
  ],
};

Json _booking(String status, [Json more = const {}]) => {
  'id': status,
  'reference': 'RJT-2027-000123',
  'status': status,
  'kind': 'STAY',
  'packageTitle': 'Deluxe room with breakfast',
  'startDate': '2027-11-19',
  'endDate': '2027-11-22',
  'nights': 3,
  'units': 2,
  'guests': 4,
  'unitPriceInr': 4500,
  'discountPct': 10,
  'totalInr': 24300,
  'guestName': 'Venkatanarasimha Rajuvaripeta',
  ...more,
};

Json _tourism(
  List<Json> bookings, {
  String status = 'approved',
  String package = 'DRAFT',
}) => {
  'partners/dashboard': _partner('TOURISM_PARTNER', {
    'businessName': _long,
    'serviceType': 'Hotel / Resort',
    'location': 'Near the ropeway, Rajgir',
    'status': status,
  }),
  'tourism/partner/bookings': bookings,
  'tourism/partner/packages': {
    'packages': [
      {
        ...shared.tourismPackage,
        'status': package,
        'bookingCounts': {'REQUESTED': 2, 'CONFIRMED': 5},
      },
    ],
  },
  'tourism/partner/details': {
    'verification': {
      'state': 'VERIFIED',
      'verifiedAt': '2027-02-01T10:00:00Z',
      'documents': [
        {
          'id': 'd1',
          'docType': 'HOTEL_REGISTRATION',
          'uploadedAt': '2027-01-01T10:00:00Z',
        },
      ],
    },
  },
  'tourism/partner/reviews': {
    'average': 4.5,
    'count': 1,
    'reviews': [
      {
        'id': 'v1',
        'authorName': 'Venkatanarasimha Rajuvaripeta',
        'rating': 2,
        'comment': 'The room was clean but far from the start line.',
        'packageTitle': 'Deluxe room with breakfast',
        'bookingReference': 'RJT-2027-000120',
        'stayDate': '2027-11-19',
        'hidden': true,
        'hiddenReason': 'Names a member of staff',
        'partnerReply': 'Thank you.',
        'partnerRepliedAt': '2027-11-25T10:00:00Z',
      },
    ],
  },
};

final _sent = <(String, String, Json)>[];

/// Answers with [data] first, then the shared fixtures. Call it after [signIn].
void _serve(ApiRole role, Map<String, Object?> data) {
  _sent.clear();
  final me = testUser(role).toJson();
  ApiClient().httpClient = MockClient((req) async {
    final path = req.url.path.replaceFirst('/api/v1/', '');
    if (req.method != 'GET') {
      final body = req.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(req.body);
      _sent.add((req.method, path, (body as Map).cast<String, dynamic>()));
    }
    final body = path == 'auth/me'
        ? {'user': me, ...me}
        : data['${req.method} $path'] ??
              (req.method == 'GET'
                  ? data[path] ??
                        shared.fixtures['$path ${role.name}'] ??
                        shared.fixtures[path]
                  : {'success': true});
    if (body == null) return http.Response('{"message":"Not found"}', 404);
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  });
}

Widget Function() _portal(
  ApiRole role,
  Map<String, Object?> data, [
  String section = 'overview',
]) => () {
  _serve(role, data);
  return GroupPartnerDashboardScreen(initialSection: section);
};

/// Shows [screen] on a tall phone, so everything on it can be tapped.
Future<void> _show(
  WidgetTester tester,
  ApiRole role,
  Map<String, Object?> data,
  Widget screen,
) async {
  signIn(role);
  _serve(role, data);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(420, 3200);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (_, child) => AppFrame(child: child!),
      home: screen,
    ),
  );
  await _wait(tester);
}

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await _wait(tester);
}

Finder _input(String label) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == label,
);

void main() {
  setUpAll(setUpApp);

  // ------------------------------------------------------------------ layout
  testFits(
    'Company portal',
    _portal(ApiRole.CORPORATE_MANAGER, {'groups/dashboard': _corporate}),
    role: ApiRole.CORPORATE_MANAGER,
    tabs: ['Roster', 'GST and billing'],
    shows: 'Not provided yet',
  );
  testFits(
    'School portal',
    _portal(ApiRole.SCHOOL_COORDINATOR, {'groups/dashboard': _school}),
    role: ApiRole.SCHOOL_COORDINATOR,
    tabs: ['Roster', 'Consent'],
    shows: 'Parental consent pending',
  );
  testFits(
    'Team portal',
    _portal(ApiRole.TEAM_CAPTAIN, {'groups/dashboard': _team}),
    role: ApiRole.TEAM_CAPTAIN,
    tabs: ['Roster'],
    shows: 'Independent',
  );
  testFits(
    'Sponsor portal',
    _portal(ApiRole.SPONSOR, {}),
    role: ApiRole.SPONSOR,
    tabs: ['Offers and giveaways'],
    shows: 'Approved proposal',
  );
  testFits(
    'Rejected sponsor',
    _portal(ApiRole.SPONSOR, {
      'partners/dashboard': _partner('SPONSOR', {
        'brandName': _long,
        'status': 'rejected',
      }),
    }, 'deliverables'),
    role: ApiRole.SPONSOR,
    shows: 'You cannot send offers or giveaways',
  );
  testFits(
    'Vendor portal',
    _portal(ApiRole.VENDOR, {
      'partners/dashboard': _partner('VENDOR', _vendorProfile),
      'partners/vendor/stalls': _stalls(),
      'partners/vendor/orders': _orders,
    }),
    role: ApiRole.VENDOR,
    tabs: ['Stall', 'Payments', 'Food safety'],
    shows: 'rfnd_ABCDEFGHIJKLMN',
  );
  testFits(
    'Vendor with a stall',
    _portal(ApiRole.VENDOR, {
      'partners/dashboard': _partner('VENDOR', _vendorProfile),
      'partners/vendor/stalls': _stalls(
        mine: {..._stall, 'allocatedAt': '2027-10-01T10:00:00Z'},
        status: 'stall_allocated',
      ),
      'partners/vendor/orders': <Object>[],
    }, 'stalls'),
    role: ApiRole.VENDOR,
    tabs: ['Payments'],
    shows: 'Kund Ground, Rajgir',
  );
  testFits(
    'Tourism portal',
    _portal(
      ApiRole.TOURISM_PARTNER,
      _tourism([
        _booking('REQUESTED', {'specialRequests': shared.longText}),
        _booking('CONFIRMED', {
          'startDate': '2026-01-01',
          'guestPhone': '9876543210',
          'guestEmail': _identity['email'],
        }),
      ], package: 'APPROVED'),
    ),
    role: ApiRole.TOURISM_PARTNER,
    tabs: ['Packages', 'Bookings', 'Accepted and confirmed (1)', 'Reviews'],
    shows: 'Hidden by the organisers: Names a member of staff',
  );
  for (final (role, profile) in [
    (ApiRole.CORPORATE_MANAGER, _corporate['profile'] as Json),
    (ApiRole.VENDOR, {..._vendorProfile, 'stallNumber': 'A-12'}),
    (
      ApiRole.SPONSOR,
      {
        'brandName': _long,
        'status': 'approved',
        'proposalDeliverables': shared.longText,
      },
    ),
  ]) {
    testFits(
      '${role.name} profile form',
      () => PortalProfileScreen(
        role: role.name,
        identity: _identity,
        profile: profile,
      ),
      role: role,
      shows: 'Contact person',
    );
  }
  testFits(
    'Package form for staff',
    () => TourismPackageForm(
      package: {...shared.tourismPackage},
      askReason: true,
      onSave: (_) async {},
    ),
    role: ApiRole.SUPER_ADMIN,
    shows: 'Reason for the change',
  );
  testFits(
    'Bulk upload',
    () => const Material(
      child: BulkRunnerUploadSheet(
        memberLabel: 'Student',
        defaultRelation: 'Parent / Guardian',
        defaultCity: 'Rajgir',
      ),
    ),
    role: ApiRole.SCHOOL_COORDINATOR,
    shows: 'Save a template',
  );

  // ------------------------------------------------------------------ profile
  testWidgets('a company can add its GST details, and only changes are sent', (
    tester,
  ) async {
    await _show(
      tester,
      ApiRole.CORPORATE_MANAGER,
      {},
      PortalProfileScreen(
        role: 'CORPORATE_MANAGER',
        identity: _identity,
        profile: _corporate['profile'] as Json,
      ),
    );
    await tester.enterText(_input('GSTIN'), '10AAACT2727Q1ZB');
    await tester.enterText(_input('CSR focus'), '');
    await _tap(tester, 'Save');
    final (method, path, body) = _sent.single;
    expect('$method $path', 'PATCH groups/profile');
    expect(body, {
      'firstName': 'Venkatanarasimha',
      'lastName': 'Rajuvaripeta',
      'gstin': '10AAACT2727Q1ZB',
      'notes': '',
    });
  });

  testWidgets('a food vendor must give a 14-digit FSSAI number', (
    tester,
  ) async {
    await _show(
      tester,
      ApiRole.VENDOR,
      {},
      const PortalProfileScreen(
        role: 'VENDOR',
        identity: _identity,
        profile: _vendorProfile,
      ),
    );
    await _tap(tester, 'Save');
    expect(_sent, isEmpty);
    expect(
      find.text('Food and drink vendors need this number'),
      findsOneWidget,
    );
    await tester.enterText(_input('FSSAI number (required)'), '10014022002727');
    await _tap(tester, 'Save');
    expect(_sent.single.$3['fssaiNumber'], '10014022002727');
    expect(_sent.single.$3.containsKey('stallCategory'), isFalse);
  });

  testWidgets('an allocated stall locks the category; approval locks the '
      'proposal', (tester) async {
    await _show(
      tester,
      ApiRole.VENDOR,
      {},
      PortalProfileScreen(
        role: 'VENDOR',
        identity: _identity,
        profile: {..._vendorProfile, 'status': 'stall_allocated'},
      ),
    );
    final menus = tester.widgetList<DropdownButton<String>>(
      find.byType(DropdownButton<String>),
    );
    expect(menus, hasLength(2));
    expect(menus.every((m) => m.onChanged == null), isTrue);

    await _show(
      tester,
      ApiRole.SPONSOR,
      {},
      const PortalProfileScreen(
        key: ValueKey('sponsor'),
        role: 'SPONSOR',
        identity: _identity,
        profile: {
          'brandName': _long,
          'status': 'approved',
          'proposalDeliverables': 'Water at km 10',
        },
      ),
    );
    expect(
      tester.widget<TextField>(_input('Approved proposal')).readOnly,
      isTrue,
    );
  });

  // ------------------------------------------------------------------ roster
  testWidgets('the first password is hidden until asked for', (tester) async {
    await _show(tester, ApiRole.TEAM_CAPTAIN, {
      'groups/dashboard': _team,
    }, const GroupPartnerDashboardScreen(initialSection: 'roster'));
    expect(find.textContaining('Rajgir-8421-Xy'), findsNothing);
    await _tap(tester, 'Show');
    expect(find.textContaining('Rajgir-8421-Xy'), findsOneWidget);
  });

  testWidgets('a full roster explains the limit', (tester) async {
    await _show(tester, ApiRole.CORPORATE_MANAGER, {
      'groups/dashboard': _corporate,
    }, const GroupPartnerDashboardScreen(initialSection: 'roster'));
    expect(
      find.text('You have reached your limit of 50 runners'),
      findsOneWidget,
    );
    expect(find.text('Add employee'), findsNothing);
  });

  testWidgets('editing keeps a closed race and can clear the notes', (
    tester,
  ) async {
    await _show(tester, ApiRole.TEAM_CAPTAIN, {
      'groups/dashboard': _group(
        'TEAM_CAPTAIN',
        _team['profile'] as Json,
        left: 10,
        runner: _runner({'distance': '15 KM'}),
      ),
    }, const GroupPartnerDashboardScreen(initialSection: 'roster'));
    await tester.tap(find.byTooltip('Edit or remove'));
    await _wait(tester);
    await _tap(tester, 'Edit');
    fill(tester, 'Medical Notes', '');
    await _tap(tester, 'Save Changes');
    final (method, path, body) = _sent.single;
    expect('$method $path', 'PATCH groups/runners/u1');
    expect(body['categoryDistance'], '15 KM');
    expect(body['medicalNotes'], '');
  });

  testWidgets('a missing blood group is asked for before saving', (
    tester,
  ) async {
    await _show(tester, ApiRole.TEAM_CAPTAIN, {
      'groups/dashboard': _group(
        'TEAM_CAPTAIN',
        _team['profile'] as Json,
        left: 10,
        runner: _runner({'bloodGroup': ''}),
      ),
    }, const GroupPartnerDashboardScreen(initialSection: 'roster'));
    await tester.tap(find.byTooltip('Edit or remove'));
    await _wait(tester);
    await _tap(tester, 'Edit');
    await _tap(tester, 'Save Changes');
    expect(_sent, isEmpty);
    expect(find.text('Choose the blood group.'), findsOneWidget);
    // The hint ignores pointers; the dropdown behind it takes the tap.
    await tester.tap(find.text('Choose'), warnIfMissed: false);
    await _wait(tester);
    await tester.tap(find.text('B-').last);
    await _wait(tester);
    await _tap(tester, 'Save Changes');
    expect(_sent.single.$3['bloodGroup'], 'B-');
  });

  test('a sheet without a blood group is stopped, never filled in', () {
    const read = BulkRunnerUploadSheet.bloodGroup;
    expect(read('ab +ve'), 'AB+');
    expect(read('O negative'), 'O-');
    expect(read('b−'), 'B-');
    expect(read(''), isNull);
    expect(read('unknown'), isNull);
    expect(
      BulkRunnerUploadSheet.bloodGroupProblem([
        {'bloodGroup': 'O+'},
        {'bloodGroup': null},
      ]),
      contains('sheet row 3.'),
    );
    expect(
      BulkRunnerUploadSheet.bloodGroupProblem([
        {'bloodGroup': 'O+'},
      ]),
      isNull,
    );
  });

  testWidgets('the race and the entry are locked once a bib is out', (
    tester,
  ) async {
    await _show(tester, ApiRole.TEAM_CAPTAIN, {
      'groups/dashboard': _group(
        'TEAM_CAPTAIN',
        _team['profile'] as Json,
        left: 10,
        runner: _runner({'bibNumber': 'F-0123'}),
      ),
    }, const GroupPartnerDashboardScreen(initialSection: 'roster'));
    await tester.tap(find.byTooltip('Edit or remove'));
    await _wait(tester);
    expect(find.text('Cannot remove: bib or kit issued'), findsOneWidget);
    await _tap(tester, 'Edit');
    expect(find.textContaining('It cannot change after'), findsOneWidget);
    await _tap(tester, 'Save Changes');
    expect(_sent.single.$3.containsKey('categoryDistance'), isFalse);
  });

  // ------------------------------------------------------------------ vendor
  for (final (status, title) in [
    ('CONFIRMED', 'Stall booked'),
    ('REFUND_DUE', 'Payment received, refund on its way'),
  ]) {
    testWidgets('a stall payment that ends as $status says so', (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('razorpay_flutter');
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method != 'open'
            ? null
            : {
                'type': 0,
                'data': {
                  'razorpay_payment_id': 'pay_1',
                  'razorpay_order_id': 'order_1',
                  'razorpay_signature': 'sig',
                },
              },
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(channel, (_) async => null),
      );
      await _show(tester, ApiRole.VENDOR, {
        'partners/dashboard': _partner('VENDOR', {
          ..._vendorProfile,
          'fssaiNumber': '10014022002727',
        }),
        'partners/vendor/stalls': _stalls(),
        'partners/vendor/orders': _orders,
        'partners/vendor/products': {'canPay': true, 'items': const []},
        'POST payments/vendor/stall-order': {
          'keyId': 'rzp_test',
          'orderId': 'order_1',
          'amountPaise': 12500000,
        },
        'POST payments/vendor/stall-verify': {
          'status': status,
          'stallNumber': 'A-12',
          'expoZone': 'Main expo hall',
          'message': 'Another vendor paid first.',
        },
      }, const GroupPartnerDashboardScreen(initialSection: 'stall'));
      await _tap(tester, 'Pay and book');
      await _wait(tester);
      expect(find.text(title), findsOneWidget);
    });
  }

  testWidgets('a vendor without an FSSAI number can add it from the stalls', (
    tester,
  ) async {
    await _show(tester, ApiRole.VENDOR, {
      'partners/dashboard': _partner('VENDOR', _vendorProfile),
      'partners/vendor/stalls': _stalls(),
    }, const GroupPartnerDashboardScreen(initialSection: 'stall'));
    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'Pay and book'),
          )
          .onPressed,
      isNull,
    );
    await _tap(tester, 'Add FSSAI number');
    expect(find.byType(BusinessProfileScreen), findsOneWidget);
  });

  testWidgets('a vendor whose stall was given by staff is not asked to buy', (
    tester,
  ) async {
    await _show(tester, ApiRole.VENDOR, {
      'partners/dashboard': _partner('VENDOR', _vendorProfile),
      'partners/vendor/stalls': _stalls(status: 'stall_allocated'),
    }, const GroupPartnerDashboardScreen(initialSection: 'stall'));
    expect(find.text('You already have a stall'), findsOneWidget);
    expect(find.text('Pay and book'), findsNothing);
  });

  // ------------------------------------------------------------------ tourism
  testWidgets('an accepted unpaid booking is withdrawn, not cancelled', (
    tester,
  ) async {
    await _show(
      tester,
      ApiRole.TOURISM_PARTNER,
      _tourism([_booking('AWAITING_PAYMENT')]),
      const GroupPartnerDashboardScreen(initialSection: 'bookings'),
    );
    expect(find.text('Cancel booking'), findsNothing);
    await _tap(tester, 'Withdraw acceptance');
    await tester.enterText(find.byType(TextField), 'Fully booked');
    await _tap(tester, 'Withdraw');
    final (method, path, body) = _sent.single;
    expect(
      '$method $path',
      'POST tourism/partner/bookings/AWAITING_PAYMENT/decline',
    );
    expect(body, {'reason': 'Fully booked'});
  });

  testWidgets('check-in is offered from the first day only', (tester) async {
    await _show(
      tester,
      ApiRole.TOURISM_PARTNER,
      _tourism([
        _booking('CONFIRMED', {'startDate': '2099-01-01'}),
      ]),
      const GroupPartnerDashboardScreen(initialSection: 'bookings'),
    );
    expect(find.text('Check in'), findsNothing);
    expect(find.text('Cancel booking'), findsOneWidget);
  });

  testWidgets('packages wait for the account to be approved', (tester) async {
    await _show(
      tester,
      ApiRole.TOURISM_PARTNER,
      _tourism([], status: 'pending'),
      const GroupPartnerDashboardScreen(initialSection: 'packages'),
    );
    expect(find.text('Send for review'), findsNothing);
    expect(
      find.text('Your partner account is awaiting approval'),
      findsOneWidget,
    );
  });

  testWidgets('a live package that goes back to review says so', (
    tester,
  ) async {
    await _show(tester, ApiRole.TOURISM_PARTNER, {
      ..._tourism([], package: 'APPROVED'),
      'PATCH tourism/partner/packages/k1': {
        ...shared.tourismPackage,
        'status': 'PENDING',
      },
    }, const GroupPartnerDashboardScreen(initialSection: 'packages'));
    await _tap(tester, 'Edit');
    await _tap(tester, 'Save');
    expect(find.textContaining('back in review and hidden'), findsOneWidget);
  });

  testWidgets('staff edits go to the given callback with a reason', (
    tester,
  ) async {
    Json? saved;
    await _show(
      tester,
      ApiRole.SUPER_ADMIN,
      {},
      TourismPackageForm(
        package: {...shared.tourismPackage},
        askReason: true,
        onSave: (body) async => saved = body,
      ),
    );
    await _tap(tester, 'Save');
    expect(saved, isNull);
    await tester.enterText(_input('Reason for the change'), 'Wrong price');
    await _tap(tester, 'Save');
    expect(saved?['reason'], 'Wrong price');
    expect(_sent, isEmpty);
  });

  // ------------------------------------------------------------------ others
  testWidgets('a sponsor can name another kind of offer', (tester) async {
    await _show(tester, ApiRole.SPONSOR, {
      'partners/sponsor/submissions': {
        'offers': [
          {
            'id': 'o1',
            'title': 'Shade tents',
            'offerCategory': 'Tents',
            'description': 'Shade tents at the finish line.',
            'status': 'PENDING',
          },
        ],
        'giveaways': <Object>[],
      },
    }, const GroupPartnerDashboardScreen(initialSection: 'deliverables'));
    await _tap(tester, 'Edit');
    await tester.enterText(
      _input('What kind of offer is it?'),
      'Shade and seating',
    );
    await _tap(tester, 'Send for review');
    expect(_sent.single.$3['offerCategory'], 'Shade and seating');
  });

  testWidgets('vendor registration starts with power ticked and explains the '
      'FSSAI rule', (tester) async {
    signIn(null);
    final me = testUser(null).toJson();
    ApiClient().httpClient = MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1/', '');
      if (path == 'auth/me') {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'user': me, ...me})),
          200,
        );
      }
      return http.Response('{"message":"Not found"}', 404);
    });
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(420, 3200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (_, child) => AppFrame(child: child!),
        home: const GroupPartnerRegistrationScreen(initialTrack: 'vendor'),
      ),
    );
    await _wait(tester);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    expect(find.textContaining('Only needed if you serve'), findsOneWidget);
    await _tap(tester, 'Running Apparel & Footwear');
    await _tap(tester, 'Healthy Food, Salads & Juices');
    expect(find.textContaining('Required: you will sell'), findsOneWidget);
  });
}
