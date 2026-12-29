import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/registration_guard.dart';
import '../../core/utils/vendors.dart';
import '../../models/registration_models.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/registration_kit.dart';
import '../../widgets/ui.dart';
import 'group_partner_dashboard_screen.dart';

/// One form input. [options] = (value sent to the API, label shown) makes a dropdown;
/// [isBool] a checkbox; [min]/[max] a number field. Mirrors the website register pages.
class _F {
  final String key;
  final String label;
  final String? hint;
  final String? help;
  final bool required;
  final List<(String, String)>? options;
  final bool isBool;
  final int? min;
  final int? max;
  final String? initial;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboard;
  const _F(
    this.key,
    this.label, {
    this.hint,
    this.help,
    this.required = true,
    this.options,
    this.isBool = false,
    this.min,
    this.max,
    this.initial,
    this.maxLines = 1,
    this.maxLength,
    this.keyboard,
  });
}

class _Track {
  final String type,
      tab,
      title,
      subtitle,
      accountTitle,
      sectionTitle,
      sectionSubtitle,
      roleLabel,
      submit;
  final IconData icon;
  final bool needsReview;
  final List<_F> fields;
  const _Track({
    required this.type,
    required this.tab,
    required this.title,
    required this.subtitle,
    required this.accountTitle,
    required this.sectionTitle,
    required this.sectionSubtitle,
    required this.roleLabel,
    required this.submit,
    required this.icon,
    required this.needsReview,
    required this.fields,
  });
}

List<(String, String)> _same(List<String> v) => [for (final s in v) (s, s)];

