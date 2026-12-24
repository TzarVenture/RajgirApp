// GENERATED from the website's frontend/src/lib/navigation/journeys.ts and audiences.ts.
import 'user_model.dart';

/// What must be true of the account for a step to count as done.
enum StepDone { account, registered, approved }

class JourneyStep {
  final String title, description, href;

  /// Not available yet, on the website either.
  final bool planned;
  final StepDone? doneWhen;
  const JourneyStep(
    this.title,
    this.description,
    this.href, {
    this.planned = false,
    this.doneWhen,
  });
}

/// The way from first visit to the finished event for one kind of visitor.
class Journey {
  final String id, title, tagline, group, startLabel, headline, summary;
  final ApiRole? role;
  final List<JourneyStep> steps;
  const Journey({
    required this.id,
    required this.title,
    required this.tagline,
    required this.group,
    required this.startLabel,
    required this.headline,
    required this.summary,
    required this.steps,
    this.role,
  });

  /// How many steps, counted from the first, the account has behind it.
  int doneSteps(ApiUser? user) {
    final mine = user != null && role != null && user.role == role;
    bool done(StepDone? c) => switch (c) {
      StepDone.account => user != null,
      StepDone.registered =>
        mine && user.status != AccountStatus.PENDING_ONBOARDING,
      StepDone.approved => mine && user.status == AccountStatus.ACTIVE,
      null => false,
    };
    return steps.takeWhile((s) => done(s.doneWhen)).length;
  }
}

