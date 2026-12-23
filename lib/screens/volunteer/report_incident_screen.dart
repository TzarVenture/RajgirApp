import 'package:flutter/material.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';

class ReportIncidentScreen extends StatefulWidget {
  final bool sos;
  const ReportIncidentScreen({super.key, this.sos = false});

  @override
  State<ReportIncidentScreen> createState() => _ReportIncidentScreenState();
}

class _ReportIncidentScreenState extends State<ReportIncidentScreen> {
  final _formKey = GlobalKey<FormState>();

  String _selectedType = 'MEDICAL';
  String _selectedSeverity = 'HIGH';
  late bool _isSos = widget.sos;
  final _locationController = TextEditingController(
    text: 'Ratnagiri Base Station',
  );
  final _runnerBibController = TextEditingController();
  final _descriptionController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _locationController.dispose();
    _runnerBibController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final payload = {
        'type': _selectedType,
        'severity': _selectedSeverity,
        'isSos': _isSos,
        'location': _locationController.text.trim(),
        if (_runnerBibController.text.trim().isNotEmpty)
          'runnerBib': _runnerBibController.text.trim().toUpperCase(),
        'description': _descriptionController.text.trim(),
      };

      await ApiClient().reportVolunteerIncident(payload);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Incident reported to Race Control dispatch.'),
          backgroundColor: AppTheme.crimsonPrimary,
        ),
      );

      Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() => _errorMessage = e.message);
    } catch (_) {
      setState(() => _errorMessage = 'Failed to broadcast incident.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Report Incident / SOS')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // SOS Urgent Broadcast Switch
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.crimsonSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.crimsonBorder),
                  ),
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isSos,
                    activeColor: AppTheme.crimsonPrimary,
                    title: const Text(
                      'URGENT SOS (Immediate Dispatch)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    subtitle: const Text(
                      'Triggers loud push notification to medical & ambulance teams.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.charcoalBody,
                      ),
                    ),
                    onChanged: (val) => setState(() => _isSos = val),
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
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        color: AppTheme.crimsonPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                const Text(
                  'Incident Classification',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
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
                      value: _selectedType,
                      items: AppConstants.incidentTypes
                          .map(
                            (t) => DropdownMenuItem(value: t, child: Text(t)),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedType = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'Severity Level',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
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
                      value: _selectedSeverity,
                      items: AppConstants.incidentSeverities
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedSeverity = val);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _locationController,
                  label: 'Course Location / Landmark',
                  hint: 'e.g. KM 14 Water Station, Grid 4B',
                  validator: (v) => v == null || v.isEmpty
                      ? 'Location required for rescue team'
                      : null,
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _runnerBibController,
                  label: 'Runner Bib Number (If applicable)',
                  hint: 'e.g. 21045',
                ),
                const SizedBox(height: 16),

                CustomTextField(
                  controller: _descriptionController,
                  label: 'Incident Description',
                  hint:
                      'Detail what occurred, symptoms, assistance required...',
                  maxLines: 4,
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Description required' : null,
                ),
                const SizedBox(height: 28),

                CustomButton(
                  text: _isSos
                      ? 'BROADCAST SOS ALERT'
                      : 'Submit Incident Report',
                  variant: ButtonVariant.primary,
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