final _tracks = <_Track>[
  _Track(
    type: 'team',
    tab: 'Team / Club',
    title: 'Team captain registration',
    subtitle: 'Lead your running squad. Create an official team profile, receive your squad invite code, and manage team entries.',
    accountTitle: 'Team captain account',
    sectionTitle: 'Team and squad information',
    sectionSubtitle: 'Tell us about your club or running group.',
    roleLabel: 'Team / Running Club',
    submit: 'Create team and generate join code',
    icon: Icons.groups_rounded,
    needsReview: false,
    fields: const [
      _F(
        'teamName',
        'Team or club name *',
        hint: 'e.g. Patna Striders Running Club',
      ),
      _F('city', 'City or base *', hint: 'e.g. Patna, Nalanda, Gaya'),
      _F(
        'estimatedMembers',
        'Estimated squad size *',
        min: 2,
        max: 50,
        initial: '10',
        help: 'Minimum 2, maximum 50 members initially (you can appeal to Admin for 50+ later).',
      ),
      _F(
        'clubAffiliation',
        'Club or association affiliation (optional)',
        hint: 'e.g. Bihar Athletics Association',
        required: false,
      ),
      _F(
        'notes',
        'Target distances or notes (optional)',
        hint: 'e.g. Running 21.1K and 10K categories. Aiming for team podium.',
        required: false,
        maxLines: 3,
      ),
    ],
  ),
  _Track(
    type: 'corporate',
    tab: 'Company',
    title: 'Corporate delegation',
    subtitle: 'Promote employee health and CSR wellness. Register your company delegation with bulk pass management and GST invoicing.',
    accountTitle: 'Corporate representative account',
    sectionTitle: 'Company and package details',
    sectionSubtitle: 'Details used for bulk passes and GST invoicing.',
    roleLabel: 'Company',
    submit: 'Submit corporate delegation proposal',
    icon: Icons.business_rounded,
    needsReview: true,
    fields: [
      const _F(
        'companyName',
        'Company or organization name *',
        hint: 'e.g. Tata Steel / Infosys / NTPC',
      ),
      const _F(
        'designation',
        'Official designation *',
        hint: 'e.g. HR Director, CSR Lead',
      ),
      const _F(
        'officialEmailDomain',
        'Corporate email domain *',
        hint: 'e.g. tatasteel.com',
        help: 'Domain used to verify employee corporate passes.',
        keyboard: TextInputType.url,
      ),
      const _F(
        'estimatedPasses',
        'Estimated delegation passes *',
        min: 5,
        max: 50,
        initial: '25',
        help: 'Minimum 5, maximum 50 passes initially (you can appeal to Admin for 50+ later).',
      ),
      const _F(
        'gstin',
        'GSTIN or tax ID (optional)',
        hint: 'e.g. 10AAACT2727Q1ZB',
        help: 'Needed for a GST invoice.',
        required: false,
      ),
      _F(
        'csrFocus',
        'CSR or initiative focus',
        options: _same([
          'Employee Health & Wellness',
          'CSR Youth Fitness Support',
          'Brand Marathon Sponsorship',
          'Environmental Awareness',
        ]),
      ),
      const _F(
        'billingAddress',
        'Official billing address (optional)',
        hint: 'Full registered company address for B2B invoice generation',
        required: false,
        maxLines: 3,
      ),
    ],
  ),
  _Track(
    type: 'school',
    tab: 'School',
    title: 'School and college delegation',
    subtitle: 'Inspire youth fitness and sports excellence. Register student contingents with a dedicated school liaison and student fee tiers.',
    accountTitle: 'Institutional coordinator',
    sectionTitle: 'School or college information',
    sectionSubtitle:
        'Tell us about the institution and who is leading the contingent.',
    roleLabel: 'School / College',
    submit: 'Submit school contingent',
    icon: Icons.school_rounded,
    needsReview: true,
    fields: [
      const _F(
        'schoolName',
        'School / college name *',
        hint: "e.g. St. Xavier's High School / Nalanda College",
      ),
      _F(
        'boardAffiliation',
        'Board / university affiliation *',
        options: _same([
          'CBSE',
          'ICSE / ISC',
          'Bihar State Board (BSEB)',
          'State University / UGC',
          'Autonomous / Other',
        ]),
      ),
      const _F(
        'city',
        'City / location *',
        hint: 'e.g. Rajgir, Nalanda, Patna',
      ),
      const _F(
        'estimatedStudents',
        'Estimated student contingent *',
        min: 5,
        max: 50,
        initial: '50',
        help: 'Minimum 5, maximum 50 students initially (you can appeal to Admin for 50+ later).',
      ),
      const _F(
        'teacherInCharge',
        'Teacher / coordinator in charge *',
        hint: 'e.g. Anand Kumar',
      ),
      const _F(
        'teacherDesignation',
        'Teacher designation *',
        hint: 'e.g. Sports Director / Principal',
        initial: 'Sports Director / Physical Education Head',
      ),
      const _F(
        'parentalConsentAgreed',
        'I declare that this registration is authorized by the school or college administration, and that written parental consent and medical fitness forms will be obtained for all student participants before race day.',
        isBool: true,
      ),
    ],
  ),
  _Track(
    type: 'sponsor',
    tab: 'Sponsor',
    title: 'Official brand sponsorship',
    subtitle: "Amplify your brand visibility across Bihar's premier international running festival. Connect with thousands of passionate runners and visitors.",
    accountTitle: 'Brand partnership liaison',
    sectionTitle: 'Brand proposal and tier interest',
    sectionSubtitle:
        'Share your brand and the kind of partnership you are looking for.',
    roleLabel: 'Sponsor',
    submit: 'Submit sponsorship proposal',
    icon: Icons.workspace_premium_rounded,
    needsReview: true,
    fields: [
      const _F(
        'brandName',
        'Brand / corporation name *',
        hint: 'e.g. Amrit Mineral Waters / Fast&Up',
      ),
      const _F(
        'industry',
        'Industry domain *',
        initial: 'Sports & Nutrition',
        options: [
          ('Sports & Nutrition', 'Sports, Energy & Nutrition'),
          ('Beverages & Water', 'Beverages & Water'),
          ('Footwear & Apparel', 'Footwear & Apparel'),
          ('Banking & Financial Services', 'Banking & Financial Services'),
          ('Automobile & Mobility', 'Automobile & Mobility'),
          ('Healthcare & Diagnostics', 'Healthcare & Diagnostics'),
          (
            'Technology & Telecommunications',
            'Technology & Telecommunications',
          ),
          ('Hospitality & Tourism', 'Hospitality & Tourism'),
        ],
      ),
      const _F(
        'tierInterest',
        'Preferred sponsorship category *',
        initial: 'Hydration & Energy Partner',
        options: [
          ('Title / Presenting Sponsor', 'Title / Presenting Sponsor'),
          ('Powered By Partner', 'Powered By Partner'),
          ('Hydration & Energy Partner', 'Official Hydration & Energy Partner'),
          ('Recovery Zone Partner', 'Recovery Zone Partner'),
          ('Official Timing Partner', 'Official Timing & Technology Partner'),
          ('Running Kit / Apparel Partner', 'Official Kit / Apparel Partner'),
          ('Medical & Safety Partner', 'Medical & Safety Partner'),
          ('Associate / Supporting Sponsor', 'Associate / Supporting Sponsor'),
        ],
      ),
      const _F(
        'budgetBand',
        'Indicative budget band *',
        initial: '₹5 Lakhs - ₹15 Lakhs',
        options: [
          ('₹2 Lakhs - ₹5 Lakhs', '₹2 Lakhs - ₹5 Lakhs'),
          ('₹5 Lakhs - ₹15 Lakhs', '₹5 Lakhs - ₹15 Lakhs'),
          ('₹15 Lakhs - ₹35 Lakhs', '₹15 Lakhs - ₹35 Lakhs'),
          ('₹35 Lakhs - ₹75 Lakhs', '₹35 Lakhs - ₹75 Lakhs'),
          ('₹75 Lakhs+ (Title Tier)', '₹75 Lakhs+ (Title Tier)'),
        ],
      ),
      const _F(
        'brandWebsite',
        'Brand website / portfolio URL (optional)',
        hint: 'https://yourbrand.com',
        required: false,
        keyboard: TextInputType.url,
      ),
      const _F(
        'proposalDeliverables',
        'Specific deliverables or activation ideas (optional)',
        hint: 'Describe your brand activation goals (e.g. sampling at the finish line, branding on bibs, experiential recovery booth).',
        required: false,
        maxLines: 4,
      ),
    ],
  ),
  _Track(
    type: 'vendor',
    tab: 'Vendor',
    title: 'Marathon expo stall booking',
    subtitle: 'Showcase sports merchandise, healthy foods and regional arts directly to 10,000+ athletes and spectators at the official Marathon Expo.',
    accountTitle: 'Vendor proprietor',
    sectionTitle: 'Expo stall preferences',
    sectionSubtitle: 'Tell us what you sell and the space you need.',
    roleLabel: 'Vendor',
    submit: 'Apply for expo stall',
    icon: Icons.storefront_rounded,
    needsReview: true,
    fields: const [
      _F(
        'businessName',
        'Business / store / brand name *',
        hint: 'e.g. Magadh Sports Wear & Nutrition',
      ),
      // Values = backend VENDOR_CATEGORIES; labels = website wording.
      _F(
        'stallCategory',
        'Stall / merchandise category *',
        options: vendorCategories,
      ),
      _F(
        'categoryOther',
        'What will you sell? *',
        hint: 'e.g. Handmade running caps',
        required: false,
        maxLength: 64,
      ),
      _F('stallSize', 'Stall footprint size *', options: vendorStallSizes),
      _F(
        'fssaiNumber',
        'FSSAI registration / food licence no.',
        hint: 'e.g. 10014022002727',
        help: 'Only needed if you serve food, drinks or supplements.',
        required: false,
        maxLength: 14,
        keyboard: TextInputType.number,
      ),
      _F(
        'electricPowerRequired',
        'Dedicated 15A electrical power connection required at stall',
        isBool: true,
      ),
    ],
  ),
  _Track(
    type: 'tourism',
    tab: 'Hotel & Tourism',
    title: 'Tourism and hospitality partnership',
    subtitle: 'Welcome thousands of runners and families to historic Rajgir. List your hotel, transport fleet or guided heritage tours on the official race portal.',
    accountTitle: 'Hospitality partner',
    sectionTitle: 'Hospitality and service listing',
    sectionSubtitle: 'Tell runners and visitors what you offer in Rajgir.',
    roleLabel: 'Hotel & Tourism',
    submit: 'Apply for tourism partnership',
    icon: Icons.hotel_rounded,
    needsReview: true,
    fields: const [
      _F(
        'businessName',
        'Hotel / business name *',
        hint: 'e.g. Rajgir Residency / Nalanda Heritage Resort',
      ),
      _F(
        'serviceType',
        'Hospitality / service type *',
        options: [
          ('Hotel / Resort', 'Hotel / Star Resort'),
          ('Homestay / Guest House', 'Heritage Homestay / Guest House'),
          ('Transport & Shuttle Fleet', 'Travel Fleet & Marathon Shuttles'),
          ('Heritage Guided Tours', 'Vishwa Shanti Stupa & Nalanda Tour Guide'),
          ('Kund Wellness & Thermal Spa', 'Hot Springs / Kund Wellness Spa'),
        ],
      ),
      _F(
        'location',
        'Location in Rajgir *',
        hint: 'e.g. Near Brahmakund / Kund Market Road, Rajgir',
      ),
      _F(
        'distanceFromStartLine',
        'Distance to start line (approx.)',
        hint: 'e.g. 1.2 KM / 5 mins walk',
        required: false,
        initial: 'Under 2 KM',
      ),
      _F(
        'inventoryCapacity',
        'Available room / vehicle capacity *',
        hint: 'e.g. 40 AC Deluxe Rooms, 8 Family Suites',
        initial: '30 Deluxe Rooms',
      ),
      _F(
        'discountOffering',
        'Special discount or offer for registered runners',
        hint:
            'e.g. 15% discount for verified bib holders + early 5 AM breakfast',
        help: 'Offers will be featured on the official Rajgir Marathon runner guide and tourism portal.',
        required: false,
        initial: '15% Discount on accommodation + 5:00 AM runner breakfast',
        maxLines: 2,
      ),
    ],
  ),
];

