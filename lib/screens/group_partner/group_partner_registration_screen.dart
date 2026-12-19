import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/registration_models.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/labeled_dropdown.dart';
import '../../widgets/status_card.dart';
import 'group_partner_dashboard_screen.dart';

/// One input of a track form. [options] makes it a dropdown, [isBool] a switch,
/// [min]/[max] a number input (limits mirror the backend DTOs).
class _Field {
  final String key;
  final String label;
  final bool required;
  final List<String>? options;
  final bool isBool;
  final int? min;
  final int? max;
  final String? initial;
  final int maxLines;
  const _Field(this.key, this.label,
      {this.required = true, this.options, this.isBool = false, this.min, this.max, this.initial, this.maxLines = 1});
  bool get isNumber => min != null;
}

class _Track {
  final String title;
  final String type; // team | corporate | school | sponsor | vendor | tourism
  final List<_Field> fields;
  const _Track(this.title, this.type, this.fields);
}

// Option lists match the website forms (frontend/src/app/(site)/register/*).
const _tracks = <_Track>[
  _Track('Running Club / Team', 'team', [
    _Field('teamName', 'Team / Club Name'),
    _Field('city', 'City or Base'),
    _Field('clubAffiliation', 'Club / Association Affiliation', required: false),
    _Field('estimatedMembers', 'Estimated Squad Size (2-50)', min: 2, max: 50, initial: '5'),
    _Field('notes', 'Target Distances or Notes', required: false, maxLines: 3),
  ]),
  _Track('Corporate Passes', 'corporate', [
    _Field('companyName', 'Company / Enterprise Name'),
    _Field('officialEmailDomain', 'Official Email Domain (e.g. acme.com)'),
    _Field('designation', 'Your Designation'),
    _Field('estimatedPasses', 'Estimated Passes (5-50)', min: 5, max: 50, initial: '25'),
    _Field('gstin', 'GSTIN', required: false),
    _Field('csrFocus', 'CSR Focus', required: false, initial: 'Employee Health & Wellness'),
    _Field('billingAddress', 'Billing Address', required: false, maxLines: 2),
  ]),
  _Track('School / College', 'school', [
    _Field('schoolName', 'School / College Name'),
    _Field('boardAffiliation', 'Board / University Affiliation', options: [
      'CBSE', 'ICSE / ISC', 'Bihar State Board (BSEB)', 'State University / UGC', 'Autonomous / Other'
    ]),
    _Field('city', 'City / Location'),
    _Field('teacherInCharge', 'Teacher / Coordinator In-Charge'),
    _Field('teacherDesignation', 'Teacher Designation', initial: 'Sports Director / Physical Education Head'),
    _Field('estimatedStudents', 'Estimated Students (5-50)', min: 5, max: 50, initial: '25'),
    _Field('parentalConsentAgreed', 'Parental consent will be collected for all students', isBool: true),
  ]),
  _Track('Sponsor Partnership', 'sponsor', [
    _Field('brandName', 'Brand / Corporation Name'),
    _Field('industry', 'Industry Domain', options: [
      'Sports & Nutrition', 'Beverages & Water', 'Footwear & Apparel', 'Banking & Financial Services',
      'Automobile & Mobility', 'Healthcare & Diagnostics', 'Technology & Telecommunications', 'Hospitality & Tourism'
    ]),
    _Field('tierInterest', 'Preferred Sponsorship Category', options: [
      'Title / Presenting Sponsor', 'Powered By Partner', 'Hydration & Energy Partner', 'Recovery Zone Partner',
      'Official Timing Partner', 'Running Kit / Apparel Partner', 'Medical & Safety Partner',
      'Associate / Supporting Sponsor'
    ]),
    _Field('budgetBand', 'Indicative Budget Band', options: [
      '₹2 Lakhs - ₹5 Lakhs', '₹5 Lakhs - ₹15 Lakhs', '₹15 Lakhs - ₹35 Lakhs', '₹35 Lakhs - ₹75 Lakhs',
      '₹75 Lakhs+ (Title Tier)'
    ]),
    _Field('brandWebsite', 'Brand Website (optional)', required: false),
    _Field('proposalDeliverables', 'Proposal / Deliverables', required: false, maxLines: 3),
  ]),
  _Track('Expo / Food Stall', 'vendor', [
    _Field('businessName', 'Business / Brand Name'),
    // Mirrors backend/src/common/constants/vendors.ts (VENDOR_CATEGORIES).
    _Field('stallCategory', 'Stall Category', options: [
      'Running Apparel & Shoes', 'Sports Nutrition & Energy', 'Healthy Food & Refreshments',
      'Street Food & Snacks', 'Beverages, Tea & Coffee', 'Sports Tech & Wearables',
      'Physiotherapy & Recovery', 'Health, Fitness & Wellness', 'Bihar Handicrafts & Souvenirs',
      'Books, Art & Photography', 'Travel, Hotels & Tourism', 'Banking, Insurance & Finance',
      'NGO & Social Cause', 'Other'
    ]),
    _Field('categoryOther', 'If "Other": what will you sell?', required: false),
    _Field('stallSize', 'Stall Footprint', options: [
      'Standard Expo Stall (3x3m)', 'Double Premium Stall (6x3m)', 'Outdoor Food Kiosk Space'
    ]),
    _Field('fssaiNumber', 'FSSAI No. (14 digits, required for food & drink)', required: false),
    _Field('electricPowerRequired', 'Electric power required at stall', isBool: true),
  ]),
  _Track('Tourism & Hospitality', 'tourism', [
    _Field('businessName', 'Hotel / Business Name'),
    _Field('serviceType', 'Service Type', options: [
      'Hotel / Resort', 'Homestay / Guest House', 'Transport & Shuttle Fleet', 'Heritage Guided Tours',
      'Kund Wellness & Thermal Spa'
    ]),
    _Field('location', 'Location in Rajgir'),
    _Field('distanceFromStartLine', 'Distance to Start Line', required: false, initial: 'Under 2 KM'),
    _Field('inventoryCapacity', 'Available Room / Vehicle Capacity'),
    _Field('discountOffering', 'Offer for Registered Runners', required: false),
  ]),
];

