import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rajgir_marathon/config/app_theme.dart';
import 'package:rajgir_marathon/core/api/api_client.dart';
import 'package:rajgir_marathon/core/utils/credential_pdf.dart';
import 'package:rajgir_marathon/core/utils/notification_link.dart';
import 'package:rajgir_marathon/models/journeys.dart';
import 'package:rajgir_marathon/models/support_content.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/models/volunteer_duty.dart';
import 'package:rajgir_marathon/models/volunteer_model.dart';
import 'package:rajgir_marathon/providers/unread_provider.dart';
import 'package:rajgir_marathon/screens/admin/admin_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/home/how_it_works_screen.dart';
import 'package:rajgir_marathon/screens/influencer/creator_sections.dart';
import 'package:rajgir_marathon/screens/influencer/influencer_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/main_shell.dart';
import 'package:rajgir_marathon/screens/me/me_screen.dart';
import 'package:rajgir_marathon/screens/profile/notifications_screen.dart';
import 'package:rajgir_marathon/screens/profile/profile_hub_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_module_launcher.dart';
import 'package:rajgir_marathon/screens/support/support_tickets_screen.dart';
import 'package:rajgir_marathon/screens/tourism/tourism_marketplace_screen.dart';
import 'package:rajgir_marathon/screens/volunteer/sos_sheet.dart';
import 'package:rajgir_marathon/screens/volunteer/volunteer_dashboard_screen.dart';

import 'support/harness.dart';

const _long =
    'Venkatanarasimha Rajuvaripeta reports a water shortage at the Cyclopean Wall';

/// Answers from [bodies] and keeps every request.
List<http.Request> _answer(Map<String, Object?> bodies) {
  final seen = <http.Request>[];
  ApiClient().httpClient = MockClient((req) async {
    seen.add(req);
    final path = req.url.path.replaceFirst('/api/v1/', '');
    final body = bodies['${req.method} $path'] ?? bodies[path];
    return body == null
        ? http.Response('{"message":"Not found"}', 404)
        : http.Response(jsonEncode(body), 200);
  });
  return seen;
}

Map<String, Object?> _volunteer(String status) => {
  'volunteers/me': {
    'volunteer': {
      'id': 'vol1',
      'fullName': _long,
      'status': status,
      'submittedAt': '2027-02-01T10:00:00Z',
    },
    'attendance': <Object>[],
    'incidents': <Object>[],
    'checkInOpen': false,
  },
  'volunteers/me/incidents': <Object>[],
};

Map<String, Object?> _creator(String status) => {
  'registrations/me': {
    'registered': true,
    'role': 'INFLUENCER',
    'status': status,
    'profile': {
      'id': 'abcdef123456',
      'fullName': _long,
      'stageName': 'Asha Runs',
      'primaryPlatform': 'Instagram',
      'profileUrl': 'https://instagram.com/asha.runs',
      'status': status,
      'submittedAt': '2027-02-01T10:00:00Z',
    },
  },
  'support/tickets/me': <Object>[],
};

ApiAttendance _shift(String start, String? end) =>
    ApiAttendance(id: 'a', checkInAt: start, checkOutAt: end);

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(412, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: child),
    ),
  );
  await _wait(tester);
}

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

