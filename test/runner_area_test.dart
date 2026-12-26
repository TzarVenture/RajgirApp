import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rajgir_marathon/config/app_theme.dart';
import 'package:rajgir_marathon/core/api/api_client.dart';
import 'package:rajgir_marathon/core/utils/runner_documents.dart';
import 'package:rajgir_marathon/models/certificate_model.dart';
import 'package:rajgir_marathon/models/race_entry_rules.dart';
import 'package:rajgir_marathon/models/runner_hub_helpers.dart';
import 'package:rajgir_marathon/models/runner_model.dart';
import 'package:rajgir_marathon/models/runner_stage.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/screens/auth/signup_screen.dart';
import 'package:rajgir_marathon/screens/media/media_screen.dart';
import 'package:rajgir_marathon/screens/media/photo_viewer.dart';
import 'package:rajgir_marathon/screens/races/race_planner.dart';
import 'package:rajgir_marathon/screens/races/races_screen.dart';
import 'package:rajgir_marathon/screens/results/leaderboard_screen.dart';
import 'package:rajgir_marathon/screens/results/public_result.dart';
import 'package:rajgir_marathon/screens/results/results_screen.dart';
import 'package:rajgir_marathon/screens/runner/awaiting_race_view.dart';
import 'package:rajgir_marathon/screens/runner/certificate_sheet.dart';
import 'package:rajgir_marathon/screens/runner/runner_choose_race_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_medical_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_pass_view.dart';
import 'package:rajgir_marathon/screens/runner/runner_payment_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_payments_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_registration_wizard.dart';
import 'package:rajgir_marathon/screens/runner/runner_splits_screen.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

typedef Json = Map<String, dynamic>;

/// A copy without const types, as it comes from the server.
Json copy(Object value, [Json changes = const {}]) => {
  ...jsonDecode(jsonEncode(value)) as Json,
  ...changes,
};

const result = {
  'status': 'FINISHED',
  'gunTimeSeconds': 14520,
  'netTimeSeconds': 14400,
  'overallRank': 123,
  'genderRank': 101,
  'categoryRank': 45,
  'ageCategory': 'Men Veterans 35-44',
  'splits': [
    {'label': '5K', 'distanceKm': 5, 'elapsedSeconds': 1700},
    {'label': 'Half', 'distanceKm': 21.0975, 'elapsedSeconds': 7200},
  ],
  'publishedAt': '2027-11-22T06:00:00Z',
};

RunnerRegistration reg([Json changes = const {}]) =>
    RunnerRegistration.fromJson(copy(registration, changes));

final race = RaceCategory.fromJson(copy(races.first));

Json publicRow(int i, [Json changes = const {}]) => {
  'id': 'res$i',
  'name': longName,
  'bib': 'F-0$i',
  'gender': 'M',
  'distance': '42.2 KM',
  'raceTitle': 'Full Heritage Marathon through the five hills of Rajgir',
  'status': 'FINISHED',
  'gunTime': '4:02:00',
  'netTime': '4:00:00',
  'overallRank': i,
  'genderRank': i + 100,
  'categoryRank': i + 200,
  'ageCategory': 'Men Veterans 35-44',
  ...changes,
};

final board = {
  'race': {
    'distance': '42.2 KM',
    'title': 'Full Heritage Marathon',
    'publishedAt': '2027-11-22T06:00:00Z',
    'note': longText,
  },
  'total': 60,
  'page': 1,
  'pageSize': 50,
  'ageCategories': ['Men Veterans 35-44', 'Women Open 18-34'],
  'results': [
    for (var i = 1; i <= 8; i++) publicRow(i),
    publicRow(9, {'status': 'DNF', 'netTime': null, 'overallRank': null}),
  ],
};

final photo = {
  'id': 'ph1',
  'kind': 'IMAGE',
  'source': 'UPLOAD',
  'url': '',
  'title': 'Start line at the Vishwa Shanti Stupa',
  'caption': longText,
};

