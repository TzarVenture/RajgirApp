import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rajgir_marathon/core/api/api_client.dart';
import 'package:rajgir_marathon/core/errors/api_exception.dart';
import 'package:rajgir_marathon/core/utils/tourism.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/widgets/home_sections.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);
  final api = ApiClient();

  group('Server answers', () {
    setUp(() => signIn(ApiRole.TOURISM_PARTNER));

    test('lists inside an envelope are read', () async {
      expect((await api.listCommunities()).communities, hasLength(1));
      expect(await api.getTourismPartnerPackages(), hasLength(1));
    });

    test('chat messages come oldest first', () async {
      final page = await api.getChatMessages('h1');
      expect(page.messages.map((m) => m.id), ['m1', 'm2']);
      expect(page.hasMore, isFalse);
    });
  });

  test('requests that expire together share one token refresh', () async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'old',
      'refresh_token': 'r1',
    });
    var refreshes = 0;
    api.httpClient = MockClient((req) async {
      if (req.url.path.endsWith('auth/refresh')) {
        refreshes++;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response(
          jsonEncode({
            'session': {
              'accessToken': 'new',
              'refreshToken': 'r2',
              'expiresAt': 0,
            },
          }),
          200,
        );
      }
      return req.headers['Authorization'] == 'Bearer new'
          ? http.Response('[]', 200)
          : http.Response('{"code":"SESSION_EXPIRED"}', 401);
    });
    await Future.wait([
      api.getTourismPartnerBookings(),
      api.getMyTourismBookings(),
      api.getTourismPartnerPackages(),
    ]);
    expect(refreshes, 1);
  });

  test('admin accounts cannot sign in to the app', () async {
    api.httpClient = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'session': {'accessToken': 'a', 'refreshToken': 'r', 'expiresAt': 0},
          'user': testUser(ApiRole.SUPER_ADMIN).toJson(),
        }),
        200,
      ),
    );
    await expectLater(
      api.login(identifier: 'admin@example.com', password: 'x'),
      throwsA(isA<ApiException>()),
    );
  });

  test('organizer (staff) accounts cannot sign in to the app', () async {
    api.httpClient = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'session': {'accessToken': 'a', 'refreshToken': 'r', 'expiresAt': 0},
          'user': {...testUser(ApiRole.RUNNER).toJson(), 'role': 'ORGANIZER'},
        }),
        200,
      ),
    );
    await expectLater(
      api.login(identifier: 'staff@example.com', password: 'x'),
      throwsA(isA<ApiException>()),
    );
  });

  group('Tourism prices', () {
    final pkg = {...tourismPackage};
    PriceEstimate stay(String from, String to, {int units = 1, int? guests}) =>
        estimatePrice(
          pkg,
          start: parseDay(from),
          end: parseDay(to),
          units: units,
          guests: guests,
          runnerDiscount: true,
        );

    test('a stay costs rooms times nights, less the runner discount', () {
      final e = stay('2027-11-19', '2027-11-21', units: 2, guests: 4);
      expect(e.problem, isNull);
      expect(e.nights, 2);
      expect(e.subtotal, 124999 * 4);
      expect(e.total, e.subtotal - (e.subtotal * 0.1).round());
    });

    test('too many guests, too many nights and closed dates are refused', () {
      expect(
        stay('2027-11-19', '2027-11-20', guests: 3).problem,
        contains('at most 2'),
      );
      expect(
        stay('2027-11-16', '2027-11-22').problem,
        contains('Maximum stay'),
      );
      expect(stay('2027-11-24', '2027-11-27').problem, contains('Available'));
      // The last night may be the last day on sale, so check-out is the day after.
      expect(stay('2027-11-24', '2027-11-26').problem, isNull);
    });

    test('filters and sorting', () {
      final cheap = {
        ...pkg,
        'id': 'k2',
        'priceInr': 900,
        'featured': false,
        'amenities': <String>[],
        'partner': {'distanceKm': 9},
      };
      final rows = [cheap, pkg];
      List<Object?> ids(TourismFilters f) =>
          filterPackages(rows, f).map((p) => p['id']).toList();
      expect(ids(const TourismFilters()), ['k1', 'k2']);
      expect(ids(const TourismFilters(sort: 'price-asc')), ['k2', 'k1']);
      expect(ids(const TourismFilters(maxPrice: 1000)), ['k2']);
      expect(ids(const TourismFilters(maxDistanceKm: 5)), ['k1']);
      expect(ids(const TourismFilters(amenities: {'WIFI'})), ['k1']);
    });
  });

  test('the countdown ends at the first start, in India time', () {
    expect(RaceEvent.startUtc(const []), DateTime.utc(2027, 11, 20, 23, 30));
  });
}