class GroupPartnerRegistrationScreen extends StatefulWidget {
  final String? initialTrack;
  const GroupPartnerRegistrationScreen({super.key, this.initialTrack});

  @override
  State<GroupPartnerRegistrationScreen> createState() => _GroupPartnerRegistrationScreenState();
}

class _GroupPartnerRegistrationScreenState extends State<GroupPartnerRegistrationScreen> {
  int _trackIndex = 0;
  bool _isLoading = false;
  String? _errorMessage;
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _text = {};
  final Map<String, String> _select = {};
  final Map<String, bool> _bools = {};

  _Track get _track => _tracks[_trackIndex];

  @override
  void initState() {
    super.initState();
    if (widget.initialTrack != null) {
      final idx = _tracks.indexWhere((t) => t.type == widget.initialTrack);
      if (idx >= 0) _trackIndex = idx;
    }
    _initFields();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      RegistrationGuard.enforceScreenAccess(
        context,
        matchesTarget: isGroupOrPartnerRole,
        attemptedRoleLabel: 'Group or Partner',
        dashboardBuilder: (_) => const GroupPartnerDashboardScreen(),
      );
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
        _bools[f.key] = f.key == 'parentalConsentAgreed';
      } else if (f.options != null) {
        _select[f.key] = f.options!.first;
      } else {
        _text[f.key] = TextEditingController(text: f.initial ?? '');
      }
    }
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

  String? _validate(_Field f, String? v) {
    final val = v?.trim() ?? '';
    if (f.required && val.isEmpty) return 'Required';
    if (f.isNumber) {
      final n = int.tryParse(val);
      if (n == null || n < f.min! || n > f.max!) {
        return n != null && n > f.max!
            ? 'Max ${f.max}. Request more from your dashboard after approval.'
            : 'Enter ${f.min}-${f.max}';
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_track.type == 'school' && _bools['parentalConsentAgreed'] != true) {
      setState(() => _errorMessage = 'Parental consent confirmation is required.');
      return;
    }
    if (_track.type == 'vendor') {
      const food = {'Sports Nutrition & Energy', 'Healthy Food & Refreshments', 'Street Food & Snacks', 'Beverages, Tea & Coffee'};
      final fssai = _s('fssaiNumber');
      String? err;
      if (_s('stallCategory') == 'Other' && _s('categoryOther').isEmpty) {
        err = 'Tell us what you will sell when you choose "Other".';
      } else if (fssai.isNotEmpty && !RegExp(r'^\d{14}$').hasMatch(fssai)) {
        err = 'An FSSAI number has exactly 14 digits.';
      } else if (fssai.isEmpty && (food.contains(_s('stallCategory')) || _s('stallSize') == 'Outdoor Food Kiosk Space')) {
        err = 'An FSSAI number is required for food and drink stalls.';
      }
      if (err != null) {
        setState(() => _errorMessage = err);
        return;
      }
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final api = ApiClient();
    try {
      String message;
      switch (_track.type) {
        case 'team':
          final res = await api.registerTeam(TeamRegistrationDto(
            teamName: _s('teamName'),
            city: _s('city'),
            clubAffiliation: _opt('clubAffiliation'),
            estimatedMembers: _n('estimatedMembers'),
            notes: _opt('notes'),
          ));
          message = 'Team registered! Join code: ${res['teamJoinCode'] ?? '-'}';
          break;
        case 'corporate':
          await api.registerCorporate(CorporateRegistrationDto(
            companyName: _s('companyName'),
            officialEmailDomain: _s('officialEmailDomain'),
            designation: _s('designation'),
            estimatedPasses: _n('estimatedPasses'),
            gstin: _opt('gstin'),
            csrFocus: _opt('csrFocus'),
            billingAddress: _opt('billingAddress'),
          ));
          message = 'Corporate application submitted for review.';
          break;
        case 'school':
          await api.registerSchool(SchoolRegistrationDto(
            schoolName: _s('schoolName'),
            boardAffiliation: _s('boardAffiliation'),
            city: _s('city'),
            teacherInCharge: _s('teacherInCharge'),
            teacherDesignation: _s('teacherDesignation'),
            estimatedStudents: _n('estimatedStudents'),
            parentalConsentAgreed: true,
          ));
          message = 'School / college application submitted for review.';
          break;
        case 'sponsor':
          await api.registerSponsor(SponsorRegistrationDto(
            brandName: _s('brandName'),
            industry: _s('industry'),
            tierInterest: _s('tierInterest'),
            budgetBand: _s('budgetBand'),
            brandWebsite: _opt('brandWebsite'),
            proposalDeliverables: _opt('proposalDeliverables'),
          ));
          message = 'Sponsorship proposal received.';
          break;
        case 'vendor':
          await api.registerVendor(VendorRegistrationDto(
            businessName: _s('businessName'),
            stallCategory: _s('stallCategory'),
            stallSize: _s('stallSize'),
            categoryOther: _s('stallCategory') == 'Other' ? _opt('categoryOther') : null,
            fssaiNumber: _opt('fssaiNumber'),
            electricPowerRequired: _bools['electricPowerRequired'] ?? false,
          ));
          message = 'Stall application submitted.';
          break;
        default:
          await api.registerTourism(TourismRegistrationDto(
            businessName: _s('businessName'),
            serviceType: _s('serviceType'),
            location: _s('location'),
            distanceFromStartLine: _opt('distanceFromStartLine'),
            inventoryCapacity: _s('inventoryCapacity'),
            discountOffering: _opt('discountOffering'),
          ));
          message = 'Hospitality listing submitted.';
      }
      await api.getMe(); // refresh cached role
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const GroupPartnerDashboardScreen()),
      );
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(() => _errorMessage = 'Submission failed. Please check your connection and try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildField(_Field f) {
    if (f.isBool) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeColor: AppTheme.crimsonPrimary,
        title: Text(f.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        value: _bools[f.key] ?? false,
        onChanged: (v) => setState(() => _bools[f.key] = v),
      );
    }
    if (f.options != null) {
      return LabeledDropdown(
        label: f.label,
        value: _select[f.key] ?? f.options!.first,
        items: f.options!,
        onChanged: (v) => setState(() => _select[f.key] = v),
      );
    }
    return CustomTextField(
      controller: _text[f.key],
      label: f.label,
      maxLines: f.maxLines,
      keyboardType: f.isNumber ? TextInputType.number : TextInputType.text,
      validator: (v) => _validate(f, v),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Group & Partner Onboarding')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _tracks.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => ChoiceChip(
                    label: Text(_tracks[i].title),
                    selected: i == _trackIndex,
                    selectedColor: AppTheme.crimsonPrimary,
                    labelStyle: TextStyle(
                      color: i == _trackIndex ? Colors.white : AppTheme.charcoalBody,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    onSelected: (_) => setState(() {
                      _trackIndex = i;
                      _errorMessage = null;
                      _initFields();
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'One registration per account. Contact name, email and mobile come from your account.',
                style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
              ),
              const SizedBox(height: 12),
              if (_errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.crimsonSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.crimsonBorder),
                  ),
                  child: Text(_errorMessage!, style: const TextStyle(color: AppTheme.crimsonPrimary, fontSize: 13)),
                ),
                const SizedBox(height: 16),
              ],
              StatusCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _track.title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                      ),
                      const SizedBox(height: 14),
                      for (final f in _track.fields) ...[
                        KeyedSubtree(key: ValueKey('${_track.type}-${f.key}'), child: _buildField(f)),
                        const SizedBox(height: 14),
                      ],
                      const SizedBox(height: 10),
                      CustomButton(
                        text: 'Submit Application',
                        isLoading: _isLoading,
                        width: double.infinity,
                        onPressed: _submit,
                      ),
                    ],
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