final mine = <String, Object>{
  'content/results/42.2%20KM': board,
  'content/results/search': {
    'results': [publicRow(1), publicRow(2)],
  },
  'content/results/entry/res1': {
    ...publicRow(1),
    'finishers': 480,
    'splits': [
      {'label': 'Half', 'distanceKm': 21.1, 'elapsed': '2:00:00'},
      {'label': '', 'distanceKm': null, 'elapsed': null},
    ],
  },
  'content/photos/by-bib/F-01': {
    'bib': 'F-01',
    'items': [photo, photo, photo],
  },
  'content/media': {
    'community': [
      {...photo, 'creatorHandle': '@early_morning_runners_of_rajgir'},
      {
        'kind': 'VIDEO',
        'source': 'YOUTUBE',
        'url': 'https://example.com/v',
        'title': 'Training on the hills',
      },
    ],
  },
  'content/press-kit': {
    'items': [
      {
        ...photo,
        'fileName': 'rajgir-marathon-official-logo-pack-2027.zip',
        'bytes': 5400000,
      },
    ],
  },
};

/// What the app sent, and answers given per path.
final sent = <(String, String, Object?)>[];

/// GET runners/me/checkout: the race being paid for; [registrationNumber] is set once paid.
Map<String, Object?> checkout(Object? registrationNumber) => {
  'checkoutId': 'c0ffee00-0000-4000-8000-000000000001',
  'distance': registration['distance'],
  'raceTitle': registration['raceTitle'],
  'baseFee': registration['baseFee'],
  'selectedAddons': const <Object>[],
  'discountAmount': 0,
  'couponCode': null,
  'netAmount': 1800,
  'registrationNumber': registrationNumber,
};

void answer(Object? Function(String method, String path) reply) {
  sent.clear();
  ApiClient().httpClient = MockClient((req) async {
    final path = req.url.path.replaceFirst('/api/v1/', '');
    sent.add((
      req.method,
      path,
      req.body.isEmpty ? null : jsonDecode(req.body),
    ));
    final r = reply(req.method, path);
    final (status, body) = r is (int, Object?)
        ? r
        : r == null
        ? (404, {'message': 'Not found'})
        : (200, r);
    return http.Response.bytes(utf8.encode(jsonEncode(body)), status);
  });
}

/// The shared fixtures plus [mine]. Called while the screen is built, after the harness signed in.
Widget withMine(Widget screen) {
  ApiClient().httpClient = MockClient((req) async {
    final path = req.url.path.replaceFirst('/api/v1/', '');
    final body = mine[path] ?? fixtures[path];
    return http.Response.bytes(
      utf8.encode(jsonEncode(body ?? {'message': 'Not found'})),
      body == null ? 404 : 200,
    );
  });
  return screen;
}

Future<void> show(WidgetTester tester, Widget screen) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 2600);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.lightTheme, home: screen),
  );
  await settle(tester);
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.tap(f.first);
  await settle(tester);
}

/// Unmounts and lets snack bars and timers run out.
Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 30));
}

/// Answers the Razorpay plugin: the payment went through.
void razorpaySucceeds() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('razorpay_flutter');
  messenger.setMockMethodCallHandler(
    channel,
    (call) async => call.method == 'open'
        ? {
            'type': 0,
            'data': {
              'razorpay_payment_id': 'pay_1',
              'razorpay_order_id': 'order_1',
              'razorpay_signature': 'sig',
            },
          }
        : null,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(channel, (_) async => null),
  );
}

const order = {
  'keyId': 'key',
  'orderId': 'order_1',
  'amountPaise': 162000,
  'currency': 'INR',
  'prefill': {'name': 'A', 'email': 'a@example.com', 'contact': '9876543210'},
};