const kJourneys = <Journey>[
  Journey(
    id: 'runner',
    title: 'Runner',
    tagline: 'Run the 42.2K, 21.1K, 10K, 5K or Kids Run.',
    group: 'Take part',
    startLabel: 'Register to run',
    headline: 'From first look to finisher certificate',
    summary: 'Pick a distance, register, pay, get your digital bib, collect your kit, run, then download your result and certificate.',
    role: ApiRole.RUNNER,
    steps: [
      JourneyStep(
        'Discover the race',
        'See the five distances, fees, age limits and the heritage course.',
        '/#categories',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Create your account',
        'Sign up with email and verify it. One account, one role.',
        '/signup',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Register & choose your race',
        'Category, T-shirt size, add-ons (hoodie, shuttle, pasta dinner) and coupon code.',
        '/register/runner',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Medical & emergency details',
        'Blood group, medical notes and emergency contact for race-day safety.',
        '/dashboard/runner/medical',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Pay securely',
        'UPI, cards and net banking with a GST receipt.',
        '/register/runner',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Get your digital bib & QR pass',
        'Bib number and QR code for kit collection and check-in.',
        '/dashboard/runner/bib',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Collect your race kit',
        'Show your QR at the expo kit-collection counter (slot booking planned).',
        '/race-day/kit-collection',
        planned: true,
      ),
      JourneyStep(
        'Race day',
        'Start waves, route, aid stations, weather and what to carry.',
        '/race-day',
        planned: true,
      ),
      JourneyStep(
        'Results & certificate',
        'Live timing, splits, leaderboards, photos and your finisher certificate.',
        '/results',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'volunteer',
    title: 'Volunteer',
    tagline: 'Join the race-day crew.',
    group: 'Take part',
    startLabel: 'Apply to volunteer',
    headline: 'From application to volunteer certificate',
    summary: 'Apply, get approved, train on the field SOPs, check in for your shift and log incidents on race day.',
    role: ApiRole.VOLUNTEER,
    steps: [
      JourneyStep(
        'See the roles',
        'Hydration, marshalling, medical support, logistics and more.',
        '/volunteer/roles',
        planned: true,
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Create your account',
        'Sign up with email and verify it.',
        '/signup',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Apply to volunteer',
        'Tell us your availability, skills and T-shirt size.',
        '/register/volunteer',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Wait for approval',
        'Organizers review applications and assign your station.',
        '/dashboard/volunteer/application',
        doneWhen: StepDone.approved,
      ),
      JourneyStep(
        'Train with the field SOPs',
        'Read the field manual and complete the briefing.',
        '/dashboard/volunteer/sop',
      ),
      JourneyStep(
        'Shift check-in & checklist',
        'Check in with your badge, follow the station checklist.',
        '/dashboard/volunteer/shift',
      ),
      JourneyStep(
        'Incident desk & SOS',
        'Log incidents and raise emergency alerts from your station.',
        '/dashboard/volunteer/incidents',
      ),
      JourneyStep(
        'Volunteer certificate',
        'Certificate after verified attendance hours.',
        '/dashboard/volunteer/certificates',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'influencer',
    title: 'Influencer / Creator',
    tagline: 'Cover and promote the race with campaigns.',
    group: 'Take part',
    startLabel: 'Apply as a creator',
    headline: 'From application to performance report',
    summary: 'Apply as a creator, get your media pass and brand kit, deliver content and track performance.',
    role: ApiRole.INFLUENCER,
    steps: [
      JourneyStep(
        'Download media assets',
        'Logos, photos and brand guidelines.',
        '/media/downloads',
        planned: true,
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Create your account',
        'Sign up with email and verify it.',
        '/signup',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Apply as a creator',
        'Share your channels, audience and ideas.',
        '/register/influencer',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Approval',
        'Organizers review the application.',
        '/dashboard/influencer/application',
        doneWhen: StepDone.approved,
      ),
      JourneyStep(
        'Media accreditation pass',
        'QR pass for expo and race-day media zones.',
        '/dashboard/influencer/pass',
      ),
      JourneyStep(
        'Brand kit & promo code',
        'Assets and your referral code for followers.',
        '/dashboard/influencer/brand-kit',
      ),
      JourneyStep(
        'Deliver campaign content',
        'Submit posts and reels against the deliverables list.',
        '/dashboard/influencer/deliverables',
      ),
      JourneyStep(
        'Performance & payments',
        'Clicks, signups, reports and payouts.',
        '/dashboard/influencer/reports',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'team',
    title: 'Team / Running Club',
    tagline: 'Register your club or group together.',
    group: 'Organisations',
    startLabel: 'Register a team',
    headline: 'From team sign-up to team leaderboard',
    summary: 'Captains register the club, add members, pay once and follow the team on race day.',
    role: ApiRole.TEAM_CAPTAIN,
    steps: [
      JourneyStep(
        'Explore clubs & challenges',
        'See what other clubs are doing.',
        '/community',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Create the captain account',
        'Sign up with email and verify it.',
        '/signup',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Register your team',
        'Team name, size and captain details.',
        '/register/team',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Add members to the squad roster',
        'Add runners one by one or upload the whole squad.',
        '/dashboard/team/roster',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Group registration & payment',
        'Register all members together and pay once.',
        '/dashboard/team/roster',
      ),
      JourneyStep(
        'Bibs & kits for members',
        'Every member gets a bib and QR pass.',
        '/dashboard/team',
      ),
      JourneyStep(
        'Race day',
        'Start waves, route and meeting point.',
        '/race-day',
        planned: true,
      ),
      JourneyStep(
        'Team leaderboard',
        'Team and member rankings.',
        '/results/leaderboards',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'corporate',
    title: 'Company',
    tagline: 'Register employees in bulk with GST invoicing and CSR.',
    group: 'Organisations',
    startLabel: 'Register a company',
    headline: 'From company sign-up to CSR report',
    summary: 'HR registers the company, uploads employees, pays with GST invoice and receives participation and CSR reports.',
    role: ApiRole.CORPORATE_MANAGER,
    steps: [
      JourneyStep(
        'Explore corporate options',
        'Packages, GST invoicing, CSR and employee challenges.',
        '/register/corporate',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Create the HR account',
        'Sign up with email and verify it.',
        '/signup',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Register your company',
        'Company, GSTIN and contact person.',
        '/register/corporate',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Approval',
        'Organizers verify the company.',
        '/dashboard',
        doneWhen: StepDone.approved,
      ),
      JourneyStep(
        'Upload employees',
        'Add employees or upload a CSV roster.',
        '/dashboard/corporate/roster',
      ),
      JourneyStep(
        'Bulk registration & GST invoice',
        'One order, one invoice, employee annexure.',
        '/dashboard/corporate/billing',
      ),
      JourneyStep(
        'Race day',
        'Employees run with bibs and QR passes.',
        '/race-day',
        planned: true,
      ),
      JourneyStep(
        'Reports, certificates & CSR',
        'Participation reports and employee certificates.',
        '/dashboard/corporate',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'school',
    title: 'School / College',
    tagline: 'Register a student contingent with teacher oversight.',
    group: 'Organisations',
    startLabel: 'Register a school',
    headline: 'From school sign-up to student certificates',
    summary: 'Coordinators register the school, upload students with guardian consent, and teachers track the contingent.',
    role: ApiRole.SCHOOL_COORDINATOR,
    steps: [
      JourneyStep(
        'Explore school participation',
        'Categories for students and Kids Run.',
        '/register/school',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Create the coordinator account',
        'Sign up with email and verify it.',
        '/signup',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Register your school',
        'Institution and coordinator details.',
        '/register/school',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Approval',
        'Organizers verify the institution.',
        '/dashboard',
        doneWhen: StepDone.approved,
      ),
      JourneyStep(
        'Upload students & consent',
        'Student roster with guardian consent.',
        '/dashboard/school/roster',
      ),
      JourneyStep(
        'Consent & compliance check',
        'Track consent, age eligibility and payment status.',
        '/dashboard/school/compliance',
      ),
      JourneyStep(
        'Race day',
        'Kids Run and 5K with teacher supervision.',
        '/race-day',
        planned: true,
      ),
      JourneyStep(
        'Certificates & reports',
        'Student certificates and school report.',
        '/dashboard/school',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'sponsor',
    title: 'Sponsor',
    tagline: 'Partner with the marathon and measure brand visibility.',
    group: 'Partners',
    startLabel: 'Become a sponsor',
    headline: 'From enquiry to brand visibility report',
    summary: 'Explore packages, request a proposal, register, pay, activate on site and review visibility reports.',
    role: ApiRole.SPONSOR,
    steps: [
      JourneyStep(
        'Explore sponsorship',
        'Who sponsors the marathon and what they get.',
        '/sponsors',
        planned: true,
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Choose a package',
        'Title, hydration, recovery, apparel and more.',
        '/sponsors/packages',
        planned: true,
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Request a proposal',
        'Tell us your goals and budget.',
        '/sponsors/proposal',
        planned: true,
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Register as a sponsor',
        'Brand and contact details.',
        '/register/sponsor',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Approval',
        'Organizers review and confirm.',
        '/dashboard',
        doneWhen: StepDone.approved,
      ),
      JourneyStep(
        'Contract & payment',
        'Invoice and payment.',
        '/dashboard/sponsor',
        planned: true,
      ),
      JourneyStep(
        'Offers & giveaways',
        'Submit offers and runner giveaways for approval, and see your proposal.',
        '/dashboard/sponsor/deliverables',
      ),
      JourneyStep(
        'Visibility & analytics reports',
        'Impressions, leads and post-event report.',
        '/dashboard/sponsor',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'vendor',
    title: 'Expo / Food Vendor',
    tagline: 'Book a stall and sell at the expo.',
    group: 'Partners',
    startLabel: 'Book a stall',
    headline: 'From stall booking to settlement',
    summary: 'Register, get verified, book a stall, prepare inventory and track sales during the expo.',
    role: ApiRole.VENDOR,
    steps: [
      JourneyStep(
        'Explore the expo',
        'Vendor directory, schedule and venue map.',
        '/expo',
        planned: true,
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Register as a vendor',
        'Business, licences and stall type.',
        '/register/vendor',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Verification & compliance',
        'FSSAI/GST/PAN document review.',
        '/dashboard/vendor/stall',
        doneWhen: StepDone.approved,
      ),
      JourneyStep(
        'Your stall',
        'Booth details, setup and compliance.',
        '/dashboard/vendor/stall',
      ),
      JourneyStep(
        'Business profile & setup',
        'Stock list and move-in day.',
        '/dashboard/vendor/profile',
      ),
      JourneyStep(
        'Expo days: orders & sales',
        'Orders from runners and daily sales.',
        '/dashboard/vendor',
        planned: true,
      ),
      JourneyStep(
        'Invoices & settlement',
        'Invoices and settlement.',
        '/dashboard/vendor',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'tourism',
    title: 'Hotel & Tourism Partner',
    tagline: 'List hotels, transport and guides for visiting runners.',
    group: 'Partners',
    startLabel: 'Become a partner',
    headline: 'From partner sign-up to booking payouts',
    summary: 'Register hotels, transport or guides, list rates for race weekend and receive bookings from runners.',
    role: ApiRole.TOURISM_PARTNER,
    steps: [
      JourneyStep(
        'Explore the tourism guide',
        'How runners find stays, travel and activities.',
        '/tourism',
        doneWhen: StepDone.account,
      ),
      JourneyStep(
        'Register as a partner',
        'Business and service details.',
        '/register/tourism',
        doneWhen: StepDone.registered,
      ),
      JourneyStep(
        'Approval',
        'Organizers review the partner.',
        '/dashboard',
        doneWhen: StepDone.approved,
      ),
      JourneyStep(
        'Publish packages & runner offers',
        'Rooms, stay packages, transfers and tours, with runner discounts. Reviewed by the organisers.',
        '/dashboard/tourism/packages',
      ),
      JourneyStep(
        'Partner profile & rates',
        'Race-weekend rates and contact details.',
        '/dashboard/tourism/profile',
      ),
      JourneyStep(
        'Receive bookings',
        'Accept or decline requests from the tourism page; guests pay online to confirm.',
        '/dashboard/tourism/bookings',
      ),
      JourneyStep(
        'Payouts & invoices',
        'Settlements from bookings.',
        '/dashboard/tourism',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'media',
    title: 'Media & Press',
    tagline: 'Get accredited, download the press kit and cover race day.',
    group: 'Follow & visit',
    startLabel: 'Apply for accreditation',
    headline: 'From accreditation to live coverage',
    summary: 'Apply for press accreditation, use the press kit and cover the race with live stream, photos and releases.',
    steps: [
      JourneyStep(
        'Apply for accreditation',
        'Outlet, role and equipment.',
        '/media/register',
        planned: true,
      ),
      JourneyStep(
        'Press kit & downloads',
        'Logos, fact sheets and photos.',
        '/media/downloads',
        planned: true,
      ),
      JourneyStep(
        'Press releases',
        'Official announcements.',
        '/media/press-releases',
        planned: true,
      ),
      JourneyStep(
        'Race-day press pass',
        'QR pass for media zones.',
        '/race-day',
        planned: true,
      ),
      JourneyStep(
        'Live stream & photos',
        'Live streaming and official photo/video library.',
        '/media/live-stream',
        planned: true,
      ),
    ],
  ),
  Journey(
    id: 'visitor',
    title: 'Visitor / Supporter',
    tagline: 'Explore Rajgir, plan your trip and follow the race live.',
    group: 'Follow & visit',
    startLabel: 'Plan your visit',
    headline: 'Explore, plan your trip and follow the race',
    summary: 'No account needed: discover the event, plan your Rajgir visit, find a vantage point and follow results live.',
    steps: [
      JourneyStep(
        'Explore the event',
        'What the Rajgir Marathon is and why Rajgir.',
        '/about',
        planned: true,
      ),
      JourneyStep(
        'Plan your trip',
        'Getting to Rajgir, temples, food and adventure.',
        '/tourism',
      ),
      JourneyStep(
        'Where to stay',
        'Hotels and race-weekend packages.',
        '/tourism#hotels',
      ),
      JourneyStep(
        'Spectator guide',
        'Best viewing points, parking and road closures.',
        '/race-day/spectators',
        planned: true,
      ),
      JourneyStep(
        'Follow runners live',
        'Live timing by bib number.',
        '/results/live',
        planned: true,
      ),
      JourneyStep(
        'Celebrate results',
        'Leaderboards, photos and videos.',
        '/results',
        planned: true,
      ),
    ],
  ),
];