/// Longest text the server accepts per field.
const _limits = {
  'teamName': 128,
  'city': 64,
  'clubAffiliation': 128,
  'notes': 1000,
  'companyName': 128,
  'designation': 64,
  'officialEmailDomain': 64,
  'gstin': 32,
  'billingAddress': 500,
  'schoolName': 128,
  'teacherInCharge': 128,
  'teacherDesignation': 64,
  'brandName': 128,
  'brandWebsite': 255,
  // The profile editor accepts 1000, so a longer proposal could not be corrected later.
  'proposalDeliverables': 1000,
  'businessName': 128,
  'location': 128,
  'distanceFromStartLine': 32,
  'inventoryCapacity': 64,
  'discountOffering': 128,
};

/// Team, company, school, sponsor, vendor and hotel/tourism registration (website `/register/<type>`).
/// With [initialTrack] only that role's form is shown, like the website's per-role pages.
class GroupPartnerRegistrationScreen extends StatefulWidget {
  final String? initialTrack;
  const GroupPartnerRegistrationScreen({super.key, this.initialTrack});

  @override
  State<GroupPartnerRegistrationScreen> createState() =>
      _GroupPartnerRegistrationScreenState();
}

class _GroupPartnerRegistrationScreenState
    extends State<GroupPartnerRegistrationScreen> {
  int _index = 0;
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _text = {};
  final Map<String, String> _select = {};
  final Map<String, bool> _bools = {};

  ApiUser? _user;
  bool _loadingUser = true;
  bool _isLoading = false;
  String? _error;
  String? _joinCode;
  bool _done = false;

  _Track get _track => _tracks[_index];
  bool get _locked => widget.initialTrack != null;

  @override
  void initState() {
    super.initState();
    final i = _tracks.indexWhere((t) => t.type == widget.initialTrack);
    if (i >= 0) _index = i;
    _initFields();
    _loadAccount();
  }

  ApiRole _roleForTrack(String type) => switch (type) {
    'team' => ApiRole.TEAM_CAPTAIN,
    'corporate' => ApiRole.CORPORATE_MANAGER,
    'school' => ApiRole.SCHOOL_COORDINATOR,
    'sponsor' => ApiRole.SPONSOR,
    'vendor' => ApiRole.VENDOR,
    _ => ApiRole.TOURISM_PARTNER,
  };

  Future<void> _loadAccount() async {
    final targetRole = _locked ? _roleForTrack(_track.type) : null;
    final blocked = await RegistrationGuard.enforceScreenAccess(
      context,
      matchesTarget: (r) => targetRole != null
          ? r == targetRole
          : const {
              ApiRole.TEAM_CAPTAIN,
              ApiRole.CORPORATE_MANAGER,
              ApiRole.SCHOOL_COORDINATOR,
              ApiRole.SPONSOR,
              ApiRole.VENDOR,
              ApiRole.TOURISM_PARTNER,
            }.contains(r),
      attemptedRoleLabel: _locked ? _track.title : 'Partner',
      dashboardBuilder: (_) => const GroupPartnerDashboardScreen(),
    );
    if (blocked || !mounted) return;
    loadRegistrationUser((u) {
      if (!mounted) return;
      setState(() => _user = u);
      _applyUserDefaults();
    }).whenComplete(() {
      if (mounted) setState(() => _loadingUser = false);
    });
  }

  void _initFields() {
    for (final c in _text.values) {
      c.dispose();
    }
    _text.clear();
    _select.clear();
    _bools.clear();
    for (final f in _track.fields) {
      if (f.isBool) {
        // Most stalls need power, so it starts ticked, as on the website.
        _bools[f.key] = f.key == 'electricPowerRequired';
      } else if (f.options != null) {
        _select[f.key] = f.initial ?? f.options!.first.$1;
      } else {
        _text[f.key] = TextEditingController(text: f.initial ?? '');
      }
    }
    _applyUserDefaults();
  }

  /// Website prefills: company domain from the account email, school coordinator from the account name.
  void _applyUserDefaults() {
    final u = _user;
    if (u == null) return;
    final domain = _text['officialEmailDomain'];
    if (domain != null && domain.text.isEmpty && u.email.contains('@')) {
      domain.text = u.email.split('@').last;
    }
    final teacher = _text['teacherInCharge'];
    if (teacher != null && teacher.text.isEmpty) teacher.text = u.fullName;
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _s(String k) => _select[k] ?? _text[k]?.text.trim() ?? '';
  String? _opt(String k) => _s(k).isEmpty ? null : _s(k);
  int _n(String k) => int.tryParse(_s(k)) ?? 0;

  String? _validate(_F f, String? v) {
    final t = (v ?? '').trim();
    if (f.required && t.isEmpty) return 'Required';
    if (f.min != null) {
      final n = int.tryParse(t);
      if (n == null || n < f.min!) return 'Minimum ${f.min}';
      if (n > f.max!) {
        return 'Maximum ${f.max} for now. Appeal to Admin from your dashboard for more.';
      }
    }
    if (f.keyboard == TextInputType.url &&
        t.isNotEmpty &&
        f.key == 'brandWebsite') {
      final u = Uri.tryParse(t);
      if (u == null || !u.hasScheme || u.host.isEmpty) {
        return 'Enter a full link starting with https://';
      }
    }
    return null;
  }

  String? _extraCheck() {
    switch (_track.type) {
      case 'school':
        return _bools['parentalConsentAgreed'] == true
            ? null
            : 'Please confirm the school authorization and parental consent declaration.';
      case 'vendor':
        final fssai = _s('fssaiNumber');
        if (_s('stallCategory') == 'Other' && _s('categoryOther').isEmpty) {
          return 'Tell us what you will sell when you choose "Other".';
        }
        if (fssai.isNotEmpty && !RegExp(r'^\d{14}$').hasMatch(fssai)) {
          return 'An FSSAI number has exactly 14 digits.';
        }
        if (fssai.isEmpty &&
            isFoodVendor(_s('stallCategory'), _s('stallSize'))) {
          return 'An FSSAI number is required for food and drink stalls.';
        }
    }
    return null;
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) {
      setState(() => _error = 'Please fill in the highlighted fields.');
      return;
    }
    final extra = _extraCheck();
    if (extra != null) {
      setState(() => _error = extra);
      return;
    }
    setState(() => _isLoading = true);
    final api = ApiClient();
    try {
      switch (_track.type) {
        case 'team':
          final res = await api.registerTeam(
            TeamRegistrationDto(
              teamName: _s('teamName'),
              city: _s('city'),
              estimatedMembers: _n('estimatedMembers'),
              clubAffiliation: _opt('clubAffiliation'),
              notes: _opt('notes'),
            ),
          );
          final code =
              res['teamJoinCode'] ??
              (res['profile'] is Map ? res['profile']['teamJoinCode'] : null);
          _joinCode = code == null ? null : '$code';
          break;
        case 'corporate':
          await api.registerCorporate(
            CorporateRegistrationDto(
              companyName: _s('companyName'),
              designation: _s('designation'),
              officialEmailDomain: _s('officialEmailDomain'),
              estimatedPasses: _n('estimatedPasses'),
              gstin: _opt('gstin'),
              csrFocus: _opt('csrFocus'),
              billingAddress: _opt('billingAddress'),
            ),
          );
          break;
        case 'school':
          await api.registerSchool(
            SchoolRegistrationDto(
              schoolName: _s('schoolName'),
              boardAffiliation: _s('boardAffiliation'),
              city: _s('city'),
              estimatedStudents: _n('estimatedStudents'),
              teacherInCharge: _s('teacherInCharge'),
              teacherDesignation: _s('teacherDesignation'),
              parentalConsentAgreed: true,
            ),
          );
          break;
        case 'sponsor':
          await api.registerSponsor(
            SponsorRegistrationDto(
              brandName: _s('brandName'),
              industry: _s('industry'),
              tierInterest: _s('tierInterest'),
              budgetBand: _s('budgetBand'),
              brandWebsite: _opt('brandWebsite'),
              proposalDeliverables: _opt('proposalDeliverables'),
            ),
          );
          break;
        case 'vendor':
          await api.registerVendor(
            VendorRegistrationDto(
              businessName: _s('businessName'),
              stallCategory: _s('stallCategory'),
              categoryOther: _s('stallCategory') == 'Other'
                  ? _opt('categoryOther')
                  : null,
              stallSize: _s('stallSize'),
              fssaiNumber: _opt('fssaiNumber'),
              electricPowerRequired: _bools['electricPowerRequired'] ?? false,
            ),
          );
          break;
        default:
          await api.registerTourism(
            TourismRegistrationDto(
              businessName: _s('businessName'),
              serviceType: _s('serviceType'),
              location: _s('location'),
              distanceFromStartLine: _opt('distanceFromStartLine'),
              inventoryCapacity: _s('inventoryCapacity'),
              discountOffering: _opt('discountOffering'),
            ),
          );
      }
      try {
        await api.getMe(); // refresh cached role
      } catch (_) {}
      if (mounted) setState(() => _done = true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(
        () => _error =
            'Submission failed. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _field(_F f) {
    if (f.key == 'categoryOther' && _s('stallCategory') != 'Other') {
      return const SizedBox.shrink();
    }
    final help =
        f.key == 'fssaiNumber' &&
            isFoodVendor(_s('stallCategory'), _s('stallSize'))
        ? 'Required: you will sell food or drink. 14 digits, shown on your FSSAI certificate. You can upload the certificate after approval.'
        : f.help;
    Widget child;
    if (f.isBool) {
      child = RegCheckRow(
        value: _bools[f.key] ?? false,
        label: f.label,
        onChanged: (v) => setState(() => _bools[f.key] = v),
      );
    } else if (f.options != null) {
      final value = _select[f.key] ?? f.options!.first.$1;
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RegLabel(f.label),
          Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: value,
                items: [
                  for (final (v, l) in f.options!)
                    DropdownMenuItem(
                      value: v,
                      child: Text(l, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _select[f.key] = v);
                },
              ),
            ),
          ),
        ],
      );
    } else {
      child = CustomTextField(
        controller: _text[f.key],
        label: f.label,
        hint: f.hint,
        maxLines: f.maxLines,
        maxLength: f.maxLength ?? _limits[f.key],
        keyboardType: f.min != null
            ? TextInputType.number
            : (f.keyboard ??
                  (f.maxLines > 1
                      ? TextInputType.multiline
                      : TextInputType.text)),
        textInputAction: f.maxLines > 1
            ? TextInputAction.newline
            : TextInputAction.next,
        validator: (v) => _validate(f, v),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          child,
          if (help != null) ...[
            const SizedBox(height: 5),
            Text(
              help,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.slateMuted,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _track;
    if (_done) {
      return Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(title: Text('${t.roleLabel} Registration')),
        bottomNavigationBar: _joinCode == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _joinCode!));
                      showSnack(context, 'Copied $_joinCode');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text('Copy join code $_joinCode'),
                  ),
                ),
              ),
        body: RegSuccessView(
          name: _user?.fullName ?? '',
          roleLabel: t.roleLabel,
          needsReview: t.needsReview,
          extra: _joinCode == null
              ? null
              : 'Your squad join code is $_joinCode. Share it with your team members.',
          onDashboard: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => const GroupPartnerDashboardScreen(),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Text(
          _locked
              ? '${t.roleLabel} Registration'
              : 'Group & Partner Registration',
        ),
      ),
      bottomNavigationBar: RegSubmitBar(
        label: t.submit,
        loading: _isLoading,
        onPressed: _user == null ? null : _submit,
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_locked) ...[
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _tracks.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) => ChoiceChip(
                      label: Text(_tracks[i].tab),
                      selected: i == _index,
                      onSelected: (_) => setState(() {
                        _index = i;
                        _error = null;
                        _initFields();
                      }),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              RegHeader(title: t.title, subtitle: t.subtitle),
              const SizedBox(height: 18),
              if (_error != null) RegErrorBanner(_error!),
              RegAccountCard(
                title: t.accountTitle,
                user: _user,
                loading: _loadingUser,
              ),
              const SizedBox(height: 14),
              Form(
                key: _formKey,
                child: RegSection(
                  icon: t.icon,
                  title: t.sectionTitle,
                  subtitle: t.sectionSubtitle,
                  child: Column(
                    key: ValueKey(t.type),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final f in t.fields) _field(f)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
