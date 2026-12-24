import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rajgir_marathon/config/app_theme.dart';
import 'package:rajgir_marathon/core/api/api_client.dart';
import 'package:rajgir_marathon/core/utils/tourism.dart';
import 'package:rajgir_marathon/models/community_model.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/screens/chat/chat_channel_screen.dart';
import 'package:rajgir_marathon/screens/chat/chat_hub_screen.dart';
import 'package:rajgir_marathon/screens/chat/chat_live.dart';
import 'package:rajgir_marathon/screens/communities/communities_screen.dart';
import 'package:rajgir_marathon/screens/communities/community_detail_screen.dart';
import 'package:rajgir_marathon/screens/communities/community_forms.dart';
import 'package:rajgir_marathon/screens/tourism/tourism_marketplace_screen.dart';
import 'package:rajgir_marathon/screens/tourism/tourism_package_screen.dart';
import 'package:rajgir_marathon/screens/tourism/tourism_partner_screen.dart';
import 'package:rajgir_marathon/screens/tourism/trip_voucher_screen.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

const _startLine = {
  'name': 'Vishwa Shanti Stupa, Ratnagiri Hills',
  'latitude': 25.0062,
  'longitude': 85.4394,
};

const _hotel = {
  'id': 'p1',
  'businessName': 'Thiruvananthapuram Heritage Residency and Conference Hotel',
  'serviceType': 'Hotel',
  'location': 'Near Veerayatan, Rajgir, Nalanda, Bihar',
  'distanceFromStartLine': '3 km',
  'amenities': ['LIFT', 'LAUNDRY'],
  'latitude': 25.01,
  'longitude': 85.42,
  'distanceKm': null,
  'verified': true,
  'rating': {'average': null, 'count': 0},
};

final _stay = {
  ...tourismPackage,
  'partner': _hotel,
  'startLine': _startLine,
  'minNights': 2,
  'availability': [
    {'date': '2027-11-17', 'remaining': 3},
    {'date': '2027-11-18', 'remaining': 0},
    {'date': '2027-11-19', 'remaining': 2},
    {'date': '2027-11-20', 'remaining': 1},
    {'date': '2027-11-21', 'remaining': 4},
  ],
};

final _trip = {
  'id': 'b9',
  'reference': 'RJT-ABCD23',
  'packageId': 'k1',
  'kind': 'STAY',
  'packageTitle': 'Deluxe room with breakfast and an early race-day start',
  'partnerName': _hotel['businessName'],
  'location': _hotel['location'],
  'startDate': '2020-11-19',
  'endDate': '2020-11-21',
  'nights': 2,
  'units': 2,
  'guests': 4,
  'unitPriceInr': 5000,
  'discountPct': 10,
  'totalInr': 18000,
  'status': 'CONFIRMED',
  'refundStatus': 'NONE',
  'guestName': longName,
  'guestPhone': '9876543210',
  'guestEmail': 'venkatanarasimharajuvaripeta@example-organisation.com',
  'specialRequests': longText,
  'cancellationPolicy': longText,
  'mapPin': {'latitude': 25.01, 'longitude': 85.42},
  'partnerContact': {
    'name': longName,
    'phone': '9876543210',
    'email': 'venkatanarasimharajuvaripeta@example-organisation.com',
  },
  'payment': {
    'status': 'REFUNDED',
    'amountInr': 18000,
    'paidAt': '2020-11-01T10:00:00Z',
    'paymentId': 'pay_123456789012345678',
    'method': 'upi',
    'receipt': 'TB-0001',
    'refundedAt': '2020-11-03T10:00:00Z',
    'refundReference': 'rfnd_1',
  },
  'hasVoucher': true,
  'canReview': true,
  'review': {
    'rating': 2,
    'comment': longText,
    'hidden': true,
    'hiddenReason': 'Names a private person',
    'partnerReply': 'We are sorry to hear that.',
  },
};

final _club = {
  ...community,
  'myStatus': 'OWNER',
  'channelId': 'h1',
  'maxMembers': 1000,
  'memberCount': 1000,
  'adminCount': 2,
  'adminsOnlyPost': true,
  'isFull': true,
  'pendingRequests': 2,
  'ground': null,
  'groundName': null,
  'limitAppeal': {'status': 'APPROVED', 'requested': 1000},
};

