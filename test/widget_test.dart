import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajgir_marathon/core/utils/registration_guard.dart';
import 'package:rajgir_marathon/models/runner_model.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/providers/auth_provider.dart';
import 'package:rajgir_marathon/screens/admin/admin_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/group_partner/group_partner_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/influencer/influencer_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/volunteer/volunteer_dashboard_screen.dart';
import 'package:rajgir_marathon/widgets/custom_button.dart';

void main() {
  group('Rajgir Marathon Business Logic Tests', () {
    test('PriceQuote calculates correct fee and coupon discount for Half Marathon', () {
      // 21.1 KM base fee is 1499
      final quoteNoCoupon = PriceQuote.calculate('21.1 KM');
      expect(quoteNoCoupon.category.distance, '21.1 KM');
      expect(quoteNoCoupon.gross, 1499);
      expect(quoteNoCoupon.discount, 0);
      expect(quoteNoCoupon.net, 1499);

      // RAJGIR100 gives 10% discount
      final quotePercentCoupon = PriceQuote.calculate('21.1 KM', couponCode: 'RAJGIR100');
      expect(quotePercentCoupon.discount, (1499 * 0.1).round());
      expect(quotePercentCoupon.net, 1499 - (1499 * 0.1).round());

      // EARLYBIRD gives 200 flat discount
      final quoteFlatCoupon = PriceQuote.calculate('21.1 KM', couponCode: 'EARLYBIRD');
      expect(quoteFlatCoupon.discount, 200);
      expect(quoteFlatCoupon.net, 1299);
    });

    test('PriceQuote calculates with add-ons correctly', () {
      // 42.2 KM is 1999 + Hoodie (899)
      final quote = PriceQuote.calculate('42.2 KM', selectedAddonIds: ['hoodie']);
      expect(quote.gross, 1999 + 899);
      expect(quote.net, 1999 + 899);
    });

    test('ApiUser deserializes accurately from backend JSON payload', () {
      final json = {
        'id': 'u-1234',
        'email': 'athlete@example.com',
        'phone': '9876543210',
        'full_name': 'Aarav Patel',
        'role': 'RUNNER',
        'status': 'ACTIVE',
        'emailVerified': true,
      };

      final user = ApiUser.fromJson(json);
      expect(user.id, 'u-1234');
      expect(user.email, 'athlete@example.com');
      expect(user.fullName, 'Aarav Patel');
      expect(user.role, ApiRole.RUNNER);
      expect(user.status, AccountStatus.ACTIVE);
      expect(user.emailVerified, true);
    });
  });

  group('Widget Component Tests', () {
    testWidgets('CustomButton renders text and triggers callback', (WidgetTester tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomButton(
              text: 'Register Now',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Register Now'), findsOneWidget);
      await tester.tap(find.text('Register Now'));
      expect(tapped, isTrue);
    });
  });

  group('Multi-Role Routing, Guard & Auth Sync Tests (All 11 Roles)', () {
    test('ApiUser parses all 11 backend roles and 4 account statuses', () {
      const roles = [
        'RUNNER',
        'VOLUNTEER',
        'INFLUENCER',
        'TEAM_CAPTAIN',
        'CORPORATE_MANAGER',
        'SCHOOL_COORDINATOR',
        'SPONSOR',
        'VENDOR',
        'TOURISM_PARTNER',
        'ORGANIZER',
        'SUPER_ADMIN',
      ];
      for (final r in roles) {
        final u = ApiUser.fromJson({
          'id': 'id-$r',
          'email': '$r@example.com',
          'fullName': 'Test $r',
          'role': r,
          'status': 'PENDING_APPROVAL',
          'emailVerified': true,
        });
        expect(u.role?.name, r);
        expect(u.status, AccountStatus.PENDING_APPROVAL);
      }
    });

    test('RegistrationGuard.dashboardForRole maps all 11 roles to correct dashboards', () {
      expect(RegistrationGuard.dashboardForRole(null), isNull);
      expect(RegistrationGuard.dashboardForRole(ApiRole.RUNNER), isA<RunnerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.VOLUNTEER), isA<VolunteerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.INFLUENCER), isA<InfluencerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.TEAM_CAPTAIN), isA<GroupPartnerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.CORPORATE_MANAGER), isA<GroupPartnerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.SCHOOL_COORDINATOR), isA<GroupPartnerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.SPONSOR), isA<GroupPartnerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.VENDOR), isA<GroupPartnerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.TOURISM_PARTNER), isA<GroupPartnerDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.ORGANIZER), isA<AdminDashboardScreen>());
      expect(RegistrationGuard.dashboardForRole(ApiRole.SUPER_ADMIN), isA<AdminDashboardScreen>());
    });

    test('AuthProvider singleton notifies listeners on syncUser login and logout', () {
      int notifications = 0;
      final provider = AuthProvider();
      void listener() => notifications++;
      provider.addListener(listener);

      final volunteer = ApiUser(
        id: 'v-1',
        email: 'vol@example.com',
        fullName: 'Sam Volunteer',
        role: ApiRole.VOLUNTEER,
        status: AccountStatus.ACTIVE,
        emailVerified: true,
      );
      provider.syncUser(volunteer);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.currentUser?.role, ApiRole.VOLUNTEER);
      expect(notifications, 1);

      provider.syncUser(null);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.currentUser, isNull);
      expect(notifications, 2);

      provider.removeListener(listener);
    });

    testWidgets('RegistrationGuard.showAlreadyRegisteredDialog blocks cross-role registration',
        (WidgetTester tester) async {
      final volunteer = ApiUser(
        id: 'v-1',
        email: 'sam@example.com',
        fullName: 'Sam Volunteer',
        role: ApiRole.VOLUNTEER,
        status: AccountStatus.ACTIVE,
        emailVerified: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => RegistrationGuard.showAlreadyRegisteredDialog(
                  context,
                  user: volunteer,
                  attemptedRoleLabel: 'Runner',
                ),
                child: const Text('Try Register'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Try Register'));
      await tester.pumpAndSettle();

      expect(find.text('Already registered'), findsOneWidget);
      expect(find.textContaining('Sam Volunteer, this account is registered as Volunteer.'), findsOneWidget);
      expect(find.textContaining('so it cannot also register as Runner.'), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Already registered'), findsNothing);
    });
  });
}
