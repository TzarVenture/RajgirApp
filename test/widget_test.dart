import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajgir_marathon/models/runner_model.dart';
import 'package:rajgir_marathon/models/user_model.dart';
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
}
