import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rajgir_marathon/config/app_theme.dart';
import 'package:rajgir_marathon/core/api/api_client.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/providers/auth_provider.dart';
import 'package:rajgir_marathon/widgets/custom_text_field.dart';
import 'package:rajgir_marathon/widgets/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

/// Phones and tablets the app must fit, with the largest text the app allows on the small ones.
const devices = {
  'small phone, large text': (Size(320, 568), 1.3),
  'phone, large text': (Size(360, 740), 1.3),
  'large phone': (Size(412, 915), 1.0),
  'phone on its side': (Size(740, 360), 1.0),
  'tablet': (Size(768, 1024), 1.0),
};

ApiUser testUser(ApiRole? role) => ApiUser(
  id: 'me',
  email: 'venkatanarasimharajuvaripeta@example-organisation.com',
  phone: '9876543210',
  firstName: 'Venkatanarasimha',
  lastName: 'Rajuvaripeta',
  fullName: 'Venkatanarasimha Rajuvaripeta',
  role: role,
  status: AccountStatus.ACTIVE,
  emailVerified: true,
);

/// Answers a test file adds to the shared ones, or uses instead of them.
final Map<String, Object> moreFixtures = {};

/// Paths the app asked for that have no fixture (answered with 404).
final Set<String> unanswered = {};

Future<void> setUpApp() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final loader = FontLoader('Inter');
  for (final w in ['Regular', 'Medium', 'SemiBold']) {
    loader.addFont(
      File('assets/fonts/Inter-$w.ttf')
          .readAsBytes()
          .then((b) => ByteData.sublistView(b)),
    );
  }
  await loader.load();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('razorpay_flutter'),
        (_) async => null,
      );
}

void signIn(ApiRole? role, {bool signedIn = true}) {
  final user = testUser(role);
  SharedPreferences.setMockInitialValues(
    signedIn
        ? {
            'access_token': 'a',
            'refresh_token': 'r',
            'cached_user': jsonEncode(user.toJson()),
          }
        : {},
  );
  AuthProvider().syncUser(signedIn ? user : null);
  ApiClient().httpClient = MockClient((req) async {
    final path = req.url.path.replaceFirst('/api/v1/', '');
    final body = path == 'auth/me'
        ? {'user': user.toJson(), ...user.toJson()}
        : moreFixtures[path] ??
              fixtures['$path ${role?.name}'] ??
              fixtures[path];
    if (body == null) {
      unanswered.add(path);
      return http.Response('{"message":"Not found"}', 404);
    }
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  });
}

/// Declares one test per device: the screen must lay out and scroll from top to bottom without
/// an overflow or any other error.
void testFits(
  String name,
  Widget Function() screen, {
  ApiRole? role,
  bool signedIn = true,
  List<String> tabs = const [],
  List<Future<void> Function(WidgetTester)> steps = const [],
  String? shows,
}) {
  for (final device in devices.entries) {
    testWidgets('$name fits: ${device.key}', (tester) async {
      signIn(role, signedIn: signedIn);
      final (size, scale) = device.value;
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      unanswered.clear();
      _lookFor = shows;
      final problems = <String>{};
      final previous = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        final where = RegExp(r'file:///\S*?/lib/(\S+)').firstMatch(text)?[1];
        problems.add('${d.exceptionAsString().split('\n').first} at $where');
      };
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (_, child) => AppFrame(child: child!),
            home: screen(),
          ),
        );
        await _settle(tester);
        await _scrollThrough(tester);
        for (final tab in tabs) {
          final tabs = find.widgetWithText(Tab, tab);
          final any = tabs.evaluate().isEmpty ? find.text(tab) : tabs;
          final target = any.hitTestable();
          if (target.evaluate().isEmpty && any.evaluate().isNotEmpty) {
            await tester.ensureVisible(any.first);
            await tester.pump(const Duration(milliseconds: 400));
          }
          if (any.evaluate().isEmpty) {
            problems.add('No tab called "$tab"');
            continue;
          }
          await tester.tap(any.first, warnIfMissed: false);
          await _settle(tester);
          await _scrollThrough(tester);
        }
        for (final step in steps) {
          await step(tester);
          await _settle(tester);
          await _scrollThrough(tester);
        }
        if (_lookFor != null) {
          problems.add('Does not show "$shows"');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 30));
      } finally {
        FlutterError.onError = previous;
      }
      if (unanswered.isNotEmpty) {
        // ignore: avoid_print
        print('~ $name: ${unanswered.join(', ')}');
      }
      for (final p in problems) {
        // ignore: avoid_print
        print('* $p');
      }
      if (problems.isNotEmpty) fail('See the lines above.');
    });
  }
}

/// Types into the field whose label starts with [label].
void fill(WidgetTester tester, String label, String value) {
  final field = tester.widget<CustomTextField>(
    find.byWidgetPredicate(
      (w) => w is CustomTextField && w.label.startsWith(label),
    ),
  );
  field.controller!.text = value;
}

/// Text still to be found on the screen under test. Long lists only build the rows on screen, so
/// it is looked for all the way down.
String? _lookFor;

void _look() {
  final text = _lookFor;
  if (text != null && find.textContaining(text).evaluate().isNotEmpty) {
    _lookFor = null;
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
  _look();
}

/// Scrolls the tallest vertical list to its end, so rows built late are laid out too, then back.
Future<void> _scrollThrough(WidgetTester tester) async {
  ScrollableState? main;
  for (final e in find.byType(Scrollable).hitTestable().evaluate()) {
    final s = (e as StatefulElement).state as ScrollableState;
    if (s.position.axis != Axis.vertical || !s.position.hasContentDimensions) {
      continue;
    }
    if (main == null ||
        s.position.maxScrollExtent > main.position.maxScrollExtent) {
      main = s;
    }
  }
  if (main == null) return;
  final position = main.position;
  for (var i = 0; i < 60 && position.pixels < position.maxScrollExtent; i++) {
    position.jumpTo(
      (position.pixels + position.viewportDimension * 0.8).clamp(
        0,
        position.maxScrollExtent,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    _look();
  }
  position.jumpTo(0);
  await tester.pump(const Duration(milliseconds: 100));
}
