import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/utils/registration_guard.dart';
import '../../models/registration_models.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/registration_kit.dart';
import 'influencer_dashboard_screen.dart';

// Same options and defaults as the website (register/influencer/InfluencerRegisterForm.tsx).
const _platforms = [
  'Instagram',
  'YouTube',
  'Strava',
  'Facebook',
  'Twitter / X',
  'Blog / Website',
];

class InfluencerRegistrationScreen extends StatefulWidget {
  const InfluencerRegistrationScreen({super.key});

  @override
  State<InfluencerRegistrationScreen> createState() =>
      _InfluencerRegistrationScreenState();
}

class _InfluencerRegistrationScreenState
    extends State<InfluencerRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _handle = TextEditingController();
  final _profileUrl = TextEditingController();
  final _followers = TextEditingController(text: '25K+');
  final _engagement = TextEditingController(text: '4.5%');
  final _city = TextEditingController(text: 'Patna');
  final _niche = TextEditingController(text: 'Running & Fitness');
  final _deliverables = TextEditingController(
    text: 'Course preview reel, bib reveal post, race day finish line story coverage',
  );
  String _platform = _platforms.first;

  ApiUser? _user;
  bool _loadingUser = true;
  bool _isLoading = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final blocked = await RegistrationGuard.enforceScreenAccess(
      context,
      matchesTarget: (r) => r == ApiRole.INFLUENCER,
      attemptedRoleLabel: 'Influencer',
      dashboardBuilder: (_) => const InfluencerDashboardScreen(),
    );
    if (blocked || !mounted) return;
    await loadRegistrationUser((u) {
      if (mounted) setState(() => _user = u);
    });
    if (mounted) setState(() => _loadingUser = false);
  }

  @override
  void dispose() {
    for (final c in [
      _handle,
      _profileUrl,
      _followers,
      _engagement,
      _city,
      _niche,
      _deliverables,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => (v ?? '').trim().isEmpty ? 'Required' : null;

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) {
      setState(() => _error = 'Please fill in the highlighted fields.');
      return;
    }
    setState(() => _isLoading = true);
    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    try {
      await ApiClient().registerInfluencer(
        InfluencerRegistrationDto(
          stageName: opt(_handle),
          city: _city.text.trim(),
          primaryPlatform: _platform,
          profileUrl: _profileUrl.text.trim(),
          followerCount: _followers.text.trim(),
          engagementRate: opt(_engagement),
          targetNiche: _niche.text.trim(),
          collaborationDeliverables: _deliverables.text.trim(),
        ),
      );
      try {
        await ApiClient().getMe();
      } catch (_) {}
      if (mounted) setState(() => _done = true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(
        () => _error = 'Could not submit your pitch. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(title: const Text('Creator Registration')),
        body: RegSuccessView(
          name: _user?.fullName ?? '',
          roleLabel: 'Influencer / Creator',
          needsReview: true,
          onDashboard: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => const InfluencerDashboardScreen(),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Creator Registration')),
      bottomNavigationBar: RegSubmitBar(
        label: 'Submit collaboration pitch',
        loading: _isLoading,
        onPressed: _user == null ? null : _submit,
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const RegHeader(
                  title: 'Influencer and creator collaboration',
                  subtitle:
                      'Amplify the historic spirit of Rajgir. Collaborate as an official media ambassador with '
                      'exclusive race-day access and creator perks.',
                ),
                const SizedBox(height: 18),
                if (_error != null) RegErrorBanner(_error!),
                RegAccountCard(
                  title: 'Creator account',
                  user: _user,
                  loading: _loadingUser,
                ),
                const SizedBox(height: 14),
                RegSection(
                  icon: Icons.alternate_email_rounded,
                  title: 'Contact and channel',
                  subtitle:
                      'How we reach you and where your audience finds you.',
                  child: Column(
                    children: [
                      CustomTextField(
                        controller: _handle,
                        label: 'Creator, handle or channel name',
                        hint: 'e.g. The Patna Runner',
                      ),
                      const SizedBox(height: 14),
                      RegDropdown(
                        label: 'Primary platform *',
                        value: _platform,
                        items: _platforms,
                        onChanged: (v) => setState(() => _platform = v),
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _profileUrl,
                        label: 'Profile or channel URL *',
                        hint: 'https://instagram.com/yourhandle',
                        keyboardType: TextInputType.url,
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (t.isEmpty) return 'Required';
                          final u = Uri.tryParse(t);
                          return u == null || !u.hasScheme || u.host.isEmpty
                              ? 'Enter a full link starting with https://'
                              : null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                RegSection(
                  icon: Icons.insights_rounded,
                  title: 'Audience and pitch',
                  subtitle: 'Share your reach and what you would create for the marathon.',
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _followers,
                              label: 'Audience or followers *',
                              hint: 'e.g. 50K',
                              validator: _req,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CustomTextField(
                              controller: _engagement,
                              label: 'Avg. engagement rate',
                              hint: 'e.g. 4.2%',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _city,
                        label: 'Base city',
                        hint: 'e.g. Patna, Ranchi',
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _niche,
                        label: 'Content niche *',
                        hint: 'e.g. Running, marathon vlogs, Bihar travel',
                        validator: _req,
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _deliverables,
                        label: 'Proposed deliverables and campaign ideas *',
                        hint: 'e.g. 3 Instagram reels promoting registration, 1 race-day vlog, live stories from the finish line.',
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                        validator: _req,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
