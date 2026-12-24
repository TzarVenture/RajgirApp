import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/screens/auth/forgot_password_screen.dart';
import 'package:rajgir_marathon/screens/auth/login_screen.dart';
import 'package:rajgir_marathon/screens/auth/role_chooser_screen.dart';
import 'package:rajgir_marathon/screens/auth/signup_screen.dart';
import 'package:rajgir_marathon/screens/group_partner/group_partner_registration_screen.dart';
import 'package:rajgir_marathon/screens/influencer/influencer_registration_screen.dart';
import 'package:rajgir_marathon/screens/main_shell.dart';
import 'package:rajgir_marathon/screens/media/media_screen.dart';
import 'package:rajgir_marathon/screens/races/races_screen.dart';
import 'package:rajgir_marathon/screens/results/results_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_registration_wizard.dart';
import 'package:rajgir_marathon/screens/training/training_screen.dart';
import 'package:rajgir_marathon/screens/volunteer/volunteer_registration_screen.dart';

import 'support/harness.dart';

void main() {
  setUpAll(setUpApp);
  tearDownAll(() => printOnFailure('No fixture for: $unanswered'));

  testFits('Log in', () => const LoginScreen(), signedIn: false);
  testFits('Sign up', () => const SignupScreen(), signedIn: false);
  testFits(
    'Reset password',
    () => const ForgotPasswordScreen(),
    signedIn: false,
  );
  testFits(
    'Home for a new person',
    () => const RacesScreen(),
    shows: 'Where every step',
  );
  testFits(
    'Home for a runner',
    () => const RacesScreen(),
    role: ApiRole.RUNNER,
    shows: 'Open my dashboard',
  );
  testFits('Main tabs', () => const MainShellScreen(), role: ApiRole.RUNNER);
  testFits('Choose a role', () => const RoleChooserScreen());
  for (final later in [false, true]) {
    Future<void> next(WidgetTester tester) => tester.tap(find.text('Continue'));
    testFits(
      later ? 'Runner sign-up, race later' : 'Runner sign-up',
      () => RunnerRegistrationWizard(initialPickLater: later),
      steps: [
        next,
        (tester) async {
          fill(tester, 'Date of birth', '1990-05-14');
          await next(tester);
          await tester.pump();
          // Never chosen for the runner.
          expect(find.text('Choose your blood group.'), findsOneWidget);
          final blood = find.widgetWithText(ChoiceChip, 'B+');
          await tester.ensureVisible(blood);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.tap(blood);
          await tester.pump();
          return next(tester);
        },
        (tester) {
          fill(tester, 'Emergency contact name', 'Lakshmi Rajuvaripeta');
          fill(tester, 'Emergency mobile', '9123456789');
          return next(tester);
        },
        (tester) {
          fill(tester, 'City', 'Thiruvananthapuram');
          fill(tester, 'Pincode', '800001');
          return next(tester);
        },
      ],
      shows: 'Participant declaration',
    );
  }
  testFits('Volunteer sign-up', () => const VolunteerRegistrationScreen());
  testFits('Creator sign-up', () => const InfluencerRegistrationScreen());
  testFits('Group sign-up', () => const GroupPartnerRegistrationScreen());
  testFits('Training', () => const TrainingScreen(), role: ApiRole.RUNNER);
  testFits('Results', () => const ResultsScreen());
  testFits(
    'Media',
    () => const MediaScreen(),
    tabs: ['Videos', 'Press'],
    shows: 'Registrations open',
  );
}
