import 'package:flutter/material.dart';
import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/labeled_dropdown.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../support/support_tickets_screen.dart';
import 'digital_bib_screen.dart';
import 'runner_payment_screen.dart';
import 'runner_registration_wizard.dart';

class RunnerDashboardScreen extends StatefulWidget {
  const RunnerDashboardScreen({super.key});

  @override
  State<RunnerDashboardScreen> createState() => _RunnerDashboardScreenState();
}

class _RunnerDashboardScreenState extends State<RunnerDashboardScreen> {
  RunnerRegistration? _registration;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchRunnerProfile();
  }

  Future<void> _fetchRunnerProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final reg = await ApiClient().getRunnerMe();
      setState(() {
        _registration = reg;
      });
    } on ApiException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'Failed to load registration details.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Runner Hub'),
        actions: [
          IconButton(
            tooltip: 'Help & Support',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SupportTicketsScreen(userRole: ApiRole.RUNNER)),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchRunnerProfile,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : _registration == null
              ? _buildNotRegisteredView()
              : _buildDashboardContent(),
    );
  }

  Widget _buildNotRegisteredView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppTheme.crimsonSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.directions_run_rounded, size: 56, color: AppTheme.crimsonPrimary),
            ),
            const SizedBox(height: 24),
            Text(
              _errorMessage ?? 'No Runner Registration Found',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'You have not registered for any race category yet. Register now to secure your bib and race kit!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppTheme.slateMuted, height: 1.4),
            ),
            const SizedBox(height: 28),
            CustomButton(
              text: 'Register as Runner',
              width: double.infinity,
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const RunnerRegistrationWizard()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardContent() {
    final reg = _registration!;
    final bibDisplay = reg.bibNumber ?? 'PENDING ALLOTMENT';
    final hasKit = reg.kitCollectedAt != null;
    final isPaid = reg.paymentStatus == 'CONFIRMED';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Payment Pending Action Card (when registration is awaiting payment)
          if (!isPaid) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.crimsonSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.crimsonBorder, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.payment_rounded, color: AppTheme.crimsonPrimary, size: 22),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Payment Pending — Action Required',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.crimsonPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Complete your payment of ₹${reg.netAmount} (GST inclusive) via Razorpay to confirm your race entry and unlock your Expo QR Pass.',
                    style: const TextStyle(fontSize: 13, color: AppTheme.charcoalBody, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  CustomButton(
                    text: 'Pay ₹${reg.netAmount} Now',
                    icon: Icons.lock_open_rounded,
                    width: double.infinity,
                    onPressed: () async {
                      final paid = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(builder: (_) => RunnerPaymentScreen(registration: reg)),
                      );
                      if (paid == true) _fetchRunnerProfile();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          // Official Digital Bib Showcase Card
          Hero(
            tag: 'runner_bib_card_${reg.registrationNumber}',
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF111827), Color(0xFF1F2937)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    MetricBadge(
                      label: reg.distance,
                      variant: BadgeVariant.primary,
                    ),
                    Text(
                      'REG #${reg.registrationNumber}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Center(
                  child: Column(
                    children: [
                      const Text(
                        'OFFICIAL BIB NUMBER',
                        style: TextStyle(
                          color: AppTheme.stupaGold,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bibDisplay,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reg.bibName,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                CustomButton(
                  text: isPaid ? 'View Official Digital Bib & QR' : 'View Digital Bib (QR Locked)',
                  icon: isPaid ? Icons.qr_code_2_rounded : Icons.lock_outline_rounded,
                  variant: ButtonVariant.secondary,
                  width: double.infinity,
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DigitalBibScreen(registration: reg),
                      ),
                    );
                    _fetchRunnerProfile();
                  },
                ),
              ],
            ),
          ),
            ),
          ),
          const SizedBox(height: 16),

          // Race Day Operations Status
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Race Day Logistics',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _openEditProfileDialog(reg),
                      icon: const Icon(Icons.edit_outlined, size: 16, color: AppTheme.crimsonPrimary),
                      label: const Text(
                        'Edit Profile',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                      ),
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoTile(
                        'Start Wave',
                        reg.startWave ?? 'Wave A (05:30 AM)',
                        Icons.waves_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildInfoTile(
                        'Race Kit',
                        hasKit ? 'Collected' : 'Pending Expo Pickup',
                        Icons.inventory_2_outlined,
                        color: hasKit ? AppTheme.successGreen : AppTheme.warningOrange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildInfoTile(
                        'T-Shirt Size',
                        reg.tshirtSize,
                        Icons.checkroom_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildInfoTile(
                        'Blood Group',
                        reg.bloodGroup,
                        Icons.bloodtype_rounded,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Emergency Contact Card
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Emergency Contact',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _openEditMedicalDialog(reg),
                      icon: const Icon(Icons.edit_outlined, size: 16, color: AppTheme.crimsonPrimary),
                      label: const Text(
                        'Edit Medical',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                      ),
                      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${reg.emergencyName} (${reg.emergencyRelation})',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  reg.emergencyPhone,
                  style: const TextStyle(fontSize: 13, color: AppTheme.slateMuted),
                ),
                if (reg.medicalNotes != null && reg.medicalNotes!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Medical Notes: ${reg.medicalNotes}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Race Results & Splits Section (if published)
          if (reg.result != null) ...[
            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Official Race Timing',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.obsidianHeadings,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildTimingBlock('Net Chip Time', reg.result!.formatSeconds(reg.result!.netTimeSeconds)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildTimingBlock('Gun Time', reg.result!.formatSeconds(reg.result!.gunTimeSeconds)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildRankBadge('Overall', '#${reg.result!.overallRank ?? '--'}'),
                      _buildRankBadge('Gender', '#${reg.result!.genderRank ?? '--'}'),
                      _buildRankBadge('Category', '#${reg.result!.categoryRank ?? '--'}'),
                    ],
                  ),
                  if (reg.result!.splits.isNotEmpty) ...[
                    const Divider(height: 24),
                    const Text(
                      'Checkpoint Splits',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                    ),
                    const SizedBox(height: 8),
                    ...reg.result!.splits.map(
                      (s) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${s.label} (${s.distanceKm.toStringAsFixed(1)} km)',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.charcoalBody),
                            ),
                            Text(
                              s.formattedTime,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            StatusCard(
              backgroundColor: AppTheme.warmHeritage,
              border: Border.all(color: AppTheme.stupaGoldBorder),
              child: const Row(
                children: [
                  Icon(Icons.timer_outlined, color: AppTheme.stupaGoldDark, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Timing Splits & Chip Tracking',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'RFID checkpoints along the course will publish live split times on race morning.',
                          style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoTile(String label, String value, IconData icon, {Color? color}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color ?? AppTheme.slateMuted),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.slateMuted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color ?? AppTheme.obsidianHeadings,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimingBlock(String label, String time) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.crimsonSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.crimsonBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.crimsonPrimary)),
          const SizedBox(height: 4),
          Text(time, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.crimsonPrimary)),
        ],
      ),
    );
  }

  Widget _buildRankBadge(String label, String rank) {
    return Column(
      children: [
        Text(rank, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted)),
      ],
    );
  }

  Future<void> _openEditProfileDialog(RunnerRegistration reg) async {
    final firstCtrl = TextEditingController(text: reg.firstName);
    final lastCtrl = TextEditingController(text: reg.lastName);
    final phoneCtrl = TextEditingController(text: reg.phone);
    final bibCtrl = TextEditingController(text: reg.bibName);
    final cityCtrl = TextEditingController(text: reg.city);
    final stateCtrl = TextEditingController(text: reg.state);
    final pinCtrl = TextEditingController(text: reg.pincode);
    final clubCtrl = TextEditingController(text: reg.runningClub ?? '');
    const sizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL'];
    String tshirt = sizes.contains(reg.tshirtSize) ? reg.tshirtSize : 'L';
    final formKey = GlobalKey<FormState>();
    String? err;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Edit Athlete Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  if (err != null) ...[
                    Text(err!, style: const TextStyle(color: AppTheme.errorRed, fontSize: 12)),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: firstCtrl,
                          label: 'First Name',
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Min 2 chars' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: lastCtrl,
                          label: 'Last Name',
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Min 2 chars' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: phoneCtrl,
                    label: 'Mobile (10 digits)',
                    keyboardType: TextInputType.phone,
                    validator: (v) => RegExp(r'^\d{10}$').hasMatch((v ?? '').trim()) ? null : '10 digits required',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: bibCtrl,
                          label: 'Bib Name',
                          validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LabeledDropdown(
                          label: 'T-Shirt Size',
                          value: tshirt,
                          items: sizes,
                          onChanged: (v) => setSheetState(() => tshirt = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: cityCtrl,
                          label: 'City',
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: stateCtrl,
                          label: 'State',
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: pinCtrl,
                          label: 'Pincode',
                          keyboardType: TextInputType.number,
                          validator: (v) => RegExp(r'^\d{6}$').hasMatch((v ?? '').trim()) ? null : '6 digits',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: clubCtrl,
                          label: 'Running Club (Optional)',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  CustomButton(
                    text: 'Save Athlete Profile',
                    isLoading: saving,
                    width: double.infinity,
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      setSheetState(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        final updated = await ApiClient().updateRunnerProfile({
                          'firstName': firstCtrl.text.trim(),
                          'lastName': lastCtrl.text.trim(),
                          'phone': phoneCtrl.text.trim(),
                          'bibName': bibCtrl.text.trim().toUpperCase(),
                          'tshirtSize': tshirt,
                          'city': cityCtrl.text.trim(),
                          'state': stateCtrl.text.trim(),
                          'pincode': pinCtrl.text.trim(),
                          if (clubCtrl.text.trim().isNotEmpty) 'runningClub': clubCtrl.text.trim(),
                        });
                        if (mounted) {
                          setState(() => _registration = updated);
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Athlete profile updated!')),
                          );
                        }
                      } catch (e) {
                        setSheetState(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditMedicalDialog(RunnerRegistration reg) async {
    final nameCtrl = TextEditingController(text: reg.emergencyName);
    final relCtrl = TextEditingController(text: reg.emergencyRelation);
    final phoneCtrl = TextEditingController(text: reg.emergencyPhone);
    final notesCtrl = TextEditingController(text: reg.medicalNotes ?? '');
    String blood = AppConstants.bloodGroups.contains(reg.bloodGroup) ? reg.bloodGroup : 'B+';
    final formKey = GlobalKey<FormState>();
    String? err;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Edit Emergency & Medical', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  if (err != null) ...[
                    Text(err!, style: const TextStyle(color: AppTheme.errorRed, fontSize: 12)),
                    const SizedBox(height: 8),
                  ],
                  CustomTextField(
                    controller: nameCtrl,
                    label: 'Emergency Contact Name',
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Min 2 chars' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: relCtrl,
                          label: 'Relation',
                          validator: (v) => (v ?? '').trim().length < 2 ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LabeledDropdown(
                          label: 'Blood Group',
                          value: blood,
                          items: AppConstants.bloodGroups,
                          onChanged: (v) => setSheetState(() => blood = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: phoneCtrl,
                    label: 'Emergency Phone (10 digits)',
                    keyboardType: TextInputType.phone,
                    validator: (v) => RegExp(r'^\d{10}$').hasMatch((v ?? '').trim()) ? null : '10 digits required',
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    controller: notesCtrl,
                    label: 'Medical Notes / Allergies (Optional)',
                    maxLines: 2,
                  ),
                  const SizedBox(height: 18),
                  CustomButton(
                    text: 'Save Medical Info',
                    isLoading: saving,
                    width: double.infinity,
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      setSheetState(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        final updated = await ApiClient().updateRunnerMedical({
                          'emergencyName': nameCtrl.text.trim(),
                          'emergencyRelation': relCtrl.text.trim(),
                          'emergencyPhone': phoneCtrl.text.trim(),
                          'bloodGroup': blood,
                          if (notesCtrl.text.trim().isNotEmpty) 'medicalNotes': notesCtrl.text.trim(),
                        });
                        if (mounted) {
                          setState(() => _registration = updated);
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Medical & emergency details updated!')),
                          );
                        }
                      } catch (e) {
                        setSheetState(() {
                          saving = false;
                          err = e.toString();
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
