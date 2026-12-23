import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/registration_kit.dart';

/// Website /dashboard/runner/medical: safety guidance, read-only profile with "Edit details".
class RunnerMedicalScreen extends StatefulWidget {
  final RunnerRegistration registration;
  const RunnerMedicalScreen({super.key, required this.registration});

  @override
  State<RunnerMedicalScreen> createState() => _RunnerMedicalScreenState();
}

class _RunnerMedicalScreenState extends State<RunnerMedicalScreen> {
  static const _relations = [
    'Parent',
    'Spouse',
    'Sibling',
    'Relative',
    'Friend',
    'Coach',
    'Other',
  ];
  final _formKey = GlobalKey<FormState>();
  late RunnerRegistration _reg = widget.registration;
  late final _name = TextEditingController(text: _reg.emergencyName);
  late final _phone = TextEditingController(text: _reg.emergencyPhone);
  late final _notes = TextEditingController(text: _reg.medicalNotes ?? '');
  late String _relation = _relations.contains(_reg.emergencyRelation)
      ? _reg.emergencyRelation
      : 'Other';
  late String _blood = AppConstants.bloodGroups.contains(_reg.bloodGroup)
      ? _reg.bloodGroup
      : 'O+';
  bool _editing = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final updated = await ApiClient().updateRunnerMedical({
        'emergencyName': _name.text.trim(),
        'emergencyRelation': _relation,
        'emergencyPhone': _phone.text.trim(),
        'bloodGroup': _blood,
        if (_notes.text.trim().isNotEmpty) 'medicalNotes': _notes.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _reg = updated;
        _editing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Medical & emergency details saved. Your bib pass QR is updated.',
          ),
        ),
      );
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Could not save your details. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_reg);
      },
      child: Scaffold(
        backgroundColor: AppTheme.baseCanvas,
        appBar: AppBar(title: const Text('Medical Profile')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Medical & Emergency Safety Profile',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Vital athletic safety profile utilized by race-day medics, on-course ambulance dispatchers, and triage stations.',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.slateMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            RegCard(
              color: AppTheme.crimsonSoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Row(
                    children: [
                      Icon(
                        Icons.local_hospital_outlined,
                        size: 18,
                        color: AppTheme.crimsonPrimary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'On-Course Medical Desk',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  _Tip(
                    Icons.bloodtype_outlined,
                    'Blood Group Accuracy',
                    'Crucial for emergency blood bank matching during acute trauma or severe dehydration.',
                  ),
                  _Tip(
                    Icons.phone_in_talk_outlined,
                    'Reachable Contact',
                    'Provide a guardian, spouse, or friend who will be answering calls throughout race morning.',
                  ),
                  _Tip(
                    Icons.medication_outlined,
                    'Medical Notes & Allergies',
                    'Note any medications (e.g., insulin, inhaler), cardiac history, or known drug allergies.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) RegErrorBanner(_error!),
            RegCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Editable Medical & Emergency Information',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (_reg.medicalUpdatedAt == null && !_editing)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.stupaGoldLight,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Action Recommended',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.stupaGoldDark,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Verify and edit your safety details in real-time. Any updates update your digital bib pass QR and the paramedic dispatch registry immediately.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                      height: 1.4,
                    ),
                  ),
                  const Divider(height: 24),
                  _editing ? _form() : _view(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _view() {
    Widget row(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              l,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.slateMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row('Blood group', _reg.bloodGroup),
        row(
          'Emergency contact',
          '${_reg.emergencyName} (${_reg.emergencyRelation})',
        ),
        row('Emergency mobile', '+91 ${_reg.emergencyPhone}'),
        row(
          'Medical notes',
          (_reg.medicalNotes ?? '').trim().isEmpty
              ? 'None declared'
              : _reg.medicalNotes!.trim(),
        ),
        const SizedBox(height: 4),
        const Row(
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 13,
              color: AppTheme.slateMuted,
            ),
            SizedBox(width: 4),
            Text(
              'Shared only with race medical staff.',
              style: TextStyle(fontSize: 11.5, color: AppTheme.slateMuted),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _editing = true),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit details'),
          ),
        ),
      ],
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const RegLabel('Blood group *'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in AppConstants.bloodGroups)
                ChoiceChip(
                  label: Text(g),
                  selected: _blood == g,
                  onSelected: (_) => setState(() => _blood = g),
                ),
            ],
          ),
          const SizedBox(height: 16),
          CustomTextField(
            controller: _name,
            label: 'Emergency contact name *',
            validator: (v) => (v ?? '').trim().length < 2
                ? 'Enter at least 2 characters'
                : null,
          ),
          const SizedBox(height: 14),
          RegDropdown(
            label: 'Relationship *',
            value: _relation,
            items: _relations,
            onChanged: (v) => setState(() => _relation = v),
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: _phone,
            label: 'Emergency mobile (+91) *',
            keyboardType: TextInputType.phone,
            maxLength: 10,
            validator: (v) => RegExp(r'^\d{10}$').hasMatch((v ?? '').trim())
                ? null
                : 'Emergency mobile must be 10 digits',
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: _notes,
            label: 'Medical notes, allergies or conditions (optional)',
            hint: 'e.g. Asthma, Penicillin allergy. Leave blank if none.',
            maxLines: 3,
            textInputAction: TextInputAction.newline,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () => setState(() => _editing = false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save details'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _Tip(this.icon, this.title, this.body);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.crimsonPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.charcoalBody,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
