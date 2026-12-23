// GENERATED from frontend/src/lib/supportData.ts and portalSupportConfig.ts. Do not edit by hand.

class SupportOpt {
  final String id;
  final String label;
  const SupportOpt(this.id, this.label);
}

class SupportFaqItem {
  final String category;
  final String categoryLabel;
  final String question;
  final String answer;
  const SupportFaqItem(
    this.category,
    this.categoryLabel,
    this.question,
    this.answer,
  );
}

class SupportDesk {
  final String badge, title, subtitle, deskEmail, deskPhone, slaNote;
  final List<SupportOpt> topics, categories;
  final List<SupportFaqItem> faqs;
  const SupportDesk({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.deskEmail,
    required this.deskPhone,
    required this.slaNote,
    required this.topics,
    required this.categories,
    required this.faqs,
  });
}

/// Keyed by backend role name (RUNNER, VOLUNTEER, TEAM_CAPTAIN, ...).
const Map<String, SupportDesk> kSupportDesks = {
  'RUNNER': SupportDesk(
    badge: 'Priority Participant Desk',
    title: 'Runner Support & Race Helpdesk',
    subtitle: 'Dedicated participant support desk. Instant answers, direct ticket routing to race directors, and emergency helplines.',
    deskEmail: 'rajgirmarathon@gmail.com',
    deskPhone: '+91 94310 12345 / +91 94310 67890',
    slaNote: 'Standard helpdesk reply within 24 hours',
    topics: [
      SupportOpt('BIB_EXPO', 'Bib & Kit Pickup at Expo'),
      SupportOpt('CATEGORY_CHANGE', 'Category Upgrade / Transfer'),
      SupportOpt('MEDICAL_UPDATE', 'Medical & Emergency Details'),
      SupportOpt('BILLING_GST', 'Billing, Receipt & GST Invoice'),
      SupportOpt('RACE_DAY_LOGISTICS', 'Race Morning, Corrals & Bag Drop'),
      SupportOpt('OTHER', 'Other General Enquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Questions'),
      SupportOpt('expo', 'Bib & Expo Kit'),
      SupportOpt('timing', 'RFID Timing'),
      SupportOpt('course', 'Course & Safety'),
      SupportOpt('category', 'Upgrades'),
      SupportOpt('billing', 'Billing & GST'),
      SupportOpt('logistics', 'Bag Drop & Corrals'),
    ],
    faqs: [
      SupportFaqItem(
        'expo',
        'Bib & Kit Pickup',
        'What documents do I need to collect my race bib and kit?',
        'To collect your kit at the Marathon Expo, bring your Digital Bib Pass with QR code (on your mobile device or printed) along with an original government-issued photo ID (Aadhaar, Passport, Voter ID, or Driving Licence).',
      ),
      SupportFaqItem(
        'expo',
        'Bib & Kit Pickup',
        'Can someone else collect my race kit on my behalf?',
        'Yes. An authorized representative may collect your kit provided they present: 1) A signed authorization letter from you, 2) A photocopy of your government photo ID, and 3) Their own original government photo ID.',
      ),
      SupportFaqItem(
        'expo',
        'Bib & Kit Pickup',
        'Can I collect my bib and kit on race morning?',
        'Strictly no. There is no bib or kit distribution on race morning under any circumstances. All kits must be collected during the Marathon Expo days at the designated expo venue.',
      ),
      SupportFaqItem(
        'timing',
        'Race Timing',
        'How does the RFID timing chip work?',
        'For timed distances (Full Marathon, Half Marathon, 10K), an RFID timing chip is affixed behind your bib. Do not fold, bend, or pierce the chip. Net timing starts when you cross the start mat and stops when you cross the finish line.',
      ),
      SupportFaqItem(
        'course',
        'Course & Safety',
        'Where are water, electrolyte and medical stations situated?',
        'Hydration and energy stations are positioned every 2.5 km along the course. FastAid medical booths with basic life support (BLS) and ambulances are stationed every 5 km and at the start/finish arena.',
      ),
      SupportFaqItem(
        'category',
        'Category & Transfers',
        'Can I upgrade or downgrade my race distance?',
        'Category changes are subject to slot availability. Submit a ticket under \'Category Upgrade / Transfer\' at least 14 days prior to expo opening. Fee differences apply for upgrades.',
      ),
      SupportFaqItem(
        'billing',
        'Billing & Invoices',
        'How do I get an official GST tax invoice for corporate reimbursement?',
        'Navigate to the \'Invoice & Certificate\' section in your runner dashboard to preview and click \'Print Invoice\' for an official GST-compliant breakdown including SAC codes and tax percentages.',
      ),
      SupportFaqItem(
        'logistics',
        'Race Morning Logistics',
        'Is there a baggage counter / bag drop available at the venue?',
        'Yes, a secure baggage counter is provided at the start arena. Affix your baggage baggage tag provided in your kit. Please avoid storing valuables, jewelry, or expensive electronics.',
      ),
    ],
  ),
  'VOLUNTEER': SupportDesk(
    badge: 'Crew Operations Desk',
    title: 'Volunteer Support & Field Helpdesk',
    subtitle: 'Dedicated operations support desk for volunteer crew. Fast answers, supervisor contacts, shift inquiries, and emergency escalation lines.',
    deskEmail: 'rajgirmarathon@gmail.com',
    deskPhone: '+91 94310 12345 / +91 94310 67890',
    slaNote: 'Standard helpdesk reply within 24 hours',
    topics: [
      SupportOpt('SHIFT_ALLOCATION', 'Shift Timing & Station Allocation'),
      SupportOpt('KIT_UNIFORM', 'Crew T-Shirt & Kit Collection'),
      SupportOpt('MEALS_TRANSPORT', 'Duty Meals & Transport Assistance'),
      SupportOpt(
        'CERTIFICATE_ATTENDANCE',
        'Certificate & Service Hours Verification',
      ),
      SupportOpt('INCIDENT_ESCALATION', 'Incident Desk & Field Coordination'),
      SupportOpt('OTHER', 'Other Crew Inquiries'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('shift', 'Shifts & Reporting'),
      SupportOpt('kit', 'Badge & Uniform'),
      SupportOpt('meals', 'Meals & Transport'),
      SupportOpt('safety', 'Safety & First Aid'),
      SupportOpt('cert', 'Certificate & Hours'),
    ],
    faqs: [
      SupportFaqItem(
        'shift',
        'Shifts & Reporting',
        'When and where should I report for my volunteer shift?',
        'Report to your assigned station (or the Volunteer Central Desk at the Rajgir International Convention Centre) 45 minutes prior to your shift start time. Your Sector Supervisor will conduct attendance muster, distribute radios, and hand over your station deployment pack.',
      ),
      SupportFaqItem(
        'kit',
        'Badge & Uniform',
        'When and where do I collect my crew accreditation badge and volunteer kit?',
        'All volunteer crew passes, official event T-shirts, reflective high-visibility vests, and ID lanyards are issued during the mandatory Volunteer Briefing session at RICC. Carry a government photo ID and your digital volunteer pass on your phone.',
      ),
      SupportFaqItem(
        'shift',
        'Shifts & Reporting',
        'How do I check in and check out of my volunteer shift?',
        'Open your volunteer dashboard on your phone and go to \'Duty & Shift Control\'. Tap \'Check In for Shift\' when you reach your station. When your relief crew arrives and your shift concludes, tap \'Check Out\' to record your verified service hours.',
      ),
      SupportFaqItem(
        'meals',
        'Meals & Transport',
        'Are meals, drinking water, and transport provided during duty?',
        'Yes. Packed breakfast/meal packets and continuous hydration supplies are delivered directly to every course and stadium station. Official crew shuttle buses depart starting from 04:00 AM on race day from Rajgir Railway Station and Central Bus Stand.',
      ),
      SupportFaqItem(
        'safety',
        'Safety & First Aid',
        'What is the emergency protocol if a runner collapses or needs urgent medical attention?',
        'Stay calm and immediately contact the Medical SOS line (+91 94310 99999) or signal the nearest FastAid mobile motorcycle marshal. Protect the runner from course traffic, do not attempt to move someone with suspected spinal injury, and log the dispatch under the \'Incident Desk\' tab.',
      ),
      SupportFaqItem(
        'cert',
        'Certificate & Hours',
        'How and when do I download my official Certificate of Appreciation?',
        'Your Certificate of Appreciation with recorded service hours is automatically generated and downloadable under the \'Accreditation Pass\' section once race day operations conclude and your shift checkout is verified by the coordinator.',
      ),
      SupportFaqItem(
        'shift',
        'Shifts & Reporting',
        'Can I request a change in my assigned duty station or role?',
        'Station deployments are engineered around runner safety and medical coverage. If you have mobility limitations or urgent family constraints, please submit a ticket under \'Shift Timing & Station Allocation\' at least 5 days prior to race day.',
      ),
      SupportFaqItem(
        'safety',
        'Safety & First Aid',
        'Who is my direct point of contact on race day?',
        'Your assigned Sector Supervisor\'s name and mobile number are displayed on your \'Duty & Shift Control\' dashboard and digital crew pass. In case of lost contact, the Central Race Control desk can be reached at +91 94310 12345.',
      ),
    ],
  ),
  'INFLUENCER': SupportDesk(
    badge: 'PR & Media Liaison',
    title: 'PR & Media Creator Helpdesk',
    subtitle: 'Dedicated liaison desk for press inquiries, drone permits, filming zone passes, elite runner interview requests, and deliverables support.',
    deskEmail: 'rajgirmarathon@gmail.com',
    deskPhone: '+91 94310 12345 / +91 94310 67890',
    slaNote: 'Standard helpdesk reply within 24 hours',
    topics: [
      SupportOpt('PRESS_PASS', 'Media Pass & VIP Zone Clearance'),
      SupportOpt('DRONE_EQUIPMENT', 'Drone & Camera Equipment Clearance'),
      SupportOpt('DELIVERABLES_CONTENT', 'Campaign Deliverables & Clearance'),
      SupportOpt('PROMO_AFFILIATE', 'Custom Creator Promo Code'),
      SupportOpt('ATHLETE_INTERVIEWS', 'Elite Runner / VIP Interview Request'),
      SupportOpt('OTHER', 'Other PR & Media Inquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('pass', 'Media Pass & Access'),
      SupportOpt('deliverables', 'Deliverables & Clearance'),
      SupportOpt('promo', 'Promo Codes & Tracking'),
      SupportOpt('equipment', 'Drones & Camera Gear'),
      SupportOpt('interviews', 'Interviews & Press Conf'),
    ],
    faqs: [
      SupportFaqItem(
        'pass',
        'Media Pass & Access',
        'When and where do I collect my official Media Accreditation Pass?',
        'Official Media Passes, VIP lanyards, and creator welcome kits can be collected from the Press Registration Desk at the Rajgir International Convention Centre (RICC) during the Marathon Expo (Friday & Saturday, 10:00 AM – 06:00 PM). Please present your digital creator pass QR code and valid photo ID.',
      ),
      SupportFaqItem(
        'pass',
        'Media Pass & Access',
        'What filming zones am I authorized to access on race morning?',
        'Accredited creators have access to: 1) Media Lounge at Start/Finish Arena, 2) Elevated Finish Line Photo Gantry, 3) Mixed Media Zone for runner interviews, and 4) Dedicated press trucks along the course route (first-come reservation basis).',
      ),
      SupportFaqItem(
        'equipment',
        'Drones & Camera Gear',
        'Can I fly a drone or use heavy cinema camera rigs along the course?',
        'Drone flights require prior DGCA clearance and local administration permits. If you intend to operate a drone, submit a ticket under \'Drone & Camera Equipment Clearance\' at least 10 days before race day with your UIN and remote pilot certificate.',
      ),
      SupportFaqItem(
        'promo',
        'Promo Codes & Tracking',
        'How does my creator promo code work and how do I track usage?',
        'Your exclusive code gives your followers 10% off registration fees across all timed categories. Live registration usage and referral milestones can be monitored directly in the \'Brand Kit & Promo Code\' section of your creator dashboard.',
      ),
      SupportFaqItem(
        'deliverables',
        'Deliverables & Clearance',
        'What are the mandatory hashtags and account tags for race coverage?',
        'All sponsored posts and reels must include: #RajgirMarathon2027 #RunThroughHistory #ExploreBihar and tag official handles @rajgirmarathon and @bihartourism. Paid partnership labels must be enabled on Instagram and YouTube as per standard ASA/ASCI guidelines.',
      ),
      SupportFaqItem(
        'deliverables',
        'Deliverables & Clearance',
        'How do I submit my published content links for campaign clearance?',
        'Navigate to the \'Campaign Deliverables\' tab on your dashboard. Click \'Submit Post Link\' next to the corresponding milestone (Course Preview, Unboxing, Race Day Story, or Recap) and paste your public video URL for immediate PR verification.',
      ),
      SupportFaqItem(
        'interviews',
        'Interviews & Press Conf',
        'Can I schedule exclusive 1-on-1 interviews with elite international athletes?',
        'Yes. A limited number of 10-minute media slots are scheduled post-race at the RICC Press Room. Submit an interview request via the PR helpdesk with your channel reach and question themes by race week Wednesday.',
      ),
      SupportFaqItem(
        'pass',
        'Media Pass & Access',
        'What amenities are provided in the Race Day Media Lounge?',
        'The Creator & Media Lounge features high-speed Wi-Fi, camera charging stations, lockable gear cubbies, hot coffee, refreshments, and direct live feed feeds from course timing checkpoints.',
      ),
    ],
  ),
  'TEAM_CAPTAIN': SupportDesk(
    badge: 'Team & Club Helpdesk',
    title: 'Team & Running Club Support',
    subtitle: 'Help with squad rosters, bulk CSV/Excel uploads, 50+ runner quota appeals, runner logins, and expo kit pickup.',
    deskEmail: 'teams@rajgirmarathon.com',
    deskPhone: '+91 6112 255 101',
    slaNote: 'Replies within 4 business hours',
    topics: [
      SupportOpt('ROSTER_UPLOAD', 'Squad Roster & Bulk Excel Upload'),
      SupportOpt('QUOTA_APPEAL', '50+ Runner Quota Appeal'),
      SupportOpt('RUNNER_LOGIN', 'Runner Login / Password Issue'),
      SupportOpt('KIT_PICKUP', 'Group Bib & Expo Kit Pickup'),
      SupportOpt('OTHER', 'Other Club Inquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('roster', 'Roster & Quotas'),
      SupportOpt('expo', 'Bibs & Expo'),
    ],
    faqs: [
      SupportFaqItem(
        'roster',
        'Roster & Quotas',
        'How do I add more than 50 runners to my running club?',
        'Open Squad Roster & Add Runners and click \'Appeal for 50+ Limit\'. Once Race Admin approves your requested quota, you can immediately add more runners.',
      ),
      SupportFaqItem(
        'roster',
        'Roster & Quotas',
        'How do club runners log into their own dashboard?',
        'Every runner added through your roster receives an individual login with the email and initial password you set (or auto-generated). Once they update their password, it stays private to them.',
      ),
      SupportFaqItem(
        'expo',
        'Bibs & Expo',
        'Can a team captain collect race kits on behalf of squad members?',
        'Yes, authorized team captains can coordinate bulk expo pickup at the Rajgir Convention Centre by presenting the roster sheet and government photo ID.',
      ),
    ],
  ),
  'CORPORATE_MANAGER': SupportDesk(
    badge: 'Corporate Helpdesk',
    title: 'Corporate Contingent Support',
    subtitle: 'Assistance with employee bulk onboarding, GST invoicing, 50+ quota appeals, and corporate wellness logistics.',
    deskEmail: 'corporate@rajgirmarathon.com',
    deskPhone: '+91 6112 255 102',
    slaNote: 'Priority corporate response within 3 hours',
    topics: [
      SupportOpt('ROSTER_UPLOAD', 'Employee Roster & CSV/Excel Upload'),
      SupportOpt('GST_BILLING', 'GST Invoice & Corporate Billing'),
      SupportOpt('QUOTA_APPEAL', '50+ Employee Quota Appeal'),
      SupportOpt('KIT_PICKUP', 'Corporate Expo Kit Collection'),
      SupportOpt('OTHER', 'Other Corporate Inquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('onboarding', 'Employee Onboarding'),
      SupportOpt('billing', 'GST & Billing'),
    ],
    faqs: [
      SupportFaqItem(
        'onboarding',
        'Employee Onboarding',
        'Can we auto-generate passwords for 50 employees during Excel import?',
        'Yes. Upload your Excel/CSV sheet in Employee Roster & Upload and click \'Auto-fill empty passwords\' before importing. Each employee can log in and reset their password afterwards.',
      ),
      SupportFaqItem(
        'billing',
        'GST & Billing',
        'How do we update our company GSTIN and billing contact?',
        'Go to GST & Billing or Company Profile & Settings in your sidebar to update your GSTIN, company address, and coordinator details.',
      ),
    ],
  ),
  'SCHOOL_COORDINATOR': SupportDesk(
    badge: 'School & College Helpdesk',
    title: 'School & College Coordinator Support',
    subtitle: 'Support for student roster uploads, parent/guardian consent rules, age eligibility, and 50+ contingent appeals.',
    deskEmail: 'schools@rajgirmarathon.com',
    deskPhone: '+91 6112 255 103',
    slaNote: 'Replies within 4 business hours',
    topics: [
      SupportOpt('STUDENT_UPLOAD', 'Student Roster & Excel Upload'),
      SupportOpt('CONSENT', 'Guardian Consent & Age Eligibility'),
      SupportOpt('QUOTA_APPEAL', '50+ Student Quota Appeal'),
      SupportOpt('KIT_PICKUP', 'School Contingent Kit Pickup'),
      SupportOpt('OTHER', 'Other School Inquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('students', 'Student Roster'),
      SupportOpt('compliance', 'Consent & Age Rules'),
    ],
    faqs: [
      SupportFaqItem(
        'compliance',
        'Consent & Age Rules',
        'What are the minimum age rules for school students?',
        '3 KM Fun Run (6+ yrs), 5 KM (10+ yrs), 10 KM (14+ yrs), and 21.1 KM / 42.2 KM (18+ yrs) calculated on race day.',
      ),
      SupportFaqItem(
        'students',
        'Student Roster',
        'Can we edit or remove a student before Bib allotment?',
        'Yes. Use the Edit or Delete button next to any student in Student Roster & Upload. Once Admin allots a Bib or marks Kit Pickup, deletions are locked.',
      ),
    ],
  ),
  'SPONSOR': SupportDesk(
    badge: 'Sponsorship Desk',
    title: 'Sponsor & Brand Partner Support',
    subtitle: 'Dedicated assistance for brand deliverables, logo placements, VIP passes, and race-day activation booths.',
    deskEmail: 'sponsors@rajgirmarathon.com',
    deskPhone: '+91 6112 255 104',
    slaNote: 'Dedicated account manager reply within 3 hours',
    topics: [
      SupportOpt('DELIVERABLES', 'Brand Deliverables & Logo Assets'),
      SupportOpt('PASSES', 'VIP / Hospitality Passes'),
      SupportOpt('ACTIVATION', 'Expo & Race-Day Booth Setup'),
      SupportOpt('OTHER', 'Other Sponsorship Inquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('brand', 'Deliverables & Branding'),
      SupportOpt('passes', 'Passes & Booth'),
    ],
    faqs: [
      SupportFaqItem(
        'brand',
        'Deliverables & Branding',
        'Where do we submit high-resolution logos for race bibs and arches?',
        'Raise a ticket here with your vector asset link (SVG/PDF/AI) or update your Brand Profile & Settings.',
      ),
    ],
  ),
  'VENDOR': SupportDesk(
    badge: 'Expo Vendor Desk',
    title: 'Expo & Stall Vendor Support',
    subtitle: 'Help with expo stall allocation, power/table requirements, FSSAI compliance, and load-in timings.',
    deskEmail: 'expo@rajgirmarathon.com',
    deskPhone: '+91 6112 255 105',
    slaNote: 'Replies within 4 business hours',
    topics: [
      SupportOpt('STALL', 'Stall Allocation & Layout'),
      SupportOpt('POWER_SETUP', 'Power, Tables & Logistics'),
      SupportOpt('COMPLIANCE', 'FSSAI / Safety Compliance'),
      SupportOpt('OTHER', 'Other Vendor Inquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('stall', 'Stall & Setup'),
      SupportOpt('compliance', 'Compliance'),
    ],
    faqs: [
      SupportFaqItem(
        'stall',
        'Stall & Setup',
        'When does expo vendor load-in begin?',
        'Load-in opens the evening before Expo Day 1 at Rajgir Convention Centre. Exact bay numbers are shared once your vendor status is approved.',
      ),
    ],
  ),
  'TOURISM_PARTNER': SupportDesk(
    badge: 'Hospitality & Tourism Desk',
    title: 'Hospitality & Tourism Partner Support',
    subtitle: 'Assistance with partner property listings, runner discount codes, shuttle coordination, and approval status.',
    deskEmail: 'hospitality@rajgirmarathon.com',
    deskPhone: '+91 6112 255 106',
    slaNote: 'Replies within 4 business hours',
    topics: [
      SupportOpt('LISTING', 'Property Listing & Verification'),
      SupportOpt('DISCOUNT', 'Runner Discount Codes & Packages'),
      SupportOpt('TRANSPORT', 'Race-Morning Shuttle Coordination'),
      SupportOpt('OTHER', 'Other Hospitality Inquiry'),
    ],
    categories: [
      SupportOpt('all', 'All Topics'),
      SupportOpt('listing', 'Listings & Offers'),
      SupportOpt('logistics', 'Shuttles & Logistics'),
    ],
    faqs: [
      SupportFaqItem(
        'listing',
        'Listings & Offers',
        'How do runners redeem our hotel or tour discount?',
        'Set your discount offering in Listing & Runner Offers and Partner Profile & Settings; approved offers are featured to registered outstation runners.',
      ),
    ],
  ),
};
