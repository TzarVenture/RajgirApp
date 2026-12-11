import 'package:flutter/material.dart';
import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../models/runner_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/notifications_bell_button.dart';
import '../../widgets/status_card.dart';
import '../../widgets/user_profile_menu_button.dart';
import '../runner/runner_invoice_screen.dart';
import '../runner/runner_splits_screen.dart';

class ResultsScreen extends StatefulWidget {
  final ValueChanged<int>? onSelectTab;
  const ResultsScreen({super.key, this.onSelectTab});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  ApiUser? _user;
  RunnerRegistration? _registration;
  List<RaceCategory> _categories = RaceCategoryCatalog.current;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = AuthProvider().currentUser ?? await SessionStorage.getCachedUser();
    RunnerRegistration? reg;
    List<RaceCategory> cats = _categories;

    try {
      final live = await ApiClient().getPublicEvents();
      if (live.isNotEmpty) cats = live;
    } catch (_) {}

    if (user?.role == ApiRole.RUNNER) {
      try {
        final status = await ApiClient().getRunnerMeStatus();
        reg = status.registration;
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _user = user;
        _registration = reg;
        _categories = cats;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final timed = _categories.where((c) => c.isTimed).toList();
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Results'),
        actions: [
          NotificationsBellButton(onOpenChatTab: () => widget.onSelectTab?.call(2)),
          UserProfileMenuButton(user: _user, onProfileChanged: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.crimsonPrimary))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_registration?.result != null)
                    _buildPublishedResult(_registration!)
                  else
                    _buildPreRaceResultsCard(),
                  const SizedBox(height: 20),
                  _sectionHeader(Icons.sensors_rounded, 'RFID Timed Races', '${timed.length} Events'),
                  const SizedBox(height: 10),
                  ...timed.map(_buildTimedCategoryCard),
                  const SizedBox(height: 18),
                  _sectionHeader(Icons.leaderboard_rounded, 'Age Brackets', '4 Groups'),
                  const SizedBox(height: 10),
                  _buildAgeBracketsGrid(),
                ],
              ),
            ),
    );
  }

  Widget _sectionHeader(IconData icon, String title, String pill) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppTheme.crimsonSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: AppTheme.crimsonPrimary),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Text(pill, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.slateMuted)),
        ),
      ],
    );
  }

  Widget _buildPreRaceResultsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A1216), Color(0xFF31141B)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE68A).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFDE68A).withValues(alpha: 0.4)),
                ),
                child: const Icon(Icons.emoji_events_rounded, color: Color(0xFFFDE68A), size: 28),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Race Results',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Live after 21 Nov 2027',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFFDE68A)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _previewTile(Icons.timer_rounded, 'Chip Time')),
              const SizedBox(width: 8),
              Expanded(child: _previewTile(Icons.flag_rounded, 'Gun Time')),
              const SizedBox(width: 8),
              Expanded(child: _previewTile(Icons.military_tech_rounded, 'Ranks')),
              const SizedBox(width: 8),
              Expanded(child: _previewTile(Icons.workspace_premium_rounded, 'Cert')),
            ],
          ),
          if (_registration != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => RunnerSplitsScreen(registration: _registration!)),
                  );
                },
                icon: const Icon(Icons.timeline_rounded, size: 18),
                label: const Text('My Splits & Countdown', style: TextStyle(fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFDE68A),
                  foregroundColor: const Color(0xFF1A1216),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _previewTile(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Icon(icon, size: 18, color: const Color(0xFFFDE68A)),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildPublishedResult(RunnerRegistration reg) {
    final res = reg.result!;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.successGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.military_tech_rounded, color: AppTheme.successGreen, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  reg.distance,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.successGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(res.status, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.successGreen)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _timeBox(Icons.timer_rounded, 'Net Chip', res.formatSeconds(res.netTimeSeconds))),
              const SizedBox(width: 10),
              Expanded(child: _timeBox(Icons.flag_rounded, 'Gun Time', res.formatSeconds(res.gunTimeSeconds))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _rankCard(Icons.public_rounded, 'Overall', '#${res.overallRank ?? '--'}')),
              const SizedBox(width: 8),
              Expanded(child: _rankCard(Icons.person_rounded, 'Gender', '#${res.genderRank ?? '--'}')),
              const SizedBox(width: 8),
              Expanded(child: _rankCard(Icons.groups_rounded, 'Category', '#${res.categoryRank ?? '--'}')),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.timeline_rounded, size: 17),
                  label: const Text('Splits'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => RunnerSplitsScreen(registration: reg)),
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.workspace_premium_rounded, size: 17),
                  label: const Text('Certificate'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.crimsonPrimary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => RunnerInvoiceScreen(registration: reg)),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimedCategoryCard(RaceCategory c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: StatusCard(
        child: Row(
          children: [
            Container(
              width: 58,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.crimsonSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Center(
                child: Text(
                  c.distance.replaceAll(' KM', 'K'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppTheme.crimsonPrimary),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.obsidianHeadings),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.wb_sunny_outlined, size: 12, color: AppTheme.stupaGoldDark),
                      const SizedBox(width: 3),
                      Text(c.formattedStartTime, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.slateMuted)),
                      const SizedBox(width: 10),
                      const Icon(Icons.hourglass_bottom_rounded, size: 12, color: AppTheme.stupaGoldDark),
                      const SizedBox(width: 3),
                      Text(c.formattedCutoff, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.slateMuted)),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.stupaGoldLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.sensors_rounded, size: 13, color: AppTheme.stupaGoldDark),
                  SizedBox(width: 3),
                  Text('RFID', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: AppTheme.stupaGoldDark)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAgeBracketsGrid() {
    const brackets = [
      _Bracket('U18', 'Junior', Icons.bolt_rounded, Color(0xFF1D4ED8)),
      _Bracket('18–34', 'Open', Icons.directions_run_rounded, AppTheme.crimsonPrimary),
      _Bracket('35–54', 'Veterans', Icons.shield_outlined, Color(0xFF0F766E)),
      _Bracket('55+', 'Seniors', Icons.workspace_premium_outlined, AppTheme.stupaGoldDark),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 2.15,
      children: brackets
          .map(
            (b) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: b.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(b.icon, size: 18, color: b.color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.age, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: b.color)),
                        Text(b.label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.slateMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _timeBox(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.crimsonSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: AppTheme.crimsonPrimary),
              const SizedBox(width: 4),
              Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.crimsonPrimary)),
            ],
          ),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppTheme.crimsonPrimary)),
        ],
      ),
    );
  }

  Widget _rankCard(IconData icon, String label, String val) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.baseCanvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: AppTheme.stupaGoldDark),
          const SizedBox(height: 3),
          Text(val, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.obsidianHeadings)),
          Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppTheme.slateMuted)),
        ],
      ),
    );
  }
}

class _Bracket {
  final String age;
  final String label;
  final IconData icon;
  final Color color;
  const _Bracket(this.age, this.label, this.icon, this.color);
}
