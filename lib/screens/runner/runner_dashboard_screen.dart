import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../widgets/modern_kit.dart';
import '../../widgets/notifications_bell_button.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../models/race_entry_rules.dart';
import '../../models/runner_hub_helpers.dart';
import '../../models/runner_model.dart';
import '../../models/runner_stage.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/role_end_drawer.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../support/support_tickets_screen.dart';
import 'awaiting_race_view.dart';
import 'digital_bib_screen.dart';
import 'runner_choose_race_screen.dart';
import 'share_card.dart';
import 'race_day_check_in_screen.dart';
import '../../core/utils/race_widget.dart';
import 'runner_invoice_screen.dart';
import 'runner_medical_screen.dart';
import 'runner_payment_screen.dart';
import 'runner_payments_screen.dart';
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
  bool _temporaryPassword = false;

  // Only for a runner who has not chosen a race yet.
  RunnerRegistration? _draft;
  List<RaceCategory> _categories = const [];
  bool _racesLoaded = false;
  List<Appeal> _myAppeals = const [];

  /// A race chosen but not paid yet. Paying creates the registration (pay-first).
  Map<String, dynamic>? _pendingCheckout;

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
      final account = await SessionStorage.getCachedUser();
      List<RaceCategory> cats = const [];
      var racesLoaded = false;
      List<Appeal> appeals = const [];
      RunnerRegistration? draft;
      if (status.raceNotChosen) {
        try {
          cats = await ApiClient().getPublicEvents();
          racesLoaded = true;
        } catch (_) {}
        try {
          appeals = await ApiClient().getMyAppeals();
        } catch (_) {}
        try {
          final mine = await ApiClient().getMyRegistration();
          if (mine.profile != null) {
            draft = RunnerRegistration.fromJson(mine.profile!);
          }
        } catch (_) {}
      }
      Map<String, dynamic>? pending;
      try {
        final c = await ApiClient().getRunnerCheckout();
        if (c != null && c['registrationNumber'] == null) pending = c;
      } catch (_) {}
      if (mounted) {
        final prevRegNo = _registration?.registrationNumber;
        final regs = status.registrations;
        final matched = prevRegNo != null
            ? regs.where((r) => r.registrationNumber == prevRegNo).toList()
            : <RunnerRegistration>[];
        setState(() {
          _allRegistrations = regs;
          _registration = matched.isNotEmpty
              ? matched.first
              : status.registration;
          _raceNotChosen = status.raceNotChosen;
          _temporaryPassword = account?.mustChangePassword ?? false;
          _categories = cats;
          _racesLoaded = racesLoaded;
          _myAppeals = appeals;
          _draft = draft;
          _pendingCheckout = pending;
        });
        final shown = _registration;
        if (shown != null) updateRaceWidget(shown);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Failed to load registration details.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      endDrawer: const RoleEndDrawer(
        role: ApiRole.RUNNER,
        activeSection: 'overview',
      ),
      appBar: AppBar(
        titleSpacing: 20,
        title: _registration != null && !_raceNotChosen && !_isLoading
            ? Image.asset(
                'assets/images/rajgir_new_logo.png',
                height: 36,
                cacheWidth: 180,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.directions_run_rounded,
                  color: AppTheme.crimsonPrimary,
                  size: 26,
                ),
              )
            : const Text('My Race'),
        actions: [
          if (_registration != null && !_raceNotChosen)
            IconButton(
              tooltip: 'Share your race',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => showShareCard(context, _registration!),
            ),
          const NotificationsBellButton(),
          IconButton(
            tooltip: 'Runner help desk',
            icon: const Icon(Icons.support_agent_rounded),
            onPressed: _openSupport,
          ),
          const RoleDrawerButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoading
          ? const SkeletonList(count: 4, height: 120)
          : _raceNotChosen
          ? RefreshIndicator(
              color: AppTheme.crimsonPrimary,
              onRefresh: _fetchRunnerProfile,
              child: AwaitingRaceView(
                header: _pendingCheckout == null ? null : _payPendingCard(),
                draft: _draft,
                races: _categories,
                racesLoaded: _racesLoaded,
                appeals: _myAppeals,
                onChoose: () => _openAndRefresh(const RunnerChooseRaceScreen()),
                onProfile: () =>
                    _openAndRefresh(RunnerProfileScreen(registration: _draft!)),
                onMedical: () =>
                    _openAndRefresh(RunnerMedicalScreen(registration: _draft!)),
              ),
            )
          : _registration == null && _errorMessage != null
          ? Center(
              child: SingleChildScrollView(
                child: ErrorState(
                  message: _errorMessage!,
                  onRetry: _fetchRunnerProfile,
                ),
              ),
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
      MaterialPageRoute(
        builder: (_) => const SupportTicketsScreen(userRole: ApiRole.RUNNER),
      ),
    );
  }

  Future<void> _openAndRefresh(Widget screen) async {
    final result = await Navigator.of(context)
        .push<dynamic>(MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    // With several races the server answers with the newest one, which may not be the one shown.
    if (result is RunnerRegistration &&
        _allRegistrations.length <= 1 &&
        result.registrationNumber.isNotEmpty &&
        result.registrationNumber == _registration?.registrationNumber) {
      setState(() {
        _registration = result;
        _allRegistrations = [result];
      });
    } else {
      _fetchRunnerProfile();
    }
  }

  Future<void> _openPayments(List<RunnerRegistration> regs) async {
    final picked = await Navigator.of(context).push<RunnerRegistration>(
      MaterialPageRoute(
        builder: (_) => RunnerPaymentsScreen(registrations: regs),
      ),
    );
    if (!mounted) return;
    if (picked != null) setState(() => _registration = picked);
    _fetchRunnerProfile();
  }

  void _openStage(RunnerStageKey key, RunnerRegistration reg) =>
      _openAndRefresh(switch (key) {
        RunnerStageKey.pay => RunnerPaymentScreen(registration: reg),
        RunnerStageKey.medical => RunnerMedicalScreen(registration: reg),
        RunnerStageKey.kit => DigitalBibScreen(registration: reg),
        RunnerStageKey.result ||
        RunnerStageKey.awaitingResult => RunnerSplitsScreen(registration: reg),
        RunnerStageKey.ready => RunnerTrainingScreen(registration: reg),
      });

  Widget _temporaryPasswordNotice(RunnerRegistration reg) => StatusCard(
    backgroundColor: AppTheme.stupaGoldLight,
    border: Border.all(color: AppTheme.stupaGoldBorder),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Update your temporary password',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Your account was created with a temporary password. Change it so your login stays private.',
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.charcoalBody,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () =>
              _openAndRefresh(RunnerProfileScreen(registration: reg)),
          child: const Text('Change password'),
        ),
      ],
    ),
  );

  Widget _nextStepCard(RunnerRegistration reg, RunnerCategoryOps ops) {
    final stage = RunnerStage.of(reg, ops);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(AppTheme.rLg),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(
                Icons.bolt_rounded,
                color: AppTheme.crimsonPrimary,
                size: 34,
              ),
              const SizedBox(width: 10),
              Text(
                'NEXT STEP',
                style: TextStyle(
                  fontSize: 11.5,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.crimsonPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            stage.title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            stage.text,
            style: TextStyle(
              fontSize: 13.5,
              color: AppTheme.charcoalBody,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => _openStage(stage.key, reg),
                  child: Text(stage.action),
                ),
              ),
              if (stage.key == RunnerStageKey.result &&
                  CertificateInfo.evaluate(reg, ops).available) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        _openAndRefresh(RunnerInvoiceScreen(registration: reg)),
                    child: const Text('Certificate'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// "Finish paying for the race": the checkout is held until it is paid.
  Widget _payPendingCard() {
    final c = _pendingCheckout!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.warningSoft,
        borderRadius: BorderRadius.circular(AppTheme.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Finish paying for ${c['distance'] ?? 'your race'}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your race is saved but not booked yet. Your place and registration number are confirmed once you pay.',
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppTheme.charcoalBody,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => _openAndRefresh(
              RunnerPaymentScreen(checkoutId: c['checkoutId'] as String?),
            ),
            child: Text('Pay ₹${c['netAmount'] ?? ''}'),
          ),
        ],
      ),
    );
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
              decoration: BoxDecoration(
                color: AppTheme.crimsonSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.directions_run_rounded,
                size: 56,
                color: AppTheme.crimsonPrimary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No runner registration found',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You have not registered for any race category yet. Register now to secure your bib and race kit!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.slateMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            CustomButton(
              text: 'Register as Runner',
              width: double.infinity,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const RunnerRegistrationWizard(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewHub(RunnerRegistration reg) {
    final ops = RunnerCategoryOps.fromRegistration(reg);
    final isPaid = reg.paymentStatus == 'CONFIRMED';
    final regs = _allRegistrations.isNotEmpty ? _allRegistrations : [reg];
    final daysToRace = RunnerEventInfo.raceDay
        .difference(DateTime.now())
        .inDays
        .clamp(0, 9999);
    final hasBib = reg.bibNumber != null && reg.bibNumber!.isNotEmpty;
    final hasKit = reg.kitCollectedAt != null && reg.kitCollectedAt!.isNotEmpty;
    final hasResult = reg.result != null;
    final cert = CertificateInfo.evaluate(reg, ops);
    final hour = DateTime.now().hour;
    final greet = hour < 12
        ? 'Good morning'
        : (hour < 17 ? 'Good afternoon' : 'Good evening');

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 32),
      children: [
        LargeTitle(
          reg.firstName.isNotEmpty ? reg.firstName : 'Runner',
          subtitle: greet,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        ),
        if (ApiClient.runnerFromCache)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.warningSoft,
                borderRadius: BorderRadius.circular(AppTheme.rMd),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 18,
                    color: AppTheme.warningOrange,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'You are offline. Showing your saved race pass. Pull down to refresh.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: AppTheme.charcoalBody,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_temporaryPassword)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: _temporaryPasswordNotice(reg),
          ),
        if (regs.length > 1)
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final r in regs)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(r.distance),
                      selected: r.registrationNumber == reg.registrationNumber,
                      showCheckmark: false,
                      selectedColor: AppTheme.inkSurface,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: r.registrationNumber == reg.registrationNumber
                            ? Colors.white
                            : AppTheme.obsidianHeadings,
                      ),
                      onSelected: (_) => setState(() => _registration = r),
                    ),
                  ),
              ],
            ),
          ),
        if (regs.length > 1) const SizedBox(height: 12),

        // Race hero: distance, countdown, status, bib.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: daysToRace <= 7 && !ops.isRaceOver
              ? _raceDayCard(reg, ops, isPaid, hasBib, daysToRace)
              : _raceHero(reg, ops, isPaid, hasBib, daysToRace),
        ),
        const SizedBox(height: 14),

        // The one thing to do next.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _nextStepCard(reg, ops),
        ),
        if (_pendingCheckout != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: _payPendingCard(),
          ),

        // Journey tracker.
        const GroupLabel('Race journey'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _journeyTracker([
            ('Registered', true),
            ('Paid', isPaid),
            ('Bib & kit', hasBib && (hasKit || hasResult)),
            ('Finish', hasResult),
          ]),
        ),

        const GroupLabel('Shortcuts'),
        ShortcutGrid(
          tiles: [
            ShortcutTile(
              icon: Icons.qr_code_2_rounded,
              label: 'Race pass',
              color: AppTheme.crimsonPrimary,
              onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
            ),
            ShortcutTile(
              icon: Icons.directions_run_rounded,
              label: 'Training plan',
              color: AppTheme.successGreen,
              onTap: () =>
                  _openAndRefresh(RunnerTrainingScreen(registration: reg)),
            ),
            ShortcutTile(
              icon: Icons.timer_outlined,
              label: 'Results & splits',
              color: AppTheme.stupaGold,
              onTap: () =>
                  _openAndRefresh(RunnerSplitsScreen(registration: reg)),
            ),
            ShortcutTile(
              icon: Icons.medical_information_outlined,
              label: 'Medical',
              color: AppTheme.errorRed,
              onTap: () =>
                  _openAndRefresh(RunnerMedicalScreen(registration: reg)),
            ),
            ShortcutTile(
              icon: cert.available
                  ? Icons.workspace_premium_outlined
                  : Icons.receipt_long_outlined,
              label: cert.available ? 'Certificate' : 'Invoice',
              color: const Color(0xFF7C3AED),
              onTap: () =>
                  _openAndRefresh(RunnerInvoiceScreen(registration: reg)),
            ),
            ShortcutTile(
              icon: Icons.person_outline_rounded,
              label: 'Runner profile',
              color: const Color(0xFF1D4ED8),
              onTap: () =>
                  _openAndRefresh(RunnerProfileScreen(registration: reg)),
            ),
          ],
        ),

        const GroupLabel('My races'),
        GroupCard(
          children: [
            for (final r in regs)
              NavRow(
                icon: Icons.flag_rounded,
                color: r.paymentStatus == 'CONFIRMED'
                    ? AppTheme.successGreen
                    : AppTheme.warningOrange,
                title: '${r.distance} · ${r.raceTitle}',
                subtitle: 'Reg #${r.registrationNumber}',
                trailing: StatusPill(
                  r.paymentStatus == 'CONFIRMED' ? 'Paid' : 'Payment due',
                  color: r.paymentStatus == 'CONFIRMED'
                      ? AppTheme.successGreen
                      : AppTheme.warningOrange,
                ),
                onTap: () => setState(() => _registration = r),
              ),
            NavRow(
              icon: Icons.add_rounded,
              color: AppTheme.crimsonPrimary,
              title: 'Payments & add a race',
              subtitle: 'Pay pending entries or book another distance',
              onTap: () => _openPayments(regs),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildProvisionalScheduleNotice(),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildSubmissionRecordTile(reg),
        ),
      ],
    );
  }

  /// Race week: the pass comes first, with a large QR for the expo and start area.
  Widget _raceDayCard(
    RunnerRegistration reg,
    RunnerCategoryOps ops,
    bool isPaid,
    bool hasBib,
    int daysToRace,
  ) {
    final token = reg.qrCodeToken ?? '';
    final canScan = isPaid && token.isNotEmpty;
    const white70 = Color(0xB3FFFFFF);
    Widget fact(String v, String l) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            v,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          Text(l, style: const TextStyle(fontSize: 11.5, color: white70)),
        ],
      ),
    );
    return HeroCard(
      gradient: AppTheme.nightGradient,
      onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StatusPill(
                    daysToRace == 0
                        ? 'Race day'
                        : 'Race week · $daysToRace days to go',
                    color: const Color(0xFFFF4047),
                    icon: Icons.local_fire_department_rounded,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                reg.distance,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppTheme.rLg),
              ),
              child: canScan
                  ? QrImageView(
                      data: 'RAJGIR-MARATHON:${reg.registrationNumber}:$token',
                      version: QrVersions.auto,
                      size: 190,
                      backgroundColor: Colors.white,
                    )
                  : const SizedBox(
                      width: 190,
                      height: 190,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            'Your QR appears here once the payment is confirmed.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: Color(0xFF45454F),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          const Center(
            child: Text(
              'Show this at the expo bib desk and the start area',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: white70),
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.14)),
          const SizedBox(height: 14),
          Row(
            children: [
              fact(hasBib ? '#${reg.bibNumber}' : 'Pending', 'Bib'),
              fact(ops.formattedStartTime, 'Gun time'),
              fact(
                (reg.kitCollectedAt ?? '').isNotEmpty ? 'Collected' : 'At expo',
                'Race kit',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            RunnerEventInfo.startFinishVenue,
            style: const TextStyle(fontSize: 12, color: white70),
          ),
          if (isPaid) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF15151B),
                ),
                onPressed: () => _openAndRefresh(const RaceDayCheckInScreen()),
                icon: const Icon(Icons.my_location_rounded),
                label: const Text('Start location & check-in'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _raceHero(
    RunnerRegistration reg,
    RunnerCategoryOps ops,
    bool isPaid,
    bool hasBib,
    int daysToRace,
  ) {
    const white70 = Color(0xB3FFFFFF);
    Widget stat(String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11.5, color: white70)),
        ],
      ),
    );
    return HeroCard(
      onTap: () => _openAndRefresh(DigitalBibScreen(registration: reg)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(40),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPaid ? Icons.verified_rounded : Icons.schedule_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isPaid ? 'Entry confirmed' : 'Payment pending',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.qr_code_2_rounded,
                color: Colors.white,
                size: 26,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            reg.raceTitle.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
              color: white70,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    reg.distance,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 46,
                      height: 1,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.2,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    ops.isRaceOver ? 'Done' : '$daysToRace',
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 34,
                      height: 1,
                      fontWeight: FontWeight.w400,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    ops.isRaceOver ? 'race day passed' : 'days to go',
                    style: const TextStyle(fontSize: 12, color: white70),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.18)),
          const SizedBox(height: 14),
          Row(
            children: [
              stat(hasBib ? '#${reg.bibNumber}' : 'Pending', 'Bib'),
              stat(ops.formattedStartTime, 'Gun time'),
              stat(
                RunnerEventInfo.raceDateDisplay
                    .split(', ')
                    .last
                    .replaceAll(RegExp(r' \d{4}$'), ''),
                'Race day',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _journeyTracker(List<(String, bool)> steps) {
    final done = steps.where((s) => s.$2).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < steps.length; i++) ...[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: steps[i].$2
                        ? AppTheme.successGreen
                        : AppTheme.inputFill,
                    border: Border.all(
                      color: steps[i].$2
                          ? AppTheme.successGreen
                          : (i == done
                                ? AppTheme.crimsonPrimary
                                : AppTheme.borderLight),
                      width: i == done ? 2 : 1,
                    ),
                  ),
                  child: steps[i].$2
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : Center(
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: i == done
                                  ? AppTheme.crimsonPrimary
                                  : AppTheme.slateMuted,
                            ),
                          ),
                        ),
                ),
                if (i < steps.length - 1)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: steps[i + 1].$2
                            ? AppTheme.successGreen
                            : AppTheme.borderLight,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < steps.length; i++)
                Expanded(
                  child: Text(
                    steps[i].$1,
                    textAlign: i == 0
                        ? TextAlign.left
                        : (i == steps.length - 1
                              ? TextAlign.right
                              : TextAlign.center),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: steps[i].$2
                          ? AppTheme.obsidianHeadings
                          : AppTheme.slateMuted,
                    ),
                  ),
                ),
            ],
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
        color: AppTheme.infoSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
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
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Start times and expo hours are provisional until the official race handbook is published. We will notify you of any change.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1E40AF),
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

  Widget _buildSubmissionRecordTile(RunnerRegistration reg) {
    final addonsText = reg.selectedAddons.isNotEmpty
        ? reg.selectedAddons.map((a) => a.title).join(', ')
        : 'None';

    return Material(
      color: AppTheme.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: Icon(
            Icons.assignment_outlined,
            color: AppTheme.slateMuted,
            size: 20,
          ),
          title: Text(
            'View Original Registration Submission Record',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.obsidianHeadings,
            ),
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
            _recordRow(
              'Waiver agreed',
              reg.waiverAgreed ? 'Signed electronically' : 'Not signed',
            ),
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
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.crimsonPrimary,
          ),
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
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _shortDate(String raw) {
    if (raw.length >= 10) return raw.substring(0, 10);
    return raw;
  }
}
