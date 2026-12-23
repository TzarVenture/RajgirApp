import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajgir_marathon/core/utils/bib_pdf_generator.dart';
import 'package:rajgir_marathon/core/utils/registration_guard.dart';
import 'package:rajgir_marathon/models/community_model.dart';
import 'package:rajgir_marathon/models/runner_hub_helpers.dart';
import 'package:rajgir_marathon/models/runner_model.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/providers/auth_provider.dart';
import 'package:rajgir_marathon/screens/group_partner/group_partner_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/influencer/influencer_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/volunteer/volunteer_dashboard_screen.dart';
import 'package:rajgir_marathon/widgets/custom_button.dart';

void main() {
  group('Rajgir Marathon Business Logic Tests', () {
    test(
      'PriceQuote calculates correct fee and coupon discount for Half Marathon',
      () {
        // 21.1 KM base fee is 1499
        final quoteNoCoupon = PriceQuote.calculate('21.1 KM');
        expect(quoteNoCoupon.category.distance, '21.1 KM');
        expect(quoteNoCoupon.gross, 1499);
        expect(quoteNoCoupon.discount, 0);
        expect(quoteNoCoupon.net, 1499);

        // RAJGIR100 gives 10% discount
        final quotePercentCoupon = PriceQuote.calculate(
          '21.1 KM',
          couponCode: 'RAJGIR100',
        );
        expect(quotePercentCoupon.discount, (1499 * 0.1).round());
        expect(quotePercentCoupon.net, 1499 - (1499 * 0.1).round());

        // EARLYBIRD gives 200 flat discount
        final quoteFlatCoupon = PriceQuote.calculate(
          '21.1 KM',
          couponCode: 'EARLYBIRD',
        );
        expect(quoteFlatCoupon.discount, 200);
        expect(quoteFlatCoupon.net, 1299);
      },
    );

    test('PriceQuote calculates with add-ons correctly', () {
      // 42.2 KM is 1999 + Hoodie (899)
      final quote = PriceQuote.calculate(
        '42.2 KM',
        selectedAddonIds: ['hoodie'],
      );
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
    testWidgets('CustomButton renders text and triggers callback', (
      WidgetTester tester,
    ) async {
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

  group('Multi-Role Routing, Guard & Auth Sync Tests (All 9 App Roles)', () {
    test('ApiUser parses all 9 app backend roles and 4 account statuses', () {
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

    test('RegistrationGuard.dashboardForRole maps all 9 app roles to correct dashboards', () {
      expect(RegistrationGuard.dashboardForRole(null), isNull);
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.RUNNER),
        isA<RunnerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.VOLUNTEER),
        isA<VolunteerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.INFLUENCER),
        isA<InfluencerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.TEAM_CAPTAIN),
        isA<GroupPartnerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.CORPORATE_MANAGER),
        isA<GroupPartnerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.SCHOOL_COORDINATOR),
        isA<GroupPartnerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.SPONSOR),
        isA<GroupPartnerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.VENDOR),
        isA<GroupPartnerDashboardScreen>(),
      );
      expect(
        RegistrationGuard.dashboardForRole(ApiRole.TOURISM_PARTNER),
        isA<GroupPartnerDashboardScreen>(),
      );
    });

    test(
      'AuthProvider singleton notifies listeners on syncUser login and logout',
      () {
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
      },
    );

    testWidgets(
      'RegistrationGuard.showAlreadyRegisteredDialog blocks cross-role registration',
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
                  onPressed: () =>
                      RegistrationGuard.showAlreadyRegisteredDialog(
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
        expect(
          find.textContaining(
            'Sam Volunteer, this account is registered as Volunteer.',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('so it cannot also register as Runner.'),
          findsOneWidget,
        );

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('Already registered'), findsNothing);
      },
    );

    test(
      'RaceCategory.fromJson & PriceQuote support dynamic backend categories',
      () {
        final liveCat = RaceCategory.fromJson({
          'id': 'ba1525bb-58b7-43d8-be29-801851cff3e7',
          'distance': '35 KM',
          'title': 'Happy Marathon',
          'fee': 800,
          'minAge': 18,
          'startTime': '05:00',
          'cutoffMinutes': 360,
          'capacity': 1000,
          'isTimed': true,
          'isActive': true,
          'spotsLeft': 997,
        });
        expect(liveCat.distance, '35 KM');
        expect(liveCat.formattedStartTime, '05:00 AM');
        expect(liveCat.formattedCutoff, '6h 00m');
        expect(liveCat.spotsLeft, 997);

        final quote = PriceQuote.calculate(
          '35 KM',
          categories: [liveCat],
          couponCode: 'EARLYBIRD',
        );
        expect(quote.gross, 800);
        expect(quote.discount, 200);
        expect(quote.net, 600);
      },
    );

    test('RunnerCategoryOps, TrainingPlanSummary, and GstBreakdown match backend/web rules', () {
      final reg = RunnerRegistration.fromJson({
        'id': 'reg-1',
        'registrationNumber': 'RJG-2027-3K-9828',
        'distance': '2 KM',
        'raceTitle': '2K Heritage Fun Run',
        'baseFee': 499,
        'firstName': 'Sam',
        'lastName': 'Runner',
        'email': 'sam@example.com',
        'phone': '9876543210',
        'dateOfBirth': '1998-05-10',
        'ageOnRaceDay': 29,
        'gender': 'Male',
        'bibName': 'SAM',
        'bloodGroup': 'O+',
        'tshirtSize': 'L',
        'emergencyName': 'Alex',
        'emergencyRelation': 'Brother',
        'emergencyPhone': '9876543211',
        'city': 'Patna',
        'state': 'Bihar',
        'pincode': '800001',
        'grossAmount': 499,
        'netAmount': 499,
        'paymentStatus': 'CONFIRMED',
        'waiverAgreed': true,
        'createdAt': '2026-11-18T10:00:00Z',
        'raceCategory': {
          'id': 'cat-2k',
          'distance': '2 KM',
          'title': '2K Heritage Fun Run',
          'isTimed': false,
          'startTime': '07:00',
          'cutoffMinutes': 60,
          'minAge': 5,
        },
      });

      final ops = RunnerCategoryOps.fromRegistration(reg);
      expect(ops.isTimed, false);
      expect(ops.formattedStartTime, '7:00 AM');
      expect(ops.formattedCutoff, '1 h');
      expect(ops.courseClosesClock, '8:00 AM');
      expect(ops.ageGroupFor(reg), 'Open (non-competitive)');
      expect(ops.planWeeks, 4);

      final plan = TrainingPlanSummary.build(ops);
      expect(plan.totalWeeks, 4);
      expect(plan.weeks.length, 4);
      expect(plan.weeks.last.phase, 'Race week');

      final gstBihar = GstBreakdown.compute(499, 'Bihar');
      expect(gstBihar.isIntraState, true);
      expect(gstBihar.cgst + gstBihar.sgst, gstBihar.totalGst);
      expect(gstBihar.taxableAmount + gstBihar.totalGst, 499);

      final gstOutside = GstBreakdown.compute(1499, 'Maharashtra');
      expect(gstOutside.isIntraState, false);
      expect(gstOutside.igst, gstOutside.totalGst);
    });

    test(
      'BibPdfGenerator produces valid PDF bytes with front, back & QR',
      () async {
        final reg = RunnerRegistration.fromJson({
          'id': 'reg-pdf-1',
          'registrationNumber': 'RJG-2027-3K-9828',
          'distance': '2 KM',
          'raceTitle': '2K Heritage Fun Run',
          'baseFee': 499,
          'firstName': 'Sam',
          'lastName': 'Runner',
          'email': 'sam@example.com',
          'phone': '9876543210',
          'dateOfBirth': '1998-05-10',
          'ageOnRaceDay': 29,
          'gender': 'Male',
          'bibName': 'SAM',
          'bloodGroup': 'O+',
          'tshirtSize': 'L',
          'emergencyName': 'Alex',
          'emergencyRelation': 'Brother',
          'emergencyPhone': '9876543211',
          'city': 'Patna',
          'state': 'Bihar',
          'pincode': '800001',
          'grossAmount': 499,
          'netAmount': 499,
          'paymentStatus': 'CONFIRMED',
          'qrCodeToken': 'token-xyz-123',
          'waiverAgreed': true,
          'createdAt': '2026-11-18T10:00:00Z',
        });
        final ops = RunnerCategoryOps.fromRegistration(reg);
        final bytes = await BibPdfGenerator.buildPdfBytes(reg, ops);
        expect(bytes.length, greaterThan(500));
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      },
    );

    test('RaceCategory parses terrain/perks/window and Community models deserialize cleanly', () {
      final cat = RaceCategory.fromJson({
        'id': 'cat-10k',
        'distance': '10 KM',
        'title': 'Hill Challenge',
        'fee': 999,
        'minAge': 15,
        'terrain': 'Rolling Hills & Stupa Loop',
        'perks': ['RFID Chip', 'Finisher Medal', 'Hot Breakfast'],
        'registrationState': 'CLOSED',
        'spotsLeft': 0,
      });
      expect(cat.terrain, 'Rolling Hills & Stupa Loop');
      expect(cat.perks, ['RFID Chip', 'Finisher Medal', 'Hot Breakfast']);
      expect(cat.isClosed, true);
      expect(cat.isSoldOut, true);

      final comm = ClubCommunity.fromJson({
        'id': 'comm-1',
        'name': 'Rajgir Road Runners',
        'description': 'Sunday long runs',
        'city': 'Patna',
        'focus': 'Half Marathon',
        'clubName': 'Patna Striders',
        'memberCount': 14,
        'myStatus': 'MEMBER',
        'channelId': 'ch-1',
      });
      expect(comm.isMember, true);
      expect(comm.isOwner, false);
      expect(comm.channelId, 'ch-1');

      final msg = ChatMessage.fromJson({
        'id': 'm-1',
        'channelId': 'ch-1',
        'body': 'See you at 5 AM!',
        'deleted': false,
        'createdAt': '2026-12-10T05:00:00Z',
        'sender': {'id': 'u-1', 'name': 'Sam Runner', 'staff': false},
      });
      expect(msg.senderName, 'Sam Runner');
      expect(msg.body, 'See you at 5 AM!');
    });
  });
}
