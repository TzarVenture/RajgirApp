import 'package:flutter_test/flutter_test.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/screens/group_partner/group_partner_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/group_partner/tourism_partner_section.dart';
import 'package:rajgir_marathon/screens/tourism/tourism_marketplace_screen.dart';
import 'package:rajgir_marathon/screens/tourism/tourism_package_screen.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

void main() {
  setUpAll(setUpApp);

  testFits(
    'Stays and tours',
    () => const TourismMarketplaceScreen(),
    shows: 'Deluxe room',
  );
  testFits(
    'My bookings',
    () => const TourismMarketplaceScreen(initialTab: 1),
    shows: 'Nalanda ruins walk',
  );
  testFits(
    'Package',
    () => TourismPackageScreen(package: {...tourismPackage}),
    shows: 'Deluxe room',
  );
  testFits(
    'Book a package',
    () => TourismBookingScreen(
      package: {...tourismPackage},
      runnerDiscount: true,
    ),
  );
  testFits(
    'Package form',
    () => TourismPackageForm(package: {...tourismPackage}),
    role: ApiRole.TOURISM_PARTNER,
  );

  const dashboards = {
    ApiRole.TEAM_CAPTAIN: null,
    ApiRole.CORPORATE_MANAGER: null,
    ApiRole.SCHOOL_COORDINATOR: null,
    ApiRole.SPONSOR: null,
    ApiRole.VENDOR: null,
    ApiRole.TOURISM_PARTNER: null,
  };
  for (final role in dashboards.keys) {
    testFits(
      '${role.name} dashboard',
      () => const GroupPartnerDashboardScreen(),
      role: role,
      shows: 'Contact: Venkata',
    );
  }
}
