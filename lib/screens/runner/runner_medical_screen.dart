import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/labeled_dropdown.dart';
import '../../widgets/status_card.dart';

class RunnerMedicalScreen extends StatefulWidget {
  final RunnerRegistration registration;
  const RunnerMedicalScreen({super.key, required this.registration});

  @override
  State<RunnerMedicalScreen> createState() => _RunnerMedicalScreenState();
}

class _RunnerMedicalScreenState extends State<RunnerMedicalScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _relationCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _notesCtrl;
  late String _bloodGroup;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final reg = widget.registration;
    _nameCtrl = TextEditingController(text: reg.emergencyName);
    _relationCtrl = TextEditingController(text: reg.emergencyRelation);
    _phoneCtrl = TextEditingController(text: reg.emergencyPhone);
    _notesCtrl = TextEditingController(text: reg.medicalNotes ?? '');
    _bloodGroup = AppConstants.bloodGroups.contains(reg.bloodGroup) ? reg.bloodGroup : 'O+';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _relationCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveMedical() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final updated = await ApiClient().updateRunnerMedical({
        'emergencyName': _nameCtrl.text.trim(),
        'emergencyRelation': _relationCtrl.text.trim(),
        'emergencyPhone': _phoneCtrl.text.trim(),
        'bloodGroup': _bloodGroup,
        if (_notesCtrl.text.trim().isNotEmpty) 'medicalNotes': _notesCtrl.text.trim(),
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Medical & emergency profile saved!'),
          backgroundColor: AppTheme.successGreen,
        ),
      );
      Navigator.of(context).pop(updated);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Failed to update medical details.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVerified = widget.registration.medicalUpdatedAt != null;

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: const Text('Medical & Emergency Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Verification Status Banner
              StatusCard(
                backgroundColor: isVerified ? AppTheme.successGreen.withValues(alpha: 0.08) : AppTheme.stupaGoldLight,
                border: Border.all(
                  color: isVerified ? AppTheme.successGreen.withValues(alpha: 0.35) : AppTheme.stupaGoldBorder,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      isVerified ? Icons.verified_user_rounded : Icons.warning_amber_rounded,
                      color: isVerified ? AppTheme.successGreen : AppTheme.stupaGoldDark,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isVerified ? 'Medical Profile Verified' : 'Review Needed Before Race Day',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.obsidianHeadings,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isVerified
                                ? 'Your emergency contact and blood group are confirmed for course medical responders.'
                                : 'Please verify your blood group, emergency contact, and any medical conditions, then tap Save.',
                            style: const TextStyle(fontSize: 12, color: AppTheme.charcoalBody, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              if (_error != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.crimsonSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.crimsonBorder),
                  ),
                  child: Text(_error!, style: const TextStyle(fontSize: 12, color: AppTheme.errorRed)),
                ),
                const SizedBox(height: 14),
              ],

              StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Course Responder Details',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                    ),
                    const SizedBox(height: 14),
                    LabeledDropdown(
                      label: 'Blood Group',
                      value: _bloodGroup,
                      items: AppConstants.bloodGroups,
                      onChanged: (v) => setState(() => _bloodGroup = v),
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _nameCtrl,
                      label: 'Emergency Contact Name',
                      validator: (v) => (v ?? '').trim().length < 2 ? 'Enter full contact name' : null,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _relationCtrl,
                      label: 'Relation (e.g. Spouse, Parent, Friend)',
                      validator: (v) => (v ?? '').trim().isEmpty ? 'Enter relationship' : null,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _phoneCtrl,
                      label: 'Emergency Mobile (10 digits)',
                      keyboardType: TextInputType.phone,
                      validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch((v ?? '').trim())
                          ? null
                          : 'Enter valid 10-digit Indian mobile',
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      controller: _notesCtrl,
                      label: 'Allergies / Medical Conditions (Optional)',
                      hint: 'e.g. Asthma, peanut allergy, none',
                      maxLines: 3,
                    ),
                    const SizedBox(height: 20),
                    CustomButton(
                      text: 'Confirm & Save Medical Details',
                      icon: Icons.check_circle_outline_rounded,
                      width: double.infinity,
                      isLoading: _saving,
                      onPressed: _saveMedical,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
