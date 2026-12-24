import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajgir_marathon/models/community_model.dart';
import 'package:rajgir_marathon/models/runner_model.dart';
import 'package:rajgir_marathon/models/user_model.dart';
import 'package:rajgir_marathon/screens/chat/chat_channel_screen.dart';
import 'package:rajgir_marathon/screens/chat/chat_hub_screen.dart';
import 'package:rajgir_marathon/screens/communities/communities_screen.dart';
import 'package:rajgir_marathon/screens/communities/community_detail_screen.dart';
import 'package:rajgir_marathon/screens/communities/community_forms.dart';
import 'package:rajgir_marathon/screens/group_partner/bulk_runner_upload_sheet.dart';
import 'package:rajgir_marathon/screens/influencer/influencer_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/profile/profile_hub_screen.dart';
import 'package:rajgir_marathon/screens/runner/digital_bib_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_choose_race_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_dashboard_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_invoice_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_medical_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_payment_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_profile_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_splits_screen.dart';
import 'package:rajgir_marathon/screens/runner/runner_training_screen.dart';
import 'package:rajgir_marathon/screens/support/support_tickets_screen.dart';
import 'package:rajgir_marathon/screens/volunteer/report_incident_screen.dart';
import 'package:rajgir_marathon/screens/volunteer/volunteer_dashboard_screen.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

void main() {
  setUpAll(setUpApp);
  final reg = RunnerRegistration.fromJson(registration);
  final club = ClubCommunity.fromJson(community);
  final channel = ChatChannel.fromJson(
    ((fixtures['chat/channels'] as Map)['channels'] as List).first
        as Map<String, dynamic>,
  );
  const runner = ApiRole.RUNNER;

  testFits(
    'Runner dashboard',
    () => const RunnerDashboardScreen(),
    role: runner,
    shows: 'F-0123',
  );
  testFits('Bib', () => DigitalBibScreen(registration: reg), role: runner);
  testFits(
    'Payment',
    () => RunnerPaymentScreen(registration: reg),
    role: runner,
  );
  testFits(
    'Runner profile',
    () => RunnerProfileScreen(registration: reg),
    role: runner,
  );
  testFits(
    'Medical',
    () => RunnerMedicalScreen(registration: reg),
    role: runner,
  );
  testFits('Splits', () => RunnerSplitsScreen(registration: reg), role: runner);
  testFits(
    'Invoice',
    () => RunnerInvoiceScreen(registration: reg),
    role: runner,
  );
  testFits(
    'Runner training',
    () => RunnerTrainingScreen(registration: reg),
    role: runner,
  );
  testFits(
    'Creator application',
    () => const InfluencerApplicationScreen(),
    role: ApiRole.INFLUENCER,
  );
  testFits(
    'Press desk',
    () => const InfluencerPrDeskScreen(),
    role: ApiRole.INFLUENCER,
  );
  testFits(
    'Upload runners',
    () => const Material(
      child: BulkRunnerUploadSheet(
        memberLabel: 'Employee / student number',
        defaultRelation: 'Colleague / Family',
        defaultCity: 'Thiruvananthapuram',
      ),
    ),
    role: ApiRole.CORPORATE_MANAGER,
  );
  testFits('Choose race', () => const RunnerChooseRaceScreen(), role: runner);
  testFits('Profile', () => const ProfileHubScreen(), role: runner);
  testFits(
    'Support',
    () => const SupportTicketsScreen(userRole: runner),
    role: runner,
    tabs: ['Raise a Ticket', 'My Tickets (1)'],
  );
  testFits(
    'Chats',
    () => const ChatHubScreen(),
    role: runner,
    shows: 'Thiruvananthapuram',
  );
  testFits(
    'Conversation',
    () => ChatChannelScreen(channel: channel),
    role: runner,
    shows: 'See you at the start line',
  );
  testFits(
    'Communities',
    () => const CommunitiesScreen(),
    role: ApiRole.TEAM_CAPTAIN,
    shows: 'Thiruvananthapuram',
  );
  testFits(
    'Community',
    () => CommunityDetailScreen(community: club),
    role: ApiRole.TEAM_CAPTAIN,
  );
  testFits(
    'New community',
    () => const CommunityFormScreen(),
    role: ApiRole.TEAM_CAPTAIN,
  );
  testFits(
    'Volunteer dashboard',
    () => const VolunteerDashboardScreen(),
    role: ApiRole.VOLUNTEER,
    shows: 'Vegetarian',
    tabs: [
      'Shift',
      'Badge',
      'Checklist',
      'Incidents',
      'Manual',
      'Application',
      'Profile',
    ],
  );
  testFits(
    'Report an incident',
    () => const ReportIncidentScreen(),
    role: ApiRole.VOLUNTEER,
  );
  for (var tab = 0; tab < 4; tab++) {
    testFits(
      'Creator dashboard tab $tab',
      () => InfluencerDashboardScreen(initialTab: tab),
      role: ApiRole.INFLUENCER,
      shows: const [
        'Running and heritage travel',
        'Venkatanarasimha',
        'Course Preview Reel',
        'referral promo code',
      ][tab],
    );
  }
}