final _own = <String, Object>{
  'communities/mine': [_club],
  'communities/quota': {
    'max': 50,
    'used': 3,
    'remaining': 47,
    'appeal': {'status': 'APPROVED', 'requested': 50, 'note': longText},
  },
  'communities/c1': _club,
  'communities/c1/members': [
    for (var i = 0; i < 7; i++)
      {
        'id': 'm$i',
        'name': '$longName $i',
        'role': 'CORPORATE_MANAGER',
        'memberRole': i == 0 ? 'OWNER' : (i == 1 ? 'ADMIN' : 'MEMBER'),
        'joinedAt': '2027-01-01T10:00:00Z',
      },
  ],
  'communities/c1/join-requests': [
    {
      'id': 'r1',
      'note': longText,
      'createdAt': '2027-02-01T10:00:00Z',
      'person': {'id': 'x', 'name': longName, 'role': 'RUNNER'},
    },
  ],
  'chat/channels': {
    'channels': <Object>[],
    'directs': [
      {
        'id': 'd1',
        'kind': 'DIRECT',
        'name': 'Asha Verma',
        'canPost': true,
        'unread': 0,
        'peer': {'id': 'peer', 'name': 'Asha Verma'},
        'peerReadAt': '2027-01-01T10:00:30Z',
        'lastMessage': {
          'body': 'Hello',
          'at': '2027-01-01T10:00:00Z',
          'mine': true,
        },
      },
    ],
  },
  'chat/channels/d1/messages': {
    'messages': [
      _message('m1', 'me', 'Shall we meet at seven?', '10:00'),
      _message('m2', 'me', 'Or later?', '10:01'),
      {
        ..._message('m3', 'peer', 'Seven is good.', '10:02'),
        'replyTo': {
          'id': 'm1',
          'deleted': false,
          'body': 'Shall we meet at seven?',
          'sender': {'id': 'me', 'name': 'Me'},
        },
      },
    ],
    'hasMore': false,
  },
  'chat/read': {'ok': true},
  'tourism/meta': {'startLine': _startLine},
  'tourism/packages/k1': _stay,
  'tourism/partners/p1': {
    'partner': _hotel,
    'packages': [
      _stay,
      {..._stay, 'id': 'k2', 'kind': 'TOUR', 'title': 'Nalanda ruins walk'},
    ],
    'reviews': [
      {
        'id': 'v1',
        'authorName': 'Asha',
        'rating': 5,
        'comment': longText,
        'createdAt': '2027-01-01T10:00:00Z',
      },
    ],
    'startLine': _startLine,
  },
  'tourism/bookings/me': {
    'bookings': [_trip],
  },
};

Map<String, Object> _message(String id, String from, String body, String at) =>
    {
      'id': id,
      'channelId': 'd1',
      'body': body,
      'deleted': false,
      'createdAt': '2027-01-01T$at:00Z',
      'sender': {
        'id': from,
        'name': from == 'me' ? 'Me' : 'Asha Verma',
        'staff': false,
      },
    };

final List<http.Request> _sent = [];

/// Answers with the data of this file first, then with the shared fixtures.
void _useOwn([Map<String, Object> more = const {}]) {
  _sent.clear();
  ApiClient().httpClient = MockClient((req) async {
    _sent.add(req);
    final path = req.url.path.replaceFirst('/api/v1/', '');
    final body = more[path] ?? _own[path] ?? fixtures[path];
    return body == null
        ? http.Response('{"message":"Not found"}', 404)
        : http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  });
}

void _fits(
  String name,
  Widget Function() screen, {
  ApiRole role = ApiRole.TEAM_CAPTAIN,
  List<String> tabs = const [],
  List<Future<void> Function(WidgetTester)> steps = const [],
  required String shows,
}) => testFits(
  name,
  () {
    _useOwn();
    return screen();
  },
  role: role,
  tabs: tabs,
  steps: steps,
  shows: shows,
);

Future<void> _open(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.lightTheme, home: screen),
  );
  await _wait(tester);
}

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

