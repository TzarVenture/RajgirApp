import 'dart:math' as math;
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
import 'runner_choose_race_screen.dart';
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
  List<RunnerRegistration> _allRegistrations = const [];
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
      final status = await ApiClient().getRunnerMeOverview();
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
        final prevRegNo = _registration?.registrationNumber;
        final regs = status.registrations;
        final matched = prevRegNo != null
            ? regs.where((r) => r.registrationNumber == prevRegNo).toList()
            : <RunnerRegistration>[];
        setState(() {
          _allRegistrations = regs;
          _registration = matched.isNotEmpty ? matched.first : status.registration;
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
    final regs = _allRegistrations.isNotEmpty ? _allRegistrations : [reg];
    final paidCount = regs.where((r) => r.paymentStatus == 'CONFIRMED').length;
    final pendingCount = regs.length - paidCount;
    final daysToRace = DateTime.utc(2027, 11, 20, 23, 30)
        .difference(DateTime.now().toUtc())
        .inDays
        .clamp(0, 9999);
    final hasBib = reg.bibNumber != null && reg.bibNumber!.isNotEmpty;
    final hasKit = reg.kitCollectedAt != null && reg.kitCollectedAt!.isNotEmpty;
    final doneSteps = 1 + (isPaid ? 1 : 0) + (hasBib ? 1 : 0) + (hasKit ? 1 : 0);
    final readinessPct = ((doneSteps / 4) * 100).round();

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header: Pills + "Hi, Sam" + Race Switcher
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _badge(reg.raceTitle, AppTheme.crimsonSoft, AppTheme.crimsonPrimary),
              _badge(
                isPaid ? 'Confirmed' : 'Pending',
                isPaid ? const Color(0xFFDCFCE7) : AppTheme.stupaGoldLight,
                isPaid ? AppTheme.successGreen : AppTheme.stupaGoldDark,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Hi, ${reg.firstName.isNotEmpty ? reg.firstName : 'Runner'}',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings, height: 1.1),
          ),
          const SizedBox(height: 4),
          Text(
            'Reg #${reg.registrationNumber} · Gun time ${ops.formattedStartTime} · Sun, 21 Nov, 2027',
            style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
          if (regs.length > 1) ...[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: regs.map((r) {
                  final active = r.registrationNumber == reg.registrationNumber;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(r.distance),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: AppTheme.obsidianHeadings,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: active ? AppTheme.obsidianHeadings : AppTheme.borderLight),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: active ? Colors.white : AppTheme.obsidianHeadings,
                      ),
                      onSelected: (_) => setState(() => _registration = r),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 14),

          // 2. NEXT STEP Banner (red left accent bar)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderLight),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: AppTheme.crimsonPrimary),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'NEXT STEP',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppTheme.crimsonPrimary, letterSpacing: 0.7),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  isPaid ? 'You are all set' : 'Complete your payment',
                                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isPaid
                                      ? 'Gun time ${ops.formattedStartTime}, Sunday, 21 Nov 2027.'
                                      : 'Pay ₹${reg.netAmount} to confirm your ${reg.distance} entry.',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed: () {
                              if (isPaid) {
                                _openAndRefresh(RunnerTrainingScreen(registration: reg));
                              } else {
                                _openAndRefresh(RunnerPaymentScreen(registration: reg));
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.crimsonPrimary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: Text(
                              isPaid ? 'Training plan' : 'Pay ₹${reg.netAmount}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. 2x2 KPI Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.65,
            children: [
              _overviewKpi('RACES BOOKED', '${regs.length}', '$paidCount paid', Icons.flag_outlined),
              _overviewKpi('DAYS TO RACE', '$daysToRace', 'Sun, 21 Nov', Icons.calendar_today_outlined),
              _overviewKpi('BIB NUMBER', hasBib ? reg.bibNumber! : 'Pending', hasBib ? 'Allotted' : 'Collect at expo', Icons.badge_outlined),
              _overviewKpi('PAYMENT STATUS', isPaid ? 'Paid' : 'Pending', reg.distance, Icons.verified_user_outlined),
            ],
          ),
          const SizedBox(height: 14),

          // 4. Race Preparation Journey (4-step 2x2 grid)
          _cardShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Race Preparation Journey',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.35,
                  children: [
                    _journeyStep(1, 'Registered', '${reg.distance} created', true, false),
                    _journeyStep(2, 'Payment', isPaid ? 'Fee confirmed' : 'Payment due', isPaid, !isPaid),
                    _journeyStep(3, 'Bib', hasBib ? '#${reg.bibNumber}' : 'Waiting allotment', hasBib, isPaid && !hasBib),
                    _journeyStep(4, 'Race Day', 'Gun ${ops.formattedStartTime}', hasKit, false),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 5. Race Readiness Progress Card
          _cardShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'RACE READINESS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.slateMuted, letterSpacing: 0.7),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppTheme.inputFill, borderRadius: BorderRadius.circular(10)),
                      child: Text('$readinessPct%', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('$doneSteps', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                    const Text(' / 4', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.slateMuted)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: doneSteps / 4,
                    minHeight: 7,
                    backgroundColor: AppTheme.inputFill,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.crimsonPrimary),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${ops.planWeeks}-week training plan ready for your ${reg.distance}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.slateMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 6. Registrations Overview Donut Chart
          _cardShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Registrations Overview',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    SizedBox(
                      width: 96,
                      height: 96,
                      child: CustomPaint(
                        painter: _DonutChartPainter(
                          paidFraction: regs.isEmpty ? 0 : paidCount / regs.length,
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${regs.length}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                              const Text('RACES', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.slateMuted)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        children: [
                          _legendRow(
                            AppTheme.successGreen,
                            'Paid & confirmed',
                            paidCount,
                            regs.isEmpty ? 0 : ((paidCount / regs.length) * 100).round(),
                          ),
                          const SizedBox(height: 10),
                          _legendRow(
                            AppTheme.stupaGoldDark,
                            'Payment pending',
                            pendingCount,
                            regs.isEmpty ? 0 : ((pendingCount / regs.length) * 100).round(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 7. Bib Preview Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderLight),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  color: ops.bibColor,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(reg.distance, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: ops.bibInk)),
                      Text('Bib', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: ops.bibInk)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  child: Column(
                    children: [
                      Text(
                        hasBib ? reg.bibNumber! : 'Number not allotted yet',
                        style: TextStyle(
                          fontSize: hasBib ? 28 : 16,
                          fontWeight: FontWeight.w900,
                          color: hasBib ? AppTheme.obsidianHeadings : AppTheme.slateMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reg.bibName.toUpperCase(),
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 1),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                InkWell(
                  onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Open bib pass', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                        Icon(Icons.chevron_right_rounded, color: AppTheme.slateMuted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 8. Quick Actions (2x2 Grid)
          _cardShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Quick actions', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.1,
                  children: [
                    _quickActionCard(
                      'My Races & Pay',
                      'Book another race',
                      () => _openAndRefresh(RunnerChooseRaceScreen(
                        alreadyRegisteredDistances: regs.map((r) => r.distance).toSet(),
                      )),
                    ),
                    _quickActionCard(
                      'Digital Bib Pass',
                      'QR pass for expo',
                      () => _openAndRefresh(DigitalBibScreen(registration: reg)),
                    ),
                    _quickActionCard(
                      'Training Plan',
                      '${ops.planWeeks}-week schedule',
                      () => _openAndRefresh(RunnerTrainingScreen(registration: reg)),
                    ),
                    _quickActionCard(
                      'Medical Profile',
                      'Emergency details',
                      () => _openAndRefresh(RunnerMedicalScreen(registration: reg)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 9. My Registered Races List
          _cardShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('My Registered Races', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                ...regs.map((r) {
                  final paid = r.paymentStatus == 'CONFIRMED';
                  return InkWell(
                    onTap: () {
                      setState(() => _registration = r);
                      if (!paid) {
                        _openAndRefresh(RunnerPaymentScreen(registration: r));
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: AppTheme.borderLight)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${r.distance} (${r.registrationNumber})',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.obsidianHeadings),
                            ),
                          ),
                          Text(
                            paid ? 'Paid & Confirmed' : 'Payment Pending',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: paid ? AppTheme.successGreen : AppTheme.stupaGoldDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // 10. All 6 Runner Hub Modules
          _buildRunnerHubSections(reg, ops, CertificateInfo.evaluate(reg, ops)),
          const SizedBox(height: 16),
          _buildProvisionalScheduleNotice(),
          const SizedBox(height: 14),
          _buildSubmissionRecordTile(reg),
        ],
      ),
    );
  }

  Widget _cardShell({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: child,
    );
  }

  Widget _overviewKpi(String label, String value, String sub, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.slateMuted, letterSpacing: 0.5),
                ),
              ),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: AppTheme.inputFill, borderRadius: BorderRadius.circular(6)),
                child: Icon(icon, size: 13, color: AppTheme.slateMuted),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10.5, color: AppTheme.slateMuted)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _journeyStep(int step, String title, String sub, bool done, bool active) {
    final bg = done
        ? const Color(0xFFF0FDF4)
        : active
            ? AppTheme.crimsonSoft
            : AppTheme.baseCanvas;
    final border = done
        ? const Color(0xFFBBF7D0)
        : active
            ? AppTheme.crimsonBorder
            : AppTheme.borderLight;
    final dotColor = done
        ? AppTheme.successGreen
        : active
            ? AppTheme.crimsonPrimary
            : AppTheme.coolGrey;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: done
                ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                : Text('$step', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppTheme.slateMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendRow(Color color, String label, int count, int pct) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
        Text('$count ', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
        Text('($pct%)', style: const TextStyle(fontSize: 11.5, color: AppTheme.slateMuted)),
      ],
    );
  }

  Widget _quickActionCard(String title, String sub, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.baseCanvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppTheme.slateMuted)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, size: 15, color: AppTheme.slateMuted),
          ],
        ),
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
    final ageGroup = ops.ageGroupFor(reg).split(' ').first;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A1216), Color(0xFF31141B), Color(0xFF451622)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppTheme.crimsonPrimary.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            top: -12,
            child: Icon(
              Icons.directions_run_rounded,
              size: 120,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: ops.bibColor,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        initials.isEmpty ? 'RM' : initials,
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: ops.bibInk),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reg.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  reg.raceTitle,
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: isPaid ? const Color(0xFFDCFCE7) : const Color(0xFFFDE68A),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  isPaid ? 'Confirmed' : 'Pending',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: isPaid ? AppTheme.successGreen : const Color(0xFF78350F),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      reg.registrationNumber,
                      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFFFDE68A)),
                    ),
                    Text(
                      '· ${reg.city}, ${reg.state}',
                      style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: _heroStatTile('BIB', reg.bibNumber ?? 'TBA')),
                    const SizedBox(width: 8),
                    Expanded(child: _heroStatTile('START', ops.formattedStartTime)),
                    const SizedBox(width: 8),
                    Expanded(child: _heroStatTile('CUT-OFF', ops.formattedCutoff)),
                    const SizedBox(width: 8),
                    Expanded(child: _heroStatTile('GROUP', ageGroup)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroStatTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Color(0xFFFDE68A), letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  Widget _buildRunnerHubSections(RunnerRegistration reg, RunnerCategoryOps ops, CertificateInfo cert) {
    final medicalVerified = reg.medicalUpdatedAt != null;

    final cards = [
      _ModuleCardData(
        title: 'Bib Pass',
        description: 'QR pass & expo pickup',
        cta: 'Open',
        badge: reg.bibNumber != null ? '#${reg.bibNumber}' : 'Pending',
        badgeBg: reg.bibNumber != null ? AppTheme.crimsonSoft : AppTheme.inputFill,
        badgeFg: reg.bibNumber != null ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
        icon: Icons.badge_outlined,
        iconBg: AppTheme.crimsonSoft,
        iconFg: AppTheme.crimsonPrimary,
        onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Splits & Time',
        description: ops.isTimed ? 'Countdown & RFID' : 'Fun run timing',
        cta: 'View',
        badge: ops.isTimed ? 'Timed' : 'Open',
        badgeBg: ops.isTimed ? const Color(0xFFEFF6FF) : AppTheme.inputFill,
        badgeFg: ops.isTimed ? const Color(0xFF1D4ED8) : AppTheme.slateMuted,
        icon: Icons.timer_outlined,
        iconBg: const Color(0xFFEFF6FF),
        iconFg: const Color(0xFF2563EB),
        onTap: () => _openAndRefresh(RunnerSplitsScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Medical Info',
        description: 'Blood & emergency',
        cta: 'Edit',
        badge: medicalVerified ? 'OK' : 'Review',
        badgeBg: medicalVerified ? AppTheme.successGreen.withValues(alpha: 0.12) : AppTheme.stupaGoldLight,
        badgeFg: medicalVerified ? AppTheme.successGreen : AppTheme.stupaGoldDark,
        icon: Icons.shield_outlined,
        iconBg: AppTheme.crimsonSoft,
        iconFg: AppTheme.crimsonPrimary,
        onTap: () => _openAndRefresh(RunnerMedicalScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Training Plan',
        description: '${reg.distance} weekly plan',
        cta: 'Open',
        badge: '${ops.planWeeks} Wks',
        badgeBg: const Color(0xFFECFDF5),
        badgeFg: const Color(0xFF059669),
        icon: Icons.directions_run_rounded,
        iconBg: const Color(0xFFECFDF5),
        iconFg: const Color(0xFF059669),
        onTap: () => _openAndRefresh(RunnerTrainingScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Invoice & Cert',
        description: 'GST receipt & cert',
        cta: 'View',
        badge: cert.available ? 'Ready' : 'Invoice',
        badgeBg: cert.available ? AppTheme.successGreen.withValues(alpha: 0.12) : const Color(0xFFF5F3FF),
        badgeFg: cert.available ? AppTheme.successGreen : const Color(0xFF7C3AED),
        icon: Icons.receipt_long_outlined,
        iconBg: const Color(0xFFF5F3FF),
        iconFg: const Color(0xFF7C3AED),
        onTap: () => _openAndRefresh(RunnerInvoiceScreen(registration: reg)),
      ),
      _ModuleCardData(
        title: 'Profile',
        description: 'Bib name & security',
        cta: 'Manage',
        badge: 'Account',
        badgeBg: AppTheme.stupaGoldLight,
        badgeFg: AppTheme.stupaGoldDark,
        icon: Icons.person_outline_rounded,
        iconBg: AppTheme.stupaGoldLight,
        iconFg: AppTheme.stupaGoldDark,
        onTap: () => _openAndRefresh(RunnerProfileScreen(registration: reg)),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Runner Hub',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: const Text(
                '6 Modules',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.slateMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.32,
          children: cards.map(_buildModuleCard).toList(),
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
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: data.iconBg, borderRadius: BorderRadius.circular(10)),
                    child: Icon(data.icon, color: data.iconFg, size: 19),
                  ),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: data.badgeBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        data.badge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: data.badgeFg),
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    data.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
                  ),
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

class _DonutChartPainter extends CustomPainter {
  final double paidFraction;
  const _DonutChartPainter({required this.paidFraction});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;
    const stroke = 13.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final pendingPaint = Paint()
      ..color = AppTheme.stupaGoldDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final paidPaint = Paint()
      ..color = AppTheme.successGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawCircle(center, radius, pendingPaint);
    final sweep = (paidFraction.clamp(0.0, 1.0)) * 2 * math.pi;
    if (sweep > 0) {
      canvas.drawArc(rect, -math.pi / 2, sweep, false, paidPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.paidFraction != paidFraction;
}