void main() {
  setUpAll(setUpApp);
  const runner = ApiRole.RUNNER;

  group('layout', () {
    testFits(
      'Race not chosen',
      () => Scaffold(
        body: AwaitingRaceView(
          draft: reg(),
          races: [
            race,
            RaceCategory.fromJson(copy(races.last, {'spotsLeft': 40})),
          ],
          racesLoaded: true,
          appeals: const [
            {'categoryId': 'r2', 'status': 'PENDING'},
          ],
          onChoose: ([_]) {},
          onProfile: () {},
          onMedical: () {},
        ),
      ),
      role: runner,
    );
    testFits(
      'My payments',
      () => RunnerPaymentsScreen(
        registrations: [
          reg(),
          reg({'paymentStatus': 'PENDING', 'registrationNumber': 'RJM27-2'}),
        ],
      ),
      role: runner,
    );
    testFits(
      'Runner pass',
      () => RunnerPassView(registration: reg(), onDone: () {}),
      role: runner,
      shows: 'Scan at expo bib desk',
    );
    testFits(
      'Splits with a result',
      () => RunnerSplitsScreen(registration: reg({'result': result})),
      role: runner,
      shows: 'Finish (42.20 km)',
    );
    testFits(
      'Certificate',
      () => Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showCertificate(
              context,
              CertificateData.forPublicResult(publicRow(1))!,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
      steps: [(t) => t.tap(find.text('Open'))],
      shows: 'successfully completed the',
    );
    testFits(
      'Leaderboard',
      () => withMine(
        const LeaderboardScreen(distance: '42.2 KM', title: longName),
      ),
      shows: 'Did not finish',
    );
    testFits(
      'Public result',
      () => Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () {
              withMine(const SizedBox());
              showPublicResult(context, 'res1');
            },
            child: const Text('Open'),
          ),
        ),
      ),
      steps: [(t) => t.tap(find.text('Open'))],
      shows: '#1 of 480',
    );
    testFits(
      'Race photos',
      () => withMine(const MediaScreen(raceDay: true, bib: 'F-01')),
      tabs: ['Videos'],
      shows: 'Photos for bib F-01',
    );
    testFits(
      'Community and press kit',
      () => withMine(const MediaScreen()),
      tabs: ['Community', 'Press kit'],
      shows: 'rajgir-marathon-official-logo-pack',
    );
    testFits(
      'Photo viewer',
      () => PhotoViewer(photos: [photo, photo], initial: 1),
      shows: '2 of 2',
    );
    testFits(
      'Race planner',
      () => Scaffold(
        body: ListView(
          children: [
            RacePlanner(races: [race], onRegister: (_) {}),
            const RaceExtras(canRegister: true),
          ],
        ),
      ),
      shows: 'Timing checkpoints',
    );
  });

  group('rules', () {
    test('expected finish time', () {
      expect(finishTimeError('', race), isNull);
      expect(finishTimeError('4:30', race), isNull);
      expect(finishTimeError('4.30', race), contains('H:MM'));
      expect(finishTimeError('6:45', race), contains('cut-off'));
      expect(finishTimeError('1:00', race), isNull);
      expect(finishTimeError('1:00', race, checkRecord: true), isNotNull);
    });

    test('late entry', () {
      final closed = RaceCategory.fromJson(copy(races.last, {'spotsLeft': 40}));
      expect(race.isBookable, isTrue);
      expect(race.fewPlacesLabel, 'Only 12 left');
      expect(closed.unavailableLabel, 'Registration closed');
      expect(closed.canAppeal(5), isFalse);
      expect(closed.canAppeal(30), isTrue);
      Appeal approved(Duration left) => {
        'categoryId': 'r2',
        'status': 'APPROVED',
        'expiresAt': DateTime.now().add(left).toIso8601String(),
      };
      expect(appealApproved(approved(const Duration(hours: 1))), isTrue);
      final old = approved(const Duration(hours: -1));
      expect(appealApproved(old), isFalse);
      expect(previousAppealNote(old), contains('expired'));
      expect(appealFor([old], closed), old);
      expect(appealFor([old], race), isNull);
    });

    test('next step for the runner', () {
      RunnerStageKey at(RunnerRegistration r, DateTime now) => RunnerStage.of(
        r,
        RunnerCategoryOps.fromRegistration(r),
        now: now,
      ).key;
      final early = DateTime.utc(2027, 3), expo = DateTime.utc(2027, 11, 10);
      final after = DateTime.utc(2027, 11, 25);
      expect(at(reg({'paymentStatus': 'PENDING'}), early), RunnerStageKey.pay);
      expect(at(reg({'emergencyName': ''}), early), RunnerStageKey.medical);
      expect(at(reg(), early), RunnerStageKey.ready);
      expect(at(reg(), expo), RunnerStageKey.kit);
      expect(at(reg(), after), RunnerStageKey.awaitingResult);
      expect(at(reg({'result': result}), after), RunnerStageKey.result);
    });

    test('GST, pace and plan clock', () {
      final gst = GstBreakdown.compute(1620, 'Bihar');
      expect(gst.taxable, 1372.88);
      expect(gst.lines.map((l) => l.amount), everyElement(123.56));
      expect(GstBreakdown.compute(1620, 'Kerala').lines, hasLength(1));
      expect(RunnerCategoryOps.pace(14400, 42.195), '5:41 /km');
      expect(RunnerCategoryOps.pace(0, 5), '-');
      expect(planTime(3599.6), '1:00:00');
      expect(arrivalClock('05:00', 4 * 3600), '9:00 AM');
    });

    test('certificates only for finishers', () {
      final c = CertificateData.forPublicResult(publicRow(1))!;
      expect(c.highlights.first.value, '4:00:00');
      expect(
        CertificateData.forPublicResult(publicRow(1, {'status': 'DNF'})),
        isNull,
      );
      expect(rankLabel(null), '-');
      expect(resultStatusLabel('DNS'), 'Did not start');
    });

    test('mobile numbers', () {
      for (final typed in [
        '9876543210',
        '+91 98765 43210',
        '098765-43210',
        '919876543210',
      ]) {
        expect(normalizeMobile(typed), '9876543210', reason: typed);
      }
      expect(normalizeMobile('98765'), isNull);
      expect(normalizeMobile('+44 7911 123456'), isNull);
    });
  });

  testWidgets('certificate, receipt and pass become PDF files', (tester) async {
    await tester.runAsync(() async {
      final files = [
        await RunnerDocuments.certificate(
          CertificateData.forPublicResult(publicRow(1))!,
        ),
        await RunnerDocuments.receipt(reg()),
        await RunnerDocuments.pass(reg()),
      ];
      for (final bytes in files) {
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      }
    });
  });

  testWidgets('payment that cannot be verified is not called failed', (
    tester,
  ) async {
    signIn(runner);
    razorpaySucceeds();
    var paid = false;
    answer(
      (method, path) => switch (path) {
        'payments/runner/order' => order,
        'payments/runner/verify' => (500, {'message': 'Gateway timeout'}),
        // Pay-first: the registration exists only once the checkout is paid.
        'runners/me/checkout' => checkout(
          paid ? registration['registrationNumber'] : null,
        ),
        'runners/me' => paid ? registration : null,
        _ => null,
      },
    );
    await show(tester, const RunnerPaymentScreen());
    await tap(tester, find.textContaining('with Razorpay'));
    expect(find.text('We could not confirm your payment yet'), findsOneWidget);
    await tap(tester, find.text('Check payment status'));
    expect(find.textContaining('Not confirmed yet'), findsOneWidget);
    paid = true;
    await tap(tester, find.text('Check payment status'));
    expect(find.text('Registration confirmed'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a registration that was already paid shows the pass', (
    tester,
  ) async {
    signIn(runner);
    var reads = 0;
    answer(
      (method, path) => switch (path) {
        'payments/runner/order' => (
          409,
          {'message': 'You are already registered for 42.2 KM.'},
        ),
        // Unpaid when the screen opens, paid by the time Pay is tapped.
        'runners/me/checkout' => checkout(
          reads++ == 0 ? null : registration['registrationNumber'],
        ),
        'runners/me' => registration,
        _ => null,
      },
    );
    await show(tester, const RunnerPaymentScreen());
    await tap(tester, find.textContaining('with Razorpay'));
    expect(find.text('Registration confirmed'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a missing blood group is asked for, never guessed', (
    tester,
  ) async {
    signIn(runner);
    answer((_, _) => registration);
    await show(
      tester,
      RunnerMedicalScreen(registration: reg({'bloodGroup': ''})),
    );
    await tap(tester, find.text('Edit details'));
    final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip));
    expect(chips.where((c) => c.selected), isEmpty);
    await tap(tester, find.text('Save details'));
    expect(find.text('Choose your blood group.'), findsOneWidget);
    expect(sent.where((s) => s.$1 == 'PATCH'), isEmpty);

    await tap(tester, find.widgetWithText(ChoiceChip, 'O+'));
    fill(tester, 'Medical notes', '');
    await tap(tester, find.text('Save details'));
    expect(sent.firstWhere((s) => s.$1 == 'PATCH').$3, {
      'emergencyName': longName,
      'emergencyRelation': 'Brother',
      'emergencyPhone': '9876543211',
      'bloodGroup': 'O+',
      'medicalNotes': '',
    });
    await close(tester);
  });

  testWidgets('races that did not load are not offered', (tester) async {
    RaceCategoryCatalog.isLive = false;
    signIn(null);
    answer((_, _) => null);
    await show(tester, const RunnerRegistrationWizard());
    expect(find.textContaining('could not be loaded'), findsOneWidget);
    expect(find.text('Select category'), findsNothing);
    await close(tester);

    await show(tester, const RacesScreen());
    expect(
      find.text('Race categories could not be loaded right now.'),
      findsOneWidget,
    );
    expect(find.text('Register'), findsNothing);
    await close(tester);
  });

  testWidgets('bib name is checked and late entry is asked for', (
    tester,
  ) async {
    signIn(null);
    final closed = copy(races.last, {'spotsLeft': 40, 'isActive': true});
    answer(
      (method, path) => switch ((method, path)) {
        ('GET', 'events') => [races.first, closed],
        ('POST', 'runners/me/appeals') => {'id': 'a1', 'status': 'PENDING'},
        ('GET', 'runners/me/appeals') => <Object>[],
        _ => null,
      },
    );
    await show(tester, const RunnerRegistrationWizard());
    await tap(tester, find.text('Request late entry'));
    await tester.enterText(find.byType(TextField).last, 'I was travelling');
    await tap(tester, find.text('Submit appeal'));
    final appeal = sent.firstWhere((s) => s.$1 == 'POST');
    expect(appeal.$3, {'categoryId': 'r2', 'reason': 'I was travelling'});
    expect(find.textContaining('Late-entry request sent'), findsWidgets);

    await tap(tester, find.text('Continue'));
    fill(tester, 'Date of birth', '1990-05-14');
    fill(tester, 'Name on race bib', 'A-B');
    await tap(tester, find.text('Continue'));
    expect(find.textContaining('Only letters, numbers'), findsOneWidget);
    await close(tester);
  });

  testWidgets('leaderboard filters use the rank of the group', (tester) async {
    signIn(null);
    answer((_, _) => board);
    await show(
      tester,
      const LeaderboardScreen(distance: '42.2 KM', title: 'Full'),
    );
    expect(find.text('#1'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Men'));
    expect(find.text('#101'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Men Veterans 35-44'));
    expect(find.text('#201'), findsOneWidget);
    await close(tester);
  });

  testWidgets('search needs two letters and says when it failed', (
    tester,
  ) async {
    signIn(null);
    answer(
      (_, path) => switch (path) {
        'events' => races,
        'content/results' => {'races': <Object>[]},
        'content/results/search' => (503, {'message': 'Busy'}),
        _ => null,
      },
    );
    await show(tester, const ResultsScreen());
    await tester.enterText(find.byType(TextField).first, 'a');
    await tap(tester, find.text('Find'));
    expect(find.textContaining('at least two letters'), findsOneWidget);
    expect(sent.where((s) => s.$2.endsWith('search')), isEmpty);
    await tester.enterText(find.byType(TextField).first, 'anita');
    await tap(tester, find.text('Find'));
    expect(find.text('Could not load this'), findsOneWidget);
    await close(tester);
  });

  testWidgets('choosing a race sends only what was entered', (tester) async {
    signIn(runner);
    answer(
      (method, path) => switch (path) {
        'events' => [races.first],
        'runners/me/appeals' => <Object>[],
        'runners/me' => null,
        _ => method == 'POST' ? registration : null,
      },
    );
    await show(tester, const RunnerChooseRaceScreen());
    if (find.text('Continue to payment').evaluate().isEmpty) {
      await tap(tester, find.text('42.2 KM'));
    }
    fill(tester, 'Expected finish time', '9:00');
    await tap(tester, find.text('Continue to payment'));
    expect(find.textContaining('beyond the'), findsWidgets);
    expect(sent.where((s) => s.$1 == 'POST'), isEmpty);

    fill(tester, 'Expected finish time', '');
    await tap(tester, find.text('Continue to payment'));
    final body = sent.firstWhere((s) => s.$1 == 'POST').$3! as Json;
    expect(body['categoryDistance'], '42.2 KM');
    expect(body.containsKey('couponCode'), isFalse);
    expect(body.containsKey('estimatedFinishTime'), isFalse);
    await close(tester);
  });
}
