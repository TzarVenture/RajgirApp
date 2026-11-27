import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/registration_models.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/status_card.dart';

class InfluencerRegistrationScreen extends StatefulWidget {
  const InfluencerRegistrationScreen({super.key});

  @override
  State<InfluencerRegistrationScreen> createState() => _InfluencerRegistrationScreenState();
}

class _InfluencerRegistrationScreenState extends State<InfluencerRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _stageNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();
  String _selectedPlatform = AppConstants.socialPlatforms[0];
  final _profileUrlController = TextEditingController();
  final _followerCountController = TextEditingController();
  final _engagementRateController = TextEditingController();
  final _targetNicheController = TextEditingController(text: 'Fitness & Running');
  final _deliverablesController = TextEditingController();

  bool _isLoading = false;
  bool _submitted = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    try {
      final user = await ApiClient().getMe();
      if (mounted) {
        _fullNameController.text = user.fullName;
        _emailController.text = user.email;
        if (user.phone != null) _phoneController.text = user.phone!;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _stageNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    _profileUrlController.dispose();
    _followerCountController.dispose();
    _engagementRateController.dispose();
    _targetNicheController.dispose();
    _deliverablesController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dto = InfluencerRegistrationDto(
        stageName: _stageNameController.text.trim().isEmpty ? null : _stageNameController.text.trim(),
        city: _cityController.text.trim().isEmpty ? 'Patna' : _cityController.text.trim(),
        primaryPlatform: _selectedPlatform,
        profileUrl: _profileUrlController.text.trim(),
        followerCount: _followerCountController.text.trim(),
        engagementRate: _engagementRateController.text.trim().isEmpty ? null : _engagementRateController.text.trim(),
        targetNiche: _targetNicheController.text.trim(),
        collaborationDeliverables: _deliverablesController.text.trim(),
      );

      await ApiClient().registerInfluencer(dto);

      setState(() => _submitted = true);
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(() => _errorMessage = 'Failed to submit creator profile.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_submitted) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(color: Color(0xFFF0FDF4), shape: BoxShape.circle),
                  child: const Icon(Icons.verified_rounded, color: AppTheme.successGreen, size: 54),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Application Submitted!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Our media relations team is reviewing your profile. Once approved, your VIP Creator Accreditation Pass and Official Media Kit will be accessible.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppTheme.slateMuted, height: 1.4),
                ),
                const SizedBox(height: 32),
                CustomButton(
                  text: 'Return Home',
                  width: double.infinity,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Creator & Media Accreditation'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusCard(
                  backgroundColor: const Color(0xFFF5F3FF),
                  border: Border.all(color: const Color(0xFFDDD6FE)),
                  child: const Row(
                    children: [
                      Icon(Icons.camera_indoor_rounded, color: Color(0xFF7C3AED), size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Content Creators, Journalists, and Fitness Influencers receive media zone access, hospitality lounge passes, and interview privileges.',
                          style: TextStyle(fontSize: 13, color: AppTheme.charcoalBody, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                if (_errorMessage != null) ...[
                  Container(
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

                CustomTextField(
                  controller: _fullNameController,
                  label: 'Full Name (from your account)',
                  readOnly: true,
                ),
                const SizedBox(height: 14),

                CustomTextField(
                  controller: _stageNameController,
                  label: 'Channel / Handle Name (Optional)',
                  hint: '@fitness_runner or YouTube channel name',
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Primary Platform', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Container(
                            height: 54,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: _selectedPlatform,
                                items: AppConstants.socialPlatforms
                                    .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedPlatform = val);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: CustomTextField(
                        controller: _followerCountController,
                        label: 'Follower / Sub Count',
                        hint: 'e.g. 50K or 1.2M',
                        validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                CustomTextField(
                  controller: _profileUrlController,
                  label: 'Profile / Channel URL',
                  hint: 'https://instagram.com/yourhandle',
                  keyboardType: TextInputType.url,
                  validator: (v) => v == null || v.isEmpty ? 'Please enter channel link' : null,
                ),
                const SizedBox(height: 14),

                CustomTextField(
                  controller: _deliverablesController,
                  label: 'Proposed Coverage & Deliverables',
                  hint: 'e.g. 2 Reels on event weekend, 1 YouTube vlog covering the heritage course...',
                  maxLines: 3,
                  validator: (v) => v == null || v.isEmpty ? 'Please outline proposed deliverables' : null,
                ),
                const SizedBox(height: 24),

                CustomButton(
                  text: 'Submit Accreditation Application',
                  isLoading: _isLoading,
                  width: double.infinity,
                  onPressed: _handleSubmit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