void main() {
  setUpAll(setUpApp);

  group('notification links', () {
    Widget? go(String? href, [ApiRole? role = ApiRole.RUNNER, String? cat]) =>
        notificationTarget(href, cat, role);

    test('open the matching screen for every role', () {
      expect((go('/chat')! as MainShellScreen).initialIndex, 2);
      expect((go('', null, 'CHAT')! as MainShellScreen).initialIndex, 2);
      expect(
        (go('/dashboard/runner/bib')! as RunnerModuleLauncher).module,
        RunnerModule.bib,
      );
      expect(
        (go('/dashboard/volunteer/shift', ApiRole.VOLUNTEER)!
                as VolunteerDashboardScreen)
            .initialSection,
        'duty',
      );
      expect(
        (go('/dashboard/influencer/pass', ApiRole.INFLUENCER)!
                as InfluencerDashboardScreen)
            .initialTab,
        1,
      );
      expect((go('/trips')! as TourismMarketplaceScreen).initialTab, 1);
      expect(
        (go('/dashboard/communities/c1?tab=x')! as CommunityLinkScreen).id,
        'c1',
      );
    });

    test('support opens the desk of the role', () {
      expect(
        go('/dashboard/influencer/support', ApiRole.INFLUENCER),
        isA<InfluencerPrDeskScreen>(),
      );
      expect(
        (go('/dashboard/support', ApiRole.VENDOR)! as SupportTicketsScreen)
            .userRole,
        ApiRole.VENDOR,
      );
    });

    test('admin pages open for admins only, unknown addresses not at all', () {
      expect(
        go('/admin/support', ApiRole.SUPER_ADMIN),
        isA<AdminDashboardScreen>(),
      );
      expect(go('/admin/support'), isNull);
      expect(go(null), isNull);
      expect(go('/nowhere'), isNull);
    });
  });

  group('duty rules', () {
    final done = _shift('2027-11-21T00:00:00Z', '2027-11-21T05:30:00Z');
    final open = _shift('2027-11-21T00:00:00Z', null);

    test('only finished shifts count towards hours', () {
      expect(hoursServed([done, open]), 5.5);
      expect(completedShifts([done, open]), [done]);
    });

    test('the certificate needs a finished shift and the end of race day', () {
      final after = DateTime.utc(2027, 11, 22);
      expect(certificateReady([done], after), isTrue);
      expect(certificateReady([open], after), isFalse);
      expect(certificateReady([done], DateTime.utc(2027, 11, 21, 12)), isFalse);
    });

    test('times are shown in Indian time', () {
      expect(indiaTime('2027-11-20T21:30:00Z'), '3:00 AM');
    });
  });

  test('a badge or pass can be printed', () async {
    final pass = await mediaPassPdf(
      name: _long,
      stageName: 'Asha Runs',
      platform: 'Instagram',
      passNumber: 'PRESS-2027-ABCDEF',
      reference: 'INF-ABCDEF12',
      clearance: 'VIP ALL-ACCESS MEDIA CLEARANCE',
      qr: 'RAJGIR-PRESS-PASS:x',
    );
    final certificate = await certificatePdf(
      name: _long,
      role: 'Water Stations',
      volunteerId: 'VOL-1',
      hours: '5.5',
      shifts: 1,
      station: 'Kilometre 15',
      issuedOn: '22 Nov 2027',
    );
    for (final pdf in [pass, certificate]) {
      expect(ascii.decode(pdf.sublist(0, 4)), '%PDF');
    }
  });

  testWidgets('an SOS goes out without a location', (tester) async {
    signIn(ApiRole.VOLUNTEER);
    final seen = _answer({
      'volunteers/me/incidents': {'id': 'i1'},
    });
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showSosSheet(context, 'Kilometre 15'),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _wait(tester);
    await tester.tap(find.text('Send SOS'));
    await _wait(tester);
    final body =
        jsonDecode(seen.singleWhere((r) => r.method == 'POST').body) as Map;
    expect(body['isSos'], true);
    expect(body['severity'], 'CRITICAL');
    expect(body['location'], 'Kilometre 15');
    expect((body['description'] as String).length, greaterThan(2));
    expect(body.containsKey('latitude'), isFalse);
    expect(find.text('Send SOS'), findsNothing);
    // The location never answers here; let its time limit pass.
    await tester.pump(const Duration(seconds: 20));
  });

  testWidgets('a failed SOS says so and shows the numbers to call', (
    tester,
  ) async {
    signIn(ApiRole.VOLUNTEER);
    _answer({});
    await _pump(tester, const SosForm(station: 'Kilometre 15'));
    await tester.tap(find.text('Send SOS'));
    await _wait(tester);
    expect(find.textContaining('did not go through'), findsOneWidget);
    expect(find.textContaining('108'), findsOneWidget);
    // The location never answers here; let its time limit pass.
    await tester.pump(const Duration(seconds: 20));
  });

  group('creator', () {
    test('a declined proposal is never shown as approved', () {
      ({bool approved, bool rejected}) state(String s, AccountStatus a) =>
          creatorState({'status': s}, null, a);
      expect(state('rejected', AccountStatus.ACTIVE).approved, isFalse);
      expect(state('rejected', AccountStatus.ACTIVE).rejected, isTrue);
      expect(state('pending', AccountStatus.ACTIVE).approved, isTrue);
      expect(
        state('pending', AccountStatus.PENDING_APPROVAL).approved,
        isFalse,
      );
    });

    test('references and codes match the website', () {
      expect(creatorReference('abcdef123456'), 'INF-ABCDEF12');
      expect(
        creatorPassNumber({'id': 'abcdef123456'}, null),
        'PRESS-2027-ABCDEF',
      );
      expect(
        creatorPromoCode({'stageName': 'Asha Runs'}, null),
        'RAJGIRASHARU10',
      );
    });

    test('post links must be web addresses', () {
      expect(postLinkError('https://instagram.com/reel/1'), isNull);
      expect(postLinkError('instagram.com/reel/1'), isNotNull);
      expect(postLinkError('javascript:alert(1)'), isNotNull);
      expect(postLinkError('https://x'), isNotNull);
    });

    testWidgets('a post link goes to the PR desk as a ticket', (tester) async {
      signIn(ApiRole.INFLUENCER);
      final seen = _answer({
        'support/tickets/me': [
          {
            'id': 't',
            'ticketNumber': 'RJM-SUP-1',
            'category': 'DELIVERABLES_CONTENT',
            'subject': 'Post link: Official Runner Kit & Merchandise Unboxing',
            'status': 'RESOLVED',
            'resolutionNote': 'Looks good',
          },
        ],
        'POST support/tickets': {'ticketNumber': 'RJM-SUP-2'},
      });
      await _pump(tester, const CreatorDeliverables());
      expect(find.text('1 of 4 post links sent'), findsOneWidget);
      expect(find.text('Answered by the PR desk'), findsOneWidget);

      await tester.tap(find.text('Submit post link').first);
      await _wait(tester);
      await tester.enterText(find.byType(TextField), 'https://youtu.be/abc');
      await tester.tap(find.text('Send'));
      await _wait(tester);
      final body =
          jsonDecode(seen.singleWhere((r) => r.method == 'POST').body) as Map;
      expect(body['topic'], 'DELIVERABLES_CONTENT');
      expect(
        body['subject'],
        'Post link: Course Preview Reel & Route Walkthrough',
      );
      expect((body['subject'] as String).length, lessThanOrEqualTo(100));
      expect(body['message'], contains('https://youtu.be/abc'));
    });
  });

  test('ticket topics and states read as words', () {
    final desk = kSupportDesks['RUNNER']!;
    expect(supportTopicLabel(desk, 'BIB_EXPO'), 'Bib & Kit Pickup at Expo');
    expect(supportTopicLabel(desk, 'OTHER'), 'Other enquiry');
    expect(supportTopicLabel(desk, 'STALL_SETUP'), 'Stall setup');
    expect(supportStatus('IN_PROGRESS').label, 'In progress');
  });

  test('a guide ticks off what the account has done', () {
    ApiUser user(ApiRole? role, AccountStatus status) => ApiUser(
      id: 'u',
      email: 'a@b.c',
      fullName: 'A B',
      role: role,
      status: status,
      emailVerified: true,
    );
    final volunteer = kJourneys.firstWhere((j) => j.id == 'volunteer');
    expect(volunteer.doneSteps(null), 0);
    expect(volunteer.doneSteps(user(null, AccountStatus.ACTIVE)), 2);
    expect(
      volunteer.doneSteps(
        user(ApiRole.VOLUNTEER, AccountStatus.PENDING_APPROVAL),
      ),
      3,
    );
    expect(
      volunteer.doneSteps(user(ApiRole.VOLUNTEER, AccountStatus.ACTIVE)),
      4,
    );
    expect(volunteer.doneSteps(user(ApiRole.RUNNER, AccountStatus.ACTIVE)), 2);
    for (final role in ApiRole.values) {
      if (role == ApiRole.SUPER_ADMIN) continue;
      expect(kJourneys.where((j) => j.role == role), hasLength(1));
    }
  });

  testWidgets('deleting an account needs the word DELETE', (tester) async {
    signIn(ApiRole.RUNNER);
    await _pump(tester, const ProfileHubScreen());
    await tester.tap(find.text('Delete Account'));
    await _wait(tester);
    TextButton button() =>
        tester.widget(find.widgetWithText(TextButton, 'Delete'));
    expect(button().onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'DELETE');
    await tester.pump();
    expect(button().onPressed, isNotNull);
  });

  testWidgets('a new password has to be typed twice', (tester) async {
    signIn(ApiRole.RUNNER);
    await _pump(tester, const ProfileHubScreen());
    await tester.tap(find.text('Change Password'));
    await _wait(tester);
    fill(tester, 'Current', 'old-password');
    fill(tester, 'New', 'new-password');
    fill(tester, 'Confirm', 'other-password');
    await tester.tap(find.text('Save'));
    await _wait(tester);
    expect(find.text('New passwords do not match.'), findsOneWidget);
  });

  testWidgets('the unread number caps and hides at zero', (tester) async {
    await _pump(
      tester,
      const Column(
        children: [
          CountBadge(count: 0, child: Text('none')),
          CountBadge(count: 7, child: Text('some')),
        ],
      ),
    );
    expect(find.text('0'), findsNothing);
    expect(find.text('7'), findsOneWidget);
  });

  Map<String, Object?> notices() => {
    'notifications/me': {
      'items': [
        for (final c in ['CHAT', 'APPROVAL', 'PAYMENT'])
          {
            'id': c,
            'title': _long,
            'message': '$_long. $_long.',
            'category': c,
            'href': '/chat',
            'isRead': c == 'PAYMENT',
            'createdAt': '2027-10-01T10:00:00Z',
          },
      ],
      'total': 3,
      'unreadCount': 2,
    },
  };

  testFits(
    'Notifications',
    () {
      _answer(notices());
      return const NotificationsScreen();
    },
    role: ApiRole.VOLUNTEER,
    shows: _long,
  );
  testFits(
    'SOS form',
    () => const Scaffold(
      body: SingleChildScrollView(child: SosForm(station: _long)),
    ),
    role: ApiRole.VOLUNTEER,
  );
  testFits(
    'How it works',
    () => const HowItWorksScreen(),
    role: ApiRole.VOLUNTEER,
    shows: 'Your guide',
  );
  testFits(
    'A guide',
    () => JourneyScreen(journey: kJourneys.first),
    role: ApiRole.RUNNER,
    shows: 'Coming later',
  );
  testFits(
    'You tab',
    () => const MeScreen(),
    role: ApiRole.VOLUNTEER,
    shows: 'Notifications',
  );
  testFits(
    'Volunteer support',
    () => const SupportTicketsScreen(userRole: ApiRole.VOLUNTEER),
    role: ApiRole.VOLUNTEER,
    tabs: ['Raise a Ticket', 'My Tickets (1)'],
    shows: 'Your sector supervisor',
  );
  for (final status in ['submitted', 'rejected']) {
    testFits('Volunteer $status', () {
      _answer(_volunteer(status));
      return const VolunteerDashboardScreen();
    }, role: ApiRole.VOLUNTEER);
    testFits(
      'Creator $status',
      () {
        _answer(_creator(status));
        return const InfluencerDashboardScreen();
      },
      role: ApiRole.INFLUENCER,
      shows: status == 'rejected' ? 'Proposal declined' : 'Road to race day',
    );
    testFits(
      'Creator application $status',
      () {
        _answer(_creator(status));
        return const InfluencerApplicationScreen();
      },
      role: ApiRole.INFLUENCER,
      shows: 'INF-ABCDEF12',
    );
  }
  testFits(
    'Creator without a registration',
    () {
      _answer({
        'registrations/me': {'registered': false},
      });
      return const InfluencerDashboardScreen();
    },
    role: ApiRole.INFLUENCER,
    shows: 'Finish your creator registration',
  );
}