void main() {
  setUpAll(setUpApp);

  final direct = ChatChannel.fromJson(
    ((_own['chat/channels'] as Map)['directs'] as List).first
        as Map<String, dynamic>,
  );
  void live(String name, [Map<String, dynamic> data = const {}]) =>
      ChatLive.instance.debugReceive((name: name, data: data));

  _fits('Direct chat', () => ChatChannelScreen(channel: direct), shows: 'Read');
  _fits(
    'My communities with requests',
    () => const CommunitiesScreen(),
    shows: 'You already have the highest limit (50).',
  );
  for (final text in [
    'This community already has the highest limit',
    'Add where you run',
    'The community is full (1000 members)',
    'Corporate manager',
  ]) {
    _fits(
      'Community page: $text',
      () => CommunityDetailScreen(community: ClubCommunity.fromJson(_club)),
      shows: text,
    );
  }
  _fits(
    'Runner picker',
    () => Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => pickRunners(context, [
            for (var i = 0; i < 12; i++)
              RosterRunner(
                id: '$i',
                name: '$longName $i',
                email: 'venkatanarasimharajuvaripeta@example-organisation.com',
                distance: i.isEven ? '21.1K' : (i == 1 ? null : '10K'),
              ),
          ], max: 5),
          child: const Text('Pick'),
        ),
      ),
    ),
    tabs: ['Pick', 'Select all (12)'],
    shows: 'That is every free place.',
  );
  _fits(
    'Hotel page',
    () => const TourismPartnerScreen(partnerId: 'p1', name: 'Hotel'),
    shows: 'Tours, transfers and more',
  );
  _fits(
    'Package with a hotel page',
    () => TourismPackageScreen(package: {..._stay}),
    shows: 'See all rooms and offers',
  );
  _fits(
    'Package opened from a booking',
    () => const TourismPackageScreen(package: {'id': 'k1', 'kind': 'STAY'}),
    shows: 'Deluxe room',
  );
  _fits(
    'Trip',
    () => const TourismMarketplaceScreen(initialTab: 1),
    shows: 'Reason: Names a private person',
  );
  _fits(
    'Visitor guide',
    () => const TourismMarketplaceScreen(initialTab: 2),
    shows: 'Women helpline',
  );
  _fits(
    'Tourism filters',
    () => const TourismMarketplaceScreen(),
    tabs: ['Filters'],
    shows: 'Any date',
  );
  _fits(
    'Voucher and receipt',
    () => TripVoucherScreen(booking: _trip),
    shows: 'pay_123456789012345678',
  );

  group('Direct chat, live', () {
    testWidgets('typing, removal of a quoted message and leaving', (
      tester,
    ) async {
      signIn(ApiRole.RUNNER);
      _useOwn();
      await _open(tester, const ChatHubScreen());
      await tester.tap(find.text('Asha Verma'));
      await _wait(tester);

      // My first message was read, the second was sent after that.
      expect(find.textContaining('· Read'), findsOneWidget);
      expect(find.textContaining('· Sent'), findsOneWidget);
      live('channel:read', {
        'channelId': 'd1',
        'userId': 'peer',
        'readAt': '2027-01-01T11:00:00Z',
      });
      await tester.pump();
      expect(find.textContaining('· Read'), findsNWidgets(2));

      live('message:deleted', {'channelId': 'd1', 'messageId': 'm1'});
      await tester.pump();
      expect(find.textContaining('Shall we meet at seven?'), findsNothing);
      expect(find.text('Me: Message removed'), findsOneWidget);

      live('channel:removed', {'channelId': 'd1'});
      await _wait(tester);
      expect(find.byType(ChatChannelScreen), findsNothing);
      await _close(tester);
    });

    testWidgets('a new message moves its chat up and counts as unread', (
      tester,
    ) async {
      signIn(ApiRole.RUNNER);
      _useOwn();
      await _open(tester, const ChatHubScreen());
      live('message:new', _message('m9', 'peer', 'Are you there?', '12:00'));
      await tester.pump();
      expect(find.text('Are you there?'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      live('typing', {'channelId': 'd1', 'userId': 'peer', 'typing': true});
      await tester.pump();
      expect(find.text('typing...'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('typing...'), findsNothing);
      await _close(tester);
    });

    testWidgets('messages missed while away are loaded on reconnect', (
      tester,
    ) async {
      signIn(ApiRole.RUNNER);
      _useOwn();
      await _open(tester, ChatChannelScreen(channel: direct));
      final page = _own['chat/channels/d1/messages'] as Map;
      _useOwn({
        'chat/channels/d1/messages': {
          'messages': [
            ...(page['messages'] as List).skip(1),
            _message('m4', 'peer', 'Sent while you were away', '10:05'),
          ],
          'hasMore': true,
        },
      });
      live('ready');
      await _wait(tester);
      expect(find.text('Sent while you were away'), findsOneWidget);
      // Older messages stay where they were.
      expect(find.text('Shall we meet at seven?'), findsOneWidget);
      await _close(tester);
    });
  });

  testWidgets('ground details without a name are not dropped silently', (
    tester,
  ) async {
    signIn(ApiRole.TEAM_CAPTAIN);
    _useOwn();
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 2400);
    addTearDown(tester.view.reset);
    await _open(
      tester,
      CommunityFormScreen(community: ClubCommunity.fromJson(_club)),
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Area or landmark (optional)'),
      'Near the lake',
    );
    await tester.tap(find.text('Save changes'));
    await _wait(tester);
    expect(find.text('Enter at least 2 characters'), findsOneWidget);
    expect(_sent.where((r) => r.method == 'PATCH'), isEmpty);
    await _close(tester);
  });

  testWidgets('cancelling a request sends the reason', (tester) async {
    signIn(ApiRole.RUNNER);
    _useOwn({
      'tourism/bookings/me': {
        'bookings': [
          {
            ..._trip,
            'status': 'REQUESTED',
            'hasVoucher': false,
            'payment': null,
            'canReview': false,
            'review': null,
          },
        ],
      },
      'tourism/bookings/b9/cancel': {'success': true, 'refundDue': false},
    });
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 2400);
    addTearDown(tester.view.reset);
    await _open(tester, const TourismMarketplaceScreen(initialTab: 1));
    await tester.tap(find.text('Cancel request'));
    await _wait(tester);
    await tester.enterText(find.byType(TextField), 'Plans changed');
    await tester.tap(find.widgetWithText(TextButton, 'Cancel request').last);
    await _wait(tester);
    final call = _sent.singleWhere((r) => r.url.path.endsWith('/cancel'));
    expect(jsonDecode(call.body), {'note': 'Plans changed'});
    expect(find.text('Cancelled. Nothing was charged.'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('sold out days cannot be picked', (tester) async {
    signIn(ApiRole.RUNNER);
    _useOwn();
    await _open(
      tester,
      TourismBookingScreen(
        package: {..._stay, 'kind': 'TOUR'},
        runnerDiscount: false,
      ),
    );
    await tester.tap(find.text('Choose a date'));
    await _wait(tester);
    await tester.tap(find.text('18'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await _wait(tester);
    expect(find.text('Wed, 17 Nov 2027'), findsOneWidget);
    expect(find.text('3 left on this date.'), findsOneWidget);
    await _close(tester);
  });

  test('voucher and receipt make a document', () async {
    final bytes = await buildTripPdf(_trip);
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });

  group('Tourism rules', () {
    test('free start days need a place on every night', () {
      List<String>? days(Map<String, dynamic> p) =>
          freeStartDays(p)?.map(dayKey).toList();
      expect(days(_stay), ['2027-11-19', '2027-11-20']);
      expect(days({..._stay, 'kind': 'TOUR'}), [
        '2027-11-17',
        '2027-11-19',
        '2027-11-20',
        '2027-11-21',
      ]);
      expect(days({..._stay, 'availability': null}), isNull);
      expect(placesLeft(_stay, DateTime.utc(2027, 11, 19), 3), 1);
    });

    test('only bookings that have not started can be cancelled', () {
      final tomorrow = dayKey(DateTime.now().add(const Duration(days: 2)));
      expect(canGuestCancel(_trip), isFalse);
      expect(canGuestCancel({..._trip, 'startDate': todayInIndia()}), isFalse);
      expect(canGuestCancel({..._trip, 'startDate': tomorrow}), isTrue);
      expect(canGuestCancel({..._trip, 'status': 'REQUESTED'}), isTrue);
      expect(canGuestCancel({..._trip, 'status': 'CHECKED_IN'}), isFalse);
    });

    test('receipt shows the price, the discount and the refund', () {
      final facts = {for (final (k, v) in receiptFacts(_trip)) k: v};
      expect(facts['Price'], startsWith(formatInr(20000)));
      expect(facts['Runner discount (10%)'], '-${formatInr(2000)}');
      expect(facts['Amount paid'], formatInr(18000));
      expect(facts['Payment method'], 'UPI');
      expect(facts['Refund'], contains('rfnd_1'));
      expect(receiptFacts({..._trip, 'payment': null}), isEmpty);
    });

    test('date filter and mobile numbers', () {
      List<Object?> on(String date) => filterPackages([
        _stay,
      ], TourismFilters(date: date)).map((p) => p['id']).toList();
      expect(on('2027-11-25'), ['k1']);
      expect(on('2027-11-26'), isEmpty);
      expect(
        const TourismFilters(date: '2027-11-25').withKind('STAY').date,
        '2027-11-25',
      );
      expect(isIndianMobile('+91 98765 43210'), isTrue);
      expect(isIndianMobile('09876543210'), isTrue);
      expect(isIndianMobile('98765432101'), isFalse);
    });
  });
}
