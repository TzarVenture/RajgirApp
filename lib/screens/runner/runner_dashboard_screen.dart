import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import '../support/support_tickets_screen.dart';
import 'digital_bib_screen.dart';
import 'runner_invoice_screen.dart';
import 'runner_medical_screen.dart';
import 'runner_payment_screen.dart';
import 'runner_profile_screen.dart';
import 'runner_registration_wizard.dart';
import 'runner_splits_screen.dart';
import 'runner_training_screen.dart';

class RunnerDashboardScreen extends StatefulWidget {
  const RunnerDashboardScreen({super.key});

  @override
  State<RunnerDashboardScreen> createState() => _RunnerDashboardScreenState();
}

class _RunnerDashboardScreenState extends State<RunnerDashboardScreen> {
  RunnerRegistration? _registration;
  bool _raceNotChosen = false;
  bool _isLoading = true;
  String? _errorMessage;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  List<Map<String, dynamic>> _myAppeals = const [];
  String? _selectedDraftDistance;
  bool _choosingRace = false;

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
      final status = await ApiClient().getRunnerMeStatus();
      List<RaceCategory> cats = _categories;
      List<Map<String, dynamic>> appeals = const [];
      if (status.raceNotChosen) {
        try {
          final live = await ApiClient().getPublicEvents();
          if (live.isNotEmpty) cats = live;
        } catch (_) {}
        try {
          appeals = await ApiClient().getMyAppeals();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _registration = status.registration;
          _raceNotChosen = status.raceNotChosen;
          _categories = cats;
          _myAppeals = appeals;
          if (_selectedDraftDistance == null && cats.isNotEmpty) {
            final openCat = cats.where((c) => !c.isClosed && !c.isNotYetOpen && !c.isSoldOut).toList();
            if (openCat.isNotEmpty) _selectedDraftDistance = openCat.first.distance;
          }
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (_) {
      if (mounted) setState(() => _errorMessage = 'Failed to load registration details.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
            tooltip: 'Quick Helpdesk',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: _openSupport,
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchRunnerProfile,
          ),
        ],
      ),
      floatingActionButton: _registration == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _openSupport,
              backgroundColor: AppTheme.obsidianHeadings,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.support_agent_rounded, size: 20),
              label: const Text('Quick Helpdesk', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : _raceNotChosen
              ? RefreshIndicator(
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _fetchRunnerProfile,
                  child: _buildChooseRaceView(),
                )
              : _registration == null
                  ? _buildNotRegisteredView()
                  : RefreshIndicator(
                      color: AppTheme.crimsonPrimary,
                      onRefresh: _fetchRunnerProfile,
                      child: _buildOverviewHub(_registration!),
                    ),
    );
  }

  void _openSupport() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SupportTicketsScreen(userRole: ApiRole.RUNNER)),
    );
  }

  Future<void> _openAndRefresh(Widget screen) async {
    final result = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (result is RunnerRegistration && mounted) {
      setState(() => _registration = result);
    } else {
      _fetchRunnerProfile();
    }
  }

  Widget _buildNotRegisteredView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: AppTheme.crimsonSoft, shape: BoxShape.circle),
              child: const Icon(Icons.directions_run_rounded, size: 56, color: AppTheme.crimsonPrimary),
            ),
            const SizedBox(height: 24),
            Text(
              _errorMessage ?? 'No Runner Registration Found',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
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

  Widget _buildChooseRaceView() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StatusCard(
            backgroundColor: AppTheme.stupaGoldLight,
            border: Border.all(color: AppTheme.stupaGoldBorder),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.directions_run_rounded, color: AppTheme.stupaGoldDark, size: 24),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile Saved — Pick Your Race Category',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Select an open race category below to confirm your entry and proceed to payment, or submit a late-entry appeal for a closed race.',
                        style: TextStyle(fontSize: 12, color: AppTheme.charcoalBody, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ..._categories.map((cat) {
            final closed = cat.isClosed || cat.isNotYetOpen || cat.isSoldOut;
            final selected = !closed && _selectedDraftDistance == cat.distance;
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              child: StatusCard(
                onTap: closed ? null : () => setState(() => _selectedDraftDistance = cat.distance),
                backgroundColor: selected ? AppTheme.crimsonSoft : Colors.white,
                border: Border.all(
                  color: selected ? AppTheme.crimsonPrimary : AppTheme.borderLight,
                  width: selected ? 1.8 : 1,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!closed)
                          Radio<String>(
                            value: cat.distance,
                            groupValue: _selectedDraftDistance,
                            activeColor: AppTheme.crimsonPrimary,
                            onChanged: (v) => setState(() => _selectedDraftDistance = v),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${cat.distance} · ${cat.title}',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                              ),
                              if (cat.terrain != null && cat.terrain!.isNotEmpty)
                                Text(cat.terrain!, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                            ],
                          ),
                        ),
                        Text(
                          '₹${cat.fee}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.crimsonPrimary),
                        ),
                      ],
                    ),
                    if (cat.isClosed && cat.id != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Registration Closed', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.errorRed)),
                          TextButton(
                            onPressed: () => _openAppealDialog(cat),
                            child: const Text('Appeal for Late Entry →'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          CustomButton(
            text: _selectedDraftDistance == null
                ? 'No Open Race Selected'
                : 'Confirm $_selectedDraftDistance & Continue',
            width: double.infinity,
            isLoading: _choosingRace,
            onPressed: (_selectedDraftDistance == null || _choosingRace) ? null : _chooseSelectedRace,
          ),
          if (_myAppeals.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'My Late-Entry Appeals',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            const SizedBox(height: 10),
            ..._myAppeals.map((a) {
              final status = a['status'] as String? ?? 'PENDING';
              final cat = a['category'] as Map<String, dynamic>?;
              final dist = cat?['distance'] as String? ?? '';
              final title = cat?['title'] as String? ?? 'Race Category';
              final reason = a['reason'] as String? ?? '';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                child: StatusCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text('$dist $title'.trim(), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                          ),
                          _badge(
                            status,
                            status == 'APPROVED'
                                ? AppTheme.successGreen.withValues(alpha: 0.12)
                                : status == 'REJECTED'
                                    ? AppTheme.crimsonSoft
                                    : AppTheme.stupaGoldLight,
                            status == 'APPROVED'
                                ? AppTheme.successGreen
                                : status == 'REJECTED'
                                    ? AppTheme.crimsonPrimary
                                    : AppTheme.stupaGoldDark,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(reason, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Future<void> _chooseSelectedRace() async {
    final distance = _selectedDraftDistance;
    if (distance == null) return;
    setState(() => _choosingRace = true);
    try {
      final reg = await ApiClient().chooseRace(categoryDistance: distance);
      if (!mounted) return;
      if (reg.paymentStatus != 'CONFIRMED') {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RunnerPaymentScreen(registration: reg)),
        );
      }
      _fetchRunnerProfile();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppTheme.errorRed),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not select race category.'), backgroundColor: AppTheme.errorRed),
        );
      }
    } finally {
      if (mounted) setState(() => _choosingRace = false);
    }
  }

  Future<void> _openAppealDialog(RaceCategory cat) async {
    if (cat.id == null) return;
    final reasonCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: Text('Late-Entry Appeal (${cat.distance})'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: reasonCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason for late entry',
                hintText: 'Explain briefly why you missed the deadline (min 5 chars)',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v ?? '').trim().length < 5 ? 'Enter at least 5 characters' : null,
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.crimsonPrimary, foregroundColor: Colors.white),
              onPressed: submitting
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDlgState(() => submitting = true);
                      try {
                        await ApiClient().submitMyAppeal(categoryId: cat.id!, reason: reasonCtrl.text);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text('Late-entry appeal submitted!'),
                              backgroundColor: AppTheme.successGreen,
                            ),
                          );
                          _fetchRunnerProfile();
                        }
                      } on ApiException catch (e) {
                        setDlgState(() => submitting = false);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(content: Text(e.message), backgroundColor: AppTheme.errorRed),
                          );
                        }
                      }
                    },
              child: Text(submitting ? 'Submitting...' : 'Submit Appeal'),
            ),
          ],
        ),
      ),
    );
    reasonCtrl.dispose();
  }

  Widget _buildOverviewHub(RunnerRegistration reg) {
    final ops = RunnerCategoryOps.fromRegistration(reg);
    final isPaid = reg.paymentStatus == 'CONFIRMED';
    final cert = CertificateInfo.evaluate(reg, ops);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isPaid) ...[
            _buildPaymentPendingBanner(reg),
            const SizedBox(height: 16),
          ],
          _buildHeroProfileCard(reg, ops, isPaid),
          const SizedBox(height: 24),
          _buildRunnerHubSections(reg, ops, cert),
          const SizedBox(height: 24),
          _buildTodoListCard(reg, ops, isPaid, cert),
          const SizedBox(height: 16),
          _buildProvisionalScheduleNotice(),
          const SizedBox(height: 16),
          _buildSubmissionRecordTile(reg),
        ],
      ),
    );
  }

  Widget _buildPaymentPendingBanner(RunnerRegistration reg) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.crimsonSoft,
        borderRadius: BorderRadius.circular(16),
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
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Complete your payment of ₹${reg.netAmount} (GST inclusive) to confirm your race entry and unlock your Expo QR Pass.',
            style: const TextStyle(fontSize: 13, color: AppTheme.charcoalBody, height: 1.4),
          ),
          const SizedBox(height: 12),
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
    );
  }

  Widget _buildHeroProfileCard(RunnerRegistration reg, RunnerCategoryOps ops, bool isPaid) {
    final initials = '${reg.firstName.isNotEmpty ? reg.firstName[0] : ''}${reg.lastName.isNotEmpty ? reg.lastName[0] : ''}'.toUpperCase();
    final targetSec = ops.targetFinishSeconds(reg.estimatedFinishTime);
    final ageGroup = ops.ageGroupFor(reg);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 6, width: double.infinity, color: ops.bibColor),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Identity Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: ops.bibColor,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials.isEmpty ? 'RM' : initials,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ops.bibInk),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _badge('${reg.distance} ${reg.raceTitle}', AppTheme.crimsonSoft, AppTheme.crimsonPrimary),
                              _badge(
                                ops.isTimed ? 'Chip Timed' : 'Non-Timed',
                                ops.isTimed ? const Color(0xFFEFF6FF) : AppTheme.inputFill,
                                ops.isTimed ? const Color(0xFF1D4ED8) : AppTheme.slateMuted,
                              ),
                              _badge(
                                isPaid ? 'Entry confirmed' : 'Payment pending',
                                isPaid ? AppTheme.successGreen.withValues(alpha: 0.12) : AppTheme.stupaGoldLight,
                                isPaid ? AppTheme.successGreen : AppTheme.stupaGoldDark,
                                icon: isPaid ? Icons.check_circle_outline_rounded : Icons.schedule_rounded,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            reg.fullName,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.obsidianHeadings,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${reg.gender}, ${reg.ageOnRaceDay} on race day | ${reg.city}, ${reg.state}'
                            '${reg.runningClub != null && reg.runningClub!.isNotEmpty ? " | ${reg.runningClub}" : ""}',
                            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Quick Access Action Buttons (responsive Wrap)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _quickActionButton(
                      label: 'Digital Bib Pass',
                      icon: Icons.badge_outlined,
                      isPrimary: true,
                      onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
                    ),
                    _quickActionButton(
                      label: 'Race & Splits',
                      icon: Icons.timer_outlined,
                      onTap: () => _openAndRefresh(RunnerSplitsScreen(registration: reg)),
                    ),
                    _quickActionButton(
                      label: 'Medical Info',
                      icon: Icons.medical_information_outlined,
                      onTap: () => _openAndRefresh(RunnerMedicalScreen(registration: reg)),
                    ),
                    _quickActionButton(
                      label: 'Tax Invoice',
                      icon: Icons.receipt_long_outlined,
                      onTap: () => _openAndRefresh(RunnerInvoiceScreen(registration: reg)),
                    ),
                    _quickActionButton(
                      label: 'My Profile',
                      icon: Icons.person_outline_rounded,
                      onTap: () => _openAndRefresh(RunnerProfileScreen(registration: reg)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Responsive Telemetry Tiles (2 cols on phones, 3 cols on tablets)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 600 ? 3 : 2;
                    final spacing = 10.0;
                    final tileWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                    final tiles = [
                      _telemetryTile(
                        label: 'Registration no.',
                        value: reg.registrationNumber,
                        hint: 'Since ${_shortDate(reg.createdAt)}',
                        monospace: true,
                      ),
                      _telemetryTile(
                        label: 'Bib number',
                        value: reg.bibNumber ?? 'To be allotted',
                        hint: reg.bibNumber != null ? 'Printed on your bib' : 'Allotted before the expo',
                      ),
                      _telemetryTile(
                        label: 'Age group',
                        value: ageGroup,
                        hint: 'Used for category rankings',
                      ),
                      _telemetryTile(
                        label: 'Gun start',
                        value: ops.formattedStartTime,
                        hint: 'Race-day flag-off (IST)',
                      ),
                      _telemetryTile(
                        label: 'Expected finish',
                        value: targetSec != null ? ops.formatDuration(targetSec) : '-',
                        hint: targetSec != null
                            ? 'Target pace ${ops.targetPaceLabel(targetSec)}'
                            : (ops.isTimed ? 'Not provided' : 'Non-timed run'),
                      ),
                      _telemetryTile(
                        label: 'Cut-off',
                        value: ops.formattedCutoff,
                        hint: 'Course closes ${ops.courseClosesClock}',
                      ),
                    ];

                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: tiles
                          .map((tile) => SizedBox(width: tileWidth, child: tile))
                          .toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRunnerHubSections(RunnerRegistration reg, RunnerCategoryOps ops, CertificateInfo cert) {
    final medicalVerified = reg.medicalUpdatedAt != null;

    final cards = [
      _ModuleCardData(
        title: 'Digital Bib Pass & Kit Pickup',
        description: 'Verified QR pass, expo schedule, venue details, and mandatory documents.',
        cta: 'Open Bib Pass',
        badge: reg.bibNumber != null ? 'Bib #${reg.bibNumber}' : 'Pending Allotment',
        badgeBg: reg.bibNumber != null ? AppTheme.crimsonSoft : AppTheme.inputFill,
        badgeFg: reg.bibNumber != null ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
        icon: Icons.badge_outlined,
        iconBg: AppTheme.crimsonSoft,
        iconFg: AppTheme.crimsonPrimary,
        onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Race Day & Checkpoint Splits',
        description: 'Live countdown to gun time, course specifications, and RFID checkpoint splits.',
        cta: 'View Splits Matrix',
        badge: ops.isTimed ? 'RFID Chip Timed' : 'Fun Run',
        badgeBg: ops.isTimed ? const Color(0xFFEFF6FF) : AppTheme.inputFill,
        badgeFg: ops.isTimed ? const Color(0xFF1D4ED8) : AppTheme.slateMuted,
        icon: Icons.timer_outlined,
        iconBg: const Color(0xFFEFF6FF),
        iconFg: const Color(0xFF2563EB),
        onTap: () => _openAndRefresh(RunnerSplitsScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Medical & Emergency Profile',
        description: 'Editable emergency profile for course medical responders: blood group, phone, conditions.',
        cta: 'Manage Medical Details',
        badge: medicalVerified ? 'Verified' : 'Review Needed',
        badgeBg: medicalVerified ? AppTheme.successGreen.withValues(alpha: 0.12) : AppTheme.stupaGoldLight,
        badgeFg: medicalVerified ? AppTheme.successGreen : AppTheme.stupaGoldDark,
        icon: Icons.shield_outlined,
        iconBg: AppTheme.crimsonSoft,
        iconFg: AppTheme.crimsonPrimary,
        onTap: () => _openAndRefresh(RunnerMedicalScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Weekly Training Progression',
        description: 'Periodized weekly mileage build-up, weekend long runs, and taper for ${reg.distance}.',
        cta: 'Explore Training Plan',
        badge: '${ops.planWeeks} Weeks Plan',
        badgeBg: AppTheme.inputFill,
        badgeFg: AppTheme.slateMuted,
        icon: Icons.directions_run_rounded,
        iconBg: const Color(0xFFECFDF5),
        iconFg: const Color(0xFF059669),
        onTap: () => _openAndRefresh(RunnerTrainingScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'GST Invoice & Certificate',
        description: 'Official payment receipt, GST breakdown, and verified finisher certificate.',
        cta: 'View Invoice & Certificate',
        badge: cert.available ? 'Certificate Ready' : 'Invoice Available',
        badgeBg: cert.available ? AppTheme.successGreen.withValues(alpha: 0.12) : AppTheme.inputFill,
        badgeFg: cert.available ? AppTheme.successGreen : AppTheme.slateMuted,
        icon: Icons.receipt_long_outlined,
        iconBg: const Color(0xFFF5F3FF),
        iconFg: const Color(0xFF7C3AED),
        onTap: () => _openAndRefresh(RunnerInvoiceScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Profile & Account Settings',
        description: 'View & edit personal details, bib name, T-shirt size, and update password.',
        cta: 'Manage Profile & Security',
        badge: 'Athlete Profile',
        badgeBg: AppTheme.crimsonSoft,
        badgeFg: AppTheme.crimsonPrimary,
        icon: Icons.person_outline_rounded,
        iconBg: AppTheme.stupaGoldLight,
        iconFg: AppTheme.stupaGoldDark,
        onTap: () => _openAndRefresh(RunnerProfileScreen(registration: reg)),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Runner Hub Sections',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
            ),
            Text(
              '6 Dedicated Modules',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.slateMuted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 600 ? 2 : 1;
            const spacing = 12.0;
            final width = (constraints.maxWidth - spacing * (cols - 1)) / cols;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: cards.map((c) => SizedBox(width: width, child: _buildModuleCard(c))).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildModuleCard(_ModuleCardData data) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: data.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: data.iconBg, borderRadius: BorderRadius.circular(10)),
                    child: Icon(data.icon, color: data.iconFg, size: 20),
                  ),
                  _badge(data.badge, data.badgeBg, data.badgeFg),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                data.title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
              ),
              const SizedBox(height: 4),
              Text(
                data.description,
                style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted, height: 1.4),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    data.cta,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_rounded, size: 14, color: AppTheme.crimsonPrimary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTodoListCard(
    RunnerRegistration reg,
    RunnerCategoryOps ops,
    bool isPaid,
    CertificateInfo cert,
  ) {
    final raceOver = ops.isRaceOver;
    final medicalDone = reg.medicalUpdatedAt != null || raceOver;
    final bibDone = reg.bibNumber != null;
    final kitDone = reg.kitCollectedAt != null || raceOver;
    final raceDone = reg.result != null;

    final items = [
      _TodoItemData(
        title: isPaid ? 'Race entry confirmed' : 'Complete your payment',
        detail: isPaid
            ? 'Registration ${reg.registrationNumber} for the ${reg.distance} ${reg.raceTitle}.'
            : 'Your registration is saved but not confirmed until payment is complete.',
        state: isPaid ? _TodoState.done : _TodoState.todo,
        actionLabel: isPaid ? null : 'Pay now',
        onTap: isPaid
            ? null
            : () async {
                final paid = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => RunnerPaymentScreen(registration: reg)),
                );
                if (paid == true) _fetchRunnerProfile();
              },
      ),
      _TodoItemData(
        title: 'Check your medical and emergency details',
        detail: reg.medicalUpdatedAt != null
            ? 'Confirmed. You can update them anytime before race morning.'
            : 'The medical team relies on your blood group, emergency contact and conditions. Check they are correct and save them once.',
        state: medicalDone ? _TodoState.done : _TodoState.todo,
        actionLabel: 'Review details',
        onTap: () => _openAndRefresh(RunnerMedicalScreen(registration: reg)),
      ),
      _TodoItemData(
        title: 'Bib number',
        detail: bibDone
            ? 'Bib #${reg.bibNumber}.'
            : 'The organizers allot bib numbers before the expo. Nothing to do yet.',
        state: bibDone ? _TodoState.done : _TodoState.waiting,
        actionLabel: 'View bib pass',
        onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
      ),
      _TodoItemData(
        title: 'Collect your race kit at the expo',
        detail: reg.kitCollectedAt != null
            ? 'Collected at the expo.'
            : '${RunnerEventInfo.expoVenue}, Fri, 19 Nov and Sat, 20 Nov. No pickup on race morning.',
        state: kitDone ? _TodoState.done : _TodoState.later,
        actionLabel: 'Pickup details',
        onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
      ),
      _TodoItemData(
        title: 'Race day',
        detail: reg.result != null
            ? 'Official result published: ${reg.result!.status == "FINISHED" ? reg.result!.formatSeconds(reg.result!.netTimeSeconds) : reg.result!.status}.'
            : 'Gun time ${ops.formattedStartTime}, ${RunnerEventInfo.raceDateDisplay} at ${RunnerEventInfo.startFinishVenue}.',
        state: raceDone ? _TodoState.done : (raceOver ? _TodoState.waiting : _TodoState.later),
        actionLabel: 'See splits',
        onTap: () => _openAndRefresh(RunnerSplitsScreen(registration: reg)),
      ),
      _TodoItemData(
        title: ops.isTimed ? 'Finisher certificate' : 'Participation certificate',
        detail: cert.available ? 'Ready to view.' : cert.lockedReason,
        state: cert.available ? _TodoState.todo : _TodoState.later,
        actionLabel: cert.available ? 'View certificate' : null,
        onTap: cert.available ? () => _openAndRefresh(RunnerInvoiceScreen(registration: reg)) : null,
      ),
    ];

    final doneCount = items.where((i) => i.state == _TodoState.done).length;
    final todoCount = items.where((i) => i.state == _TodoState.todo).length;

    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Your to-do list',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
              ),
              if (todoCount > 0)
                _badge('$todoCount pending', AppTheme.stupaGoldLight, AppTheme.stupaGoldDark),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$doneCount of ${items.length} steps complete.${todoCount > 0 ? " $todoCount needs your attention." : ""}',
            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 14),
          ...items.map(_buildTodoRow),
        ],
      ),
    );
  }

  Widget _buildTodoRow(_TodoItemData item) {
    final isTodo = item.state == _TodoState.todo;
    final isDone = item.state == _TodoState.done;
    final isWaiting = item.state == _TodoState.waiting;

    final bgColor = isTodo ? AppTheme.stupaGoldLight : Colors.white;
    final borderColor = isTodo ? AppTheme.warningOrange.withValues(alpha: 0.45) : AppTheme.borderLight;
    final icon = isDone
        ? Icons.check_circle_outline_rounded
        : isTodo
            ? Icons.warning_amber_rounded
            : isWaiting
                ? Icons.hourglass_empty_rounded
                : Icons.radio_button_unchecked_rounded;
    final iconColor = isDone
        ? AppTheme.successGreen
        : isTodo
            ? AppTheme.stupaGoldDark
            : isWaiting
                ? const Color(0xFF1D4ED8)
                : AppTheme.coolGrey;
    final chipLabel = isDone
        ? 'Done'
        : isTodo
            ? 'Action needed'
            : isWaiting
                ? 'With organizers'
                : 'Coming up';
    final chipBg = isDone
        ? AppTheme.successGreen.withValues(alpha: 0.12)
        : isTodo
            ? AppTheme.warningOrange.withValues(alpha: 0.18)
            : isWaiting
                ? const Color(0xFFEFF6FF)
                : AppTheme.inputFill;
    final chipFg = isDone
        ? AppTheme.successGreen
        : isTodo
            ? AppTheme.stupaGoldDark
            : isWaiting
                ? const Color(0xFF1D4ED8)
                : AppTheme.slateMuted;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.title,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
              ),
              const SizedBox(width: 8),
              _badge(chipLabel, chipBg, chipFg),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.detail,
                  style: const TextStyle(fontSize: 12, color: AppTheme.charcoalBody, height: 1.4),
                ),
                if (item.actionLabel != null && item.onTap != null) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: item.onTap,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.actionLabel!,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_rounded, size: 13, color: AppTheme.crimsonPrimary),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProvisionalScheduleNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFF1D4ED8), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Provisional race-day schedule',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF1E3A8A)),
                ),
                SizedBox(height: 4),
                Text(
                  'Start times and expo hours are provisional until the official race handbook is published. We will notify you of any change.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF1E40AF), height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmissionRecordTile(RunnerRegistration reg) {
    final addonsText = reg.selectedAddons.isNotEmpty
        ? reg.selectedAddons.map((a) => a.title).join(', ')
        : 'None';

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: const Icon(Icons.assignment_outlined, color: AppTheme.slateMuted, size: 20),
          title: const Text(
            'View Original Registration Submission Record',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings),
          ),
          children: [
            const Divider(height: 16),
            _recordSectionHeader('Athlete Identity'),
            _recordRow('Full name', reg.fullName),
            _recordRow('Name on bib', reg.bibName),
            _recordRow('Date of birth', _shortDate(reg.dateOfBirth)),
            _recordRow('Gender', reg.gender),
            _recordRow('Email', reg.email),
            _recordRow('Mobile', '+91 ${reg.phone}'),
            _recordRow('T-shirt size', reg.tshirtSize),
            const SizedBox(height: 12),
            _recordSectionHeader('Logistics & Compliance'),
            _recordRow('City / State', '${reg.city}, ${reg.state}'),
            _recordRow('Pincode', reg.pincode),
            _recordRow('Country', reg.country ?? 'India'),
            _recordRow('Running club', reg.runningClub ?? 'Independent'),
            _recordRow('Add-ons selected', addonsText),
            _recordRow('Waiver agreed', reg.waiverAgreed ? 'Signed electronically' : 'Not signed'),
          ],
        ),
      ),
    );
  }

  Widget _recordSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary),
        ),
      ),
    );
  }

  Widget _recordRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return Material(
      color: isPrimary ? AppTheme.crimsonPrimary : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: isPrimary ? null : Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: isPrimary ? Colors.white : AppTheme.crimsonPrimary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isPrimary ? Colors.white : AppTheme.obsidianHeadings,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _telemetryTile({
    required String label,
    required String value,
    required String hint,
    bool monospace = false,
  }) {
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
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.slateMuted)),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: monospace ? 13 : 16,
              fontWeight: FontWeight.w800,
              fontFamily: monospace ? 'monospace' : null,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 4),
          Text(hint, style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted)),
        ],
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
        ],
      ),
    );
  }

  String _shortDate(String raw) {
    if (raw.length >= 10) return raw.substring(0, 10);
    return raw;
  }
}

class _ModuleCardData {
  final String title;
  final String description;
  final String cta;
  final String badge;
  final Color badgeBg;
  final Color badgeFg;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final VoidCallback onTap;

  const _ModuleCardData({
    required this.title,
    required this.description,
    required this.cta,
    required this.badge,
    required this.badgeBg,
    required this.badgeFg,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.onTap,
  });
}

enum _TodoState { done, todo, waiting, later }

class _TodoItemData {
  final String title;
  final String detail;
  final _TodoState state;
  final String? actionLabel;
  final VoidCallback? onTap;

  const _TodoItemData({
    required this.title,
    required this.detail,
    required this.state,
    this.actionLabel,
    this.onTap,
  });
}
