import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../core/storage/session_storage.dart';
import '../../models/community_model.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_card.dart';
import 'community_chat_screen.dart';

class CommunitiesScreen extends StatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  State<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends State<CommunitiesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _searchCtrl = TextEditingController();

  List<ClubCommunity> _mine = const [];
  List<ClubCommunity> _all = const [];
  ApiUser? _user;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await SessionStorage.getCachedUser();
      final results = await Future.wait([
        ApiClient().getMyCommunities(),
        ApiClient().listCommunities(query: _searchCtrl.text),
      ]);
      if (mounted) {
        setState(() {
          _user = user;
          _mine = results[0];
          _all = results[1];
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Failed to load communities.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _canCreateCommunity {
    if (_user?.role != ApiRole.TEAM_CAPTAIN) return false;
    return !_mine.any((c) => c.isOwner);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: const Text('Club Communities'),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: AppTheme.crimsonPrimary,
          unselectedLabelColor: AppTheme.slateMuted,
          indicatorColor: AppTheme.crimsonPrimary,
          tabs: [
            Tab(text: 'My Clubs (${_mine.length})'),
            const Tab(text: 'Explore Clubs'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadData,
          ),
        ],
      ),
      floatingActionButton: _canCreateCommunity
          ? FloatingActionButton.extended(
              onPressed: _openCreateDialog,
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Create Club',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.errorRed),
                    ),
                    const SizedBox(height: 12),
                    CustomButton(text: 'Retry', onPressed: _loadData),
                  ],
                ),
              ),
            )
          : TabBarView(
              controller: _tabCtrl,
              children: [_buildMyCommunitiesTab(), _buildExploreTab()],
            ),
    );
  }

  Widget _buildMyCommunitiesTab() {
    if (_mine.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.groups_rounded,
                size: 52,
                color: AppTheme.coolGrey,
              ),
              const SizedBox(height: 14),
              const Text(
                'No Club Communities Yet',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Browse clubs in the Explore tab and request to join one to chat with fellow runners.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
              ),
              const SizedBox(height: 18),
              CustomButton(
                text: 'Explore Clubs',
                onPressed: () => _tabCtrl.animateTo(1),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _mine.length,
        itemBuilder: (_, idx) => _buildCommunityCard(_mine[idx]),
      ),
    );
  }

  Widget _buildExploreTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _loadData(),
            decoration: InputDecoration(
              hintText: 'Search by club name or city...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: _loadData,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.borderLight),
              ),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: _all.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 80),
                      Center(
                        child: Text(
                          'No club communities found.',
                          style: TextStyle(color: AppTheme.slateMuted),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                    itemCount: _all.length,
                    itemBuilder: (_, idx) => _buildCommunityCard(_all[idx]),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildCommunityCard(ClubCommunity c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.obsidianHeadings,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${c.clubName} · ${c.city}${c.focus != null && c.focus!.isNotEmpty ? " · ${c.focus}" : ""}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                _statusBadge(c.myStatus),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              c.description,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.charcoalBody,
                height: 1.4,
              ),
            ),
            if (c.ground != null) ...[
              const SizedBox(height: 10),
              _GroundTile(ground: c.ground!),
            ] else if (c.canManage) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => _openGroundDialog(c),
                icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                label: const Text('Add where your group runs'),
              ),
            ],
            if (c.frozen) ...[
              const SizedBox(height: 8),
              const Text(
                'This community is frozen by the organisers.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.errorRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.people_outline_rounded,
                  size: 15,
                  color: AppTheme.slateMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  '${c.memberCount}${c.maxMembers > 0 ? "/${c.maxMembers}" : ""} member${c.memberCount == 1 ? "" : "s"}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.slateMuted,
                  ),
                ),
                const Spacer(),
                if (c.isMember && c.channelId != null)
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CommunityChatScreen(community: c),
                        ),
                      );
                    },
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 16,
                    ),
                    label: const Text('Group Chat'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.crimsonPrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  )
                else if ((c.myStatus == 'NONE' || c.myStatus == 'REJECTED') &&
                    !c.isFull &&
                    !c.frozen)
                  OutlinedButton(
                    onPressed: () => _openJoinRequestDialog(c),
                    child: const Text('Request to Join'),
                  ),
              ],
            ),
            if (c.isOwner) ...[
              const Divider(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openRequestsSheet(c),
                    icon: const Icon(Icons.person_add_outlined, size: 16),
                    label: Text(
                      'Requests${c.pendingRequests > 0 ? " (${c.pendingRequests})" : ""}',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openMembersSheet(c),
                    icon: const Icon(Icons.group_outlined, size: 16),
                    label: const Text('Members'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openGroundDialog(c),
                    icon: const Icon(Icons.place_outlined, size: 16),
                    label: const Text('Ground'),
                  ),
                ],
              ),
            ] else if (c.myStatus == 'MEMBER') ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _leaveCommunity(c),
                  child: const Text(
                    'Leave Community',
                    style: TextStyle(color: AppTheme.errorRed, fontSize: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final Color bg;
    final Color fg;
    final String label;
    switch (status) {
      case 'OWNER':
        bg = AppTheme.crimsonSoft;
        fg = AppTheme.crimsonPrimary;
        label = 'Owner';
        break;
      case 'MEMBER':
        bg = AppTheme.successGreen.withValues(alpha: 0.12);
        fg = AppTheme.successGreen;
        label = 'Member';
        break;
      case 'PENDING':
        bg = AppTheme.stupaGoldLight;
        fg = AppTheme.stupaGoldDark;
        label = 'Pending';
        break;
      case 'REJECTED':
        bg = AppTheme.crimsonSoft;
        fg = AppTheme.errorRed;
        label = 'Rejected';
        break;
      default:
        bg = AppTheme.inputFill;
        fg = AppTheme.slateMuted;
        label = 'Open';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Future<void> _openJoinRequestDialog(ClubCommunity c) async {
    final noteCtrl = TextEditingController();
    bool sending = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: Text('Join ${c.name}'),
          content: TextField(
            controller: noteCtrl,
            maxLines: 2,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Short note (optional)',
              hintText: 'e.g. I run 10K in Patna every weekend.',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.crimsonPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: sending
                  ? null
                  : () async {
                      setDlgState(() => sending = true);
                      try {
                        await ApiClient().requestJoinCommunity(
                          c.id,
                          note: noteCtrl.text,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text('Join request sent!'),
                              backgroundColor: AppTheme.successGreen,
                            ),
                          );
                          _loadData();
                        }
                      } on ApiException catch (e) {
                        setDlgState(() => sending = false);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(e.message),
                              backgroundColor: AppTheme.errorRed,
                            ),
                          );
                        }
                      }
                    },
              child: Text(sending ? 'Sending...' : 'Send Request'),
            ),
          ],
        ),
      ),
    );
    noteCtrl.dispose();
  }

  Future<void> _leaveCommunity(ClubCommunity c) async {
    try {
      await ApiClient().leaveCommunity(c.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Left ${c.name}.')));
        _loadData();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppTheme.errorRed,
          ),
        );
      }
    }
  }

  Future<void> _openCreateDialog() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final focusCtrl = TextEditingController();
    final ground = _GroundControllers();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: const Text('Create Club Community'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Community Name',
                    ),
                    validator: (v) =>
                        (v ?? '').trim().length < 3 ? 'Min 3 characters' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'City'),
                    validator: (v) =>
                        (v ?? '').trim().length < 2 ? 'Enter city' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: focusCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Focus (optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Description'),
                    validator: (v) => (v ?? '').trim().length < 10
                        ? 'Min 10 characters'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  ...ground.fields(),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.crimsonPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDlgState(() => saving = true);
                      try {
                        await ApiClient().createCommunity(
                          name: nameCtrl.text,
                          description: descCtrl.text,
                          city: cityCtrl.text,
                          focus: focusCtrl.text,
                          ground: ground.value,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) _loadData();
                      } on ApiException catch (e) {
                        setDlgState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(e.message),
                              backgroundColor: AppTheme.errorRed,
                            ),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Creating...' : 'Create'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
    cityCtrl.dispose();
    focusCtrl.dispose();
    ground.dispose();
  }

  Future<void> _openGroundDialog(ClubCommunity c) async {
    final ground = _GroundControllers(c.ground);
    final formKey = GlobalKey<FormState>();
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: Text(
            c.ground == null ? 'Add Running Ground' : 'Edit Running Ground',
          ),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: ground.fields(),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.crimsonPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDlgState(() => saving = true);
                      try {
                        await ApiClient().updateCommunityGround(
                          c.id,
                          ground.value,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) _loadData();
                      } on ApiException catch (e) {
                        setDlgState(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(e.message),
                              backgroundColor: AppTheme.errorRed,
                            ),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    ground.dispose();
  }

  Future<void> _openRequestsSheet(ClubCommunity c) async {
    final requests = await ApiClient().getCommunityJoinRequests(c.id);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Join Requests · ${c.name}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (requests.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No pending join requests.',
                  style: TextStyle(color: AppTheme.slateMuted),
                ),
              )
            else
              ...requests.map(
                (r) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    r.personName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: r.note != null && r.note!.isNotEmpty
                      ? Text(r.note!)
                      : null,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppTheme.errorRed,
                        ),
                        onPressed: () async {
                          await ApiClient().decideCommunityJoinRequest(
                            r.id,
                            approve: false,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          _loadData();
                        },
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.check_circle_rounded,
                          color: AppTheme.successGreen,
                        ),
                        onPressed: () async {
                          await ApiClient().decideCommunityJoinRequest(
                            r.id,
                            approve: true,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          _loadData();
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMembersSheet(ClubCommunity c) async {
    final members = await ApiClient().getCommunityMembers(c.id);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Members (${members.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ...members.map(
              (m) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  m.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(m.isOwner ? 'Owner' : (m.role ?? 'Member')),
                trailing: m.isOwner
                    ? null
                    : IconButton(
                        icon: const Icon(
                          Icons.remove_circle_outline_rounded,
                          color: AppTheme.errorRed,
                        ),
                        onPressed: () async {
                          await ApiClient().removeCommunityMember(c.id, m.id);
                          if (ctx.mounted) Navigator.pop(ctx);
                          _loadData();
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Form controllers for a community ground (mirrors backend CommunityGroundDto limits).
class _GroundControllers {
  static final _mapsUrl = RegExp(
    r'^https://(?:(?:www\.)?google\.[a-z]{2,3}(?:\.[a-z]{2})?/maps|maps\.google\.[a-z]{2,3}(?:\.[a-z]{2})?/|maps\.app\.goo\.gl/|goo\.gl/maps/)\S*$',
    caseSensitive: false,
  );
  final TextEditingController name, area, mapUrl, schedule, note;

  _GroundControllers([CommunityGround? g])
    : name = TextEditingController(text: g?.name ?? ''),
      area = TextEditingController(text: g?.area ?? ''),
      mapUrl = TextEditingController(text: g?.mapUrl ?? ''),
      schedule = TextEditingController(text: g?.schedule ?? ''),
      note = TextEditingController(text: g?.meetingNote ?? '');

  CommunityGround get value => CommunityGround(
    name: name.text.trim(),
    area: area.text,
    mapUrl: mapUrl.text,
    schedule: schedule.text,
    meetingNote: note.text,
  );

  String? Function(String?) _max(int n) =>
      (v) => (v ?? '').trim().length > n ? 'Max $n characters' : null;

  List<Widget> fields() => [
    const Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Where your group runs',
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
      ),
    ),
    const SizedBox(height: 6),
    TextFormField(
      controller: name,
      decoration: const InputDecoration(
        labelText: 'Ground name',
        hintText: 'e.g. Rajgir Sports Complex',
      ),
      validator: (v) {
        final t = (v ?? '').trim();
        return t.length < 2 || t.length > 80
            ? 'Ground name must be 2 to 80 characters'
            : null;
      },
    ),
    const SizedBox(height: 8),
    TextFormField(
      controller: area,
      decoration: const InputDecoration(
        labelText: 'Area / landmark (optional)',
      ),
      validator: _max(120),
    ),
    const SizedBox(height: 8),
    TextFormField(
      controller: schedule,
      decoration: const InputDecoration(
        labelText: 'Run days & time (optional)',
        hintText: 'Sun 6:00 AM, Wed 6:30 AM',
      ),
      validator: _max(80),
    ),
    const SizedBox(height: 8),
    TextFormField(
      controller: mapUrl,
      keyboardType: TextInputType.url,
      decoration: const InputDecoration(
        labelText: 'Google Maps link (optional)',
      ),
      validator: (v) {
        final t = (v ?? '').trim();
        if (t.isEmpty) return null;
        if (t.length > 500 || !_mapsUrl.hasMatch(t)) {
          return 'Paste a Google Maps link';
        }
        return null;
      },
    ),
    const SizedBox(height: 8),
    TextFormField(
      controller: note,
      decoration: const InputDecoration(labelText: 'Meeting point (optional)'),
      validator: _max(200),
    ),
  ];

  void dispose() {
    for (final c in [name, area, mapUrl, schedule, note]) {
      c.dispose();
    }
  }
}

class _GroundTile extends StatelessWidget {
  final CommunityGround ground;
  const _GroundTile({required this.ground});

  @override
  Widget build(BuildContext context) {
    final sub = [
      ground.area,
      ground.schedule,
    ].where((e) => (e ?? '').isNotEmpty).join(' · ');
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.warmHeritage,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.stupaGoldBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.place_rounded,
            size: 18,
            color: AppTheme.stupaGoldDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ground.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                if ((ground.meetingNote ?? '').isNotEmpty)
                  Text(
                    ground.meetingNote!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.charcoalBody,
                    ),
                  ),
                if ((ground.mapUrl ?? '').isNotEmpty)
                  SelectableText(
                    ground.mapUrl!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.crimsonPrimary,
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
