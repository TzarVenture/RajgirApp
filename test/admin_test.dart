import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rajgir_marathon/config/app_theme.dart';
import 'package:rajgir_marathon/core/api/api_client.dart';
import 'package:rajgir_marathon/core/errors/api_exception.dart';
import 'package:rajgir_marathon/core/utils/notification_link.dart';
import 'package:rajgir_marathon/core/utils/sheets.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/screens/admin/admin_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/admin/admin_widgets.dart';
import 'package:rajgir_marathon/widgets/ui.dart';

import 'support/admin_fixtures.dart';
import 'support/harness.dart';

/// Taps the first widget with this text, scrolling to it when needed.
Future<void> Function(WidgetTester) tap(String text) => (tester) async {
  final target = find.text(text);
  final page = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
    await tester.drag(page.last, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.ensureVisible(target.first);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(target.hitTestable().first);
};

void main() {
  setUpAll(() async {
    await setUpApp();
    moreFixtures.addAll(adminFixtures);
  });

  // What each section must show, the other lists it has, and something to open in it.
  const sections = {
    'overview': ('Runners by race', <String>[], <String>[]),
    'revenue': ('Median', ['By month', 'Show as list'], <String>[]),
    'reports': ('Kits still to collect', <String>[], <String>[]),
    'runners': ('Kit to collect', <String>[], ['Hand over kit']),
    'live': ('SOS: Medical', <String>[], ['Resolve']),
    'results': ('Full Marathon', <String>[], ['Open results']),
    'events': ('Open', <String>[], ['Add race']),
    'payments': ('RJM27-FULL-000123', <String>[], ['Record a payment']),
    'applications': (
      'Magadh',
      [
        'Late entry (1)',
        'Runner limits (1)',
        'Community limits (1)',
        'Member limits (1)',
        'Volunteers (1)',
      ],
      <String>[],
    ),
    'groups': ('Early Runners', <String>[], ['Details']),
    'volunteers': ('Hydration station 4', <String>[], ['Change station']),
    'creators': ('RunWithVenkata', <String>[], <String>[]),
    'vendors': (
      'Magadh',
      ['Stall payments (1)', 'Expo stalls'],
      ['Add stalls'],
    ),
    'sponsors': ('Recovery zone', ['Giveaways'], <String>[]),
    'tourism': (
      'Deluxe room',
      ['Verification (1)', 'Reviews', 'Bookings (1)'],
      ['Edit'],
    ),
    'albums': ('Finish line', <String>[], ['Open photos']),
    'media': ('Race film', ['Community posts', 'Press kit'], ['Add a file']),
    'press': ('Scheduled for', <String>[], ['Write a release']),
    'cms': ('home-notice', <String>[], ['Edit']),
    'support': ('RJM-SUP-000123', <String>[], ['Add a ticket']),
    'broadcasts': ('Bib pickup', <String>[], ['New broadcast']),
    'moderation': ('Harassment', ['Communities'], <String>[]),
    'users': ('Corporate manager', ['Roles'], <String>[]),
    'permissions': ('Asha Kumari', <String>[], ['Edit']),
    'audit': ('Approve quota appeal', <String>[], <String>[]),
    'settings': ('group_max_quota', <String>[], ['Add setting']),
  };

  test('every section of the menu is tested', () {
    expect(
      adminMenu.values.expand((g) => g).map((p) => p.id).toSet(),
      sections.keys.toSet(),
    );
  });

  for (final s in sections.entries) {
    final (shows, tabs, opens) = s.value;
    testFits(
      'Admin ${s.key}',
      () => AdminDashboardScreen(section: s.key),
      role: ApiRole.SUPER_ADMIN,
      shows: shows,
      tabs: tabs,
      steps: [for (final o in opens) tap(o)],
    );
  }

  testWidgets('the menu opens a section and Back returns', (tester) async {
    signIn(ApiRole.SUPER_ADMIN);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (_, child) => AppFrame(child: child!),
        home: const AdminDashboardScreen(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Live race').hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('SOS: Medical'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Waiting for a decision'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
  });

  test('links in notifications open the right section', () {
    String section(String link) =>
        (notificationTarget(link, 'SYSTEM', ApiRole.SUPER_ADMIN)!
                as AdminDashboardScreen)
            .section;
    expect(section('/admin/stall-payments'), 'vendors');
    expect(section('/admin/appeals/member-limit'), 'applications');
    expect(section('/admin/tourism?tab=bookings'), 'tourism');
    expect(section('/admin/something-new'), 'overview');
    expect(notificationTarget('/admin/users', 'SYSTEM', ApiRole.RUNNER), null);
  });

  group('Requests', () {
    late final api = ApiClient();
    late List<http.Request> sent;
    late Object Function(http.Request) answer;

    setUp(() {
      signIn(ApiRole.SUPER_ADMIN);
      sent = [];
      answer = (_) => <String, Object>{};
      api.httpClient = MockClient((r) async {
        sent.add(r);
        return http.Response(jsonEncode(answer(r)), 200);
      });
    });

    String line(http.Request r) =>
        '${r.method} ${r.url.path.replaceFirst('/api/v1/', '')}';

    test('runners are fetched page by page', () async {
      answer = (r) {
        final from = int.parse(r.url.queryParameters['offset']!);
        return {
          'total': 250,
          'runners': [
            // The server gives fewer rows than asked for.
            for (var i = from; i < from + 100 && i < 250; i++) {'id': '$i'},
          ],
        };
      };
      final rows = await api.getAdminRunners();
      expect(rows.map((r) => r['id']).toSet(), hasLength(250));
      expect(sent, hasLength(3));
    });

    test('results are checked first and saved only when asked', () async {
      const rows = [
        {'bib': '1', 'status': 'DNF'},
      ];
      await api.importAdminResults('r1', rows, check: true, ranks: true);
      expect(line(sent.single), 'POST admin/content/results/races/r1/import');
      expect(jsonDecode(sent.single.body), {
        'rows': rows,
        'dryRun': true,
        'calculateRanks': true,
      });
    });

    test('changes go to the addresses the server has', () async {
      await api.saveAdminResult('RM27-1', {'status': 'DNS'});
      await api.unassignAdminStall('s1', refund: false);
      await api.refundAdminTourismBooking('b1', {'reference': 'x', 'note': ''});
      await api.assignAdminVolunteer('v1', {'assignedStation': ''});
      await api.deleteAdminPressFile('p1', 'cover');
      expect(sent.map(line), [
        'PUT admin/content/results/entries/RM27-1',
        'POST admin/stalls/s1/unassign',
        'POST admin/tourism/bookings/b1/refunded',
        'PATCH volunteers/v1/assignment',
        'DELETE admin/content/press/p1/cover',
      ]);
      expect(jsonDecode(sent[1].body), {'refund': false});
      expect(jsonDecode(sent[2].body), {'reference': 'x'});
      // Empty text clears a station, so it must reach the server.
      expect(jsonDecode(sent[3].body), {'assignedStation': ''});
    });
  });

  group('Forms', () {
    Future<void> open(WidgetTester tester, AdminForm form) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(body: SingleChildScrollView(child: form)),
        ),
      );
    }

    testWidgets('hidden fields are neither required nor saved', (tester) async {
      Json? saved;
      await open(
        tester,
        AdminForm(
          submit: 'Save',
          fields: [
            const AdminField.choice('who', 'Who', {
              'SELF': 'Runner',
              'OTHER': 'Someone else',
            }, initial: 'SELF'),
            AdminField('name', 'Name', when: (v) => v['who'] == 'OTHER'),
            const AdminField.number('rank', 'Rank', 1, 9, optional: true),
          ],
          save: (v) async {
            saved = v;
            throw const InputProblem('Shown to the person');
          },
        ),
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, {'who': 'SELF', 'rank': null});
      expect(find.text('Shown to the person'), findsOneWidget);

      saved = null;
      await tester.tap(find.text('Runner'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Someone else').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('Fill this in'), findsOneWidget);
    });

    test('times are shown for India', () {
      expect(
        indiaTime('2027-11-20T19:00:00Z'),
        DateTime.utc(2027, 11, 21, 0, 30),
      );
    });
  });

  group('Sheets', () {
    List<List<String>> csv(String text) =>
        readSheet('a.csv', Uint8List.fromList(utf8.encode(text)));

    test('a timing sheet from Excel is read', () {
      final rows = resultRows(
        csv(
          '\uFEFFBib No;Chip Time;Status;Pos\r\n1001;1:41:55;;3\r\n1002;;dnf;\r\n;;;\r\n',
        ),
      );
      expect(rows, [
        {
          'bib': '1001',
          'netTime': '1:41:55',
          'overallRank': '3',
          'status': 'FINISHED',
        },
        {'bib': '1002', 'status': 'DNF'},
      ]);
      expect(
        () => resultRows(csv('Name,Time\nA,1')),
        throwsA(isA<InputProblem>()),
      );
    });

    test('a broken file gives a message people understand', () {
      expect(
        () => readSheet('a.xlsx', Uint8List.fromList([1, 2, 3])),
        throwsA(
          isA<InputProblem>().having(errorText, 'text', contains('Save it as')),
        ),
      );
    });

    test('a photo list works with and without a header', () {
      const expected = [
        {'file': 'a.jpg', 'bibs': '101 102'},
      ];
      expect(photoBibRows(csv('a.jpg,101,102')), expected);
      expect(photoBibRows(csv('Photo,Bibs\na.jpg,101 102')), expected);
    });

    test('exports cannot start a formula and can be read back', () {
      final text = toCsv(
        ['Name', 'Amount'],
        [
          ['=HYPERLINK("x")', -5],
          ['Ravi "R", Kumar', 10],
        ],
      );
      expect(csv(text), [
        ['Name', 'Amount'],
        ['\'=HYPERLINK("x")', '-5'],
        ['Ravi "R", Kumar', '10'],
      ]);
    });

    test('race times', () {
      expect(parseRaceTime('1:41:55'), 6115);
      expect(parseRaceTime('42:10'), 2530);
      expect(parseRaceTime('1:75:00'), null);
      expect(parseRaceTime('soon'), null);
      expect(formatRaceTime(6115), '1:41:55');
    });
  });
}
