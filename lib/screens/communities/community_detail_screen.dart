import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/community_model.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import '../chat/chat_live.dart';
import '../chat/person_avatar.dart';
import 'community_chat_screen.dart';
import 'community_forms.dart';
import 'community_training.dart';

/// The website, for links people share (the site's own public address).
const _siteUrl = 'https://rajgirmarathon.com';

/// The most members a community can be given (same as the backend).
const _mostMembers = 1000;

/// 'TEAM_CAPTAIN' as 'Team captain'.
String _accountRole(String? role) {
  final r = (role ?? '').replaceAll('_', ' ').toLowerCase();
  return r.isEmpty ? 'Member' : r[0].toUpperCase() + r.substring(1);
}

String _date(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  return d == null ? '' : DateFormat('d MMM yyyy').format(d);
}

/// Everything about one community: what it is, where it runs, its people, and (for the owner and
/// admins) requests, members and settings.
class CommunityDetailScreen extends StatefulWidget {
  final ClubCommunity community;
  const CommunityDetailScreen({super.key, required this.community});

  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen> {
  final _api = ApiClient();
  late ClubCommunity _c = widget.community;
  List<CommunityMember> _members = const [];
  List<CommunityJoinRequest> _requests = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String _query = '';
  StreamSubscription<ChatEvent>? _events;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    _events = ChatLive.instance.events.listen((e) {
      if (!ChatLive.listChanges.contains(e.name)) return;
      final id = e.data['communityId'];
      if (id != null && id != _c.id) return;
      _refresh?.cancel();
      _refresh = Timer(const Duration(milliseconds: 250), () => _load(true));
    });
  }

  @override
  void dispose() {
    _events?.cancel();
    _refresh?.cancel();
    super.dispose();
  }

  bool get _full => _c.maxMembers > 0 && _c.memberCount >= _c.maxMembers;

  Future<void> _share() async {
    await Clipboard.setData(
      ClipboardData(
        text:
            'Join ${_c.name} on Rajgir Marathon: $_siteUrl/community/${_c.id}',
      ),
    );
    if (mounted) showSnack(context, 'Link copied. Paste it in any chat.');
  }

  Future<void> _changeAdmin(CommunityMember m) async {
    if (!await confirmDialog(
      context,
      title: m.isAdmin
          ? 'Remove ${m.name} as admin?'
          : 'Make ${m.name} an admin?',
      message: m.isAdmin ? 'They stay in the community as a member.' : 'Admins can answer join requests, remove members, edit the group info and remove messages in the group chat.',
      confirm: m.isAdmin ? 'Remove as admin' : 'Make admin',
    )) {
      return;
    }
    await _do(
      () => _api.setCommunityMemberRole(_c.id, m.id, admin: !m.isAdmin),
      m.isAdmin
          ? '${m.name} is no longer an admin.'
          : '${m.name} is now an admin.',
    );
  }

  /// A [quiet] reload keeps the page when it fails, unless the community is gone.
  Future<void> _load([bool quiet = false]) async {
    try {
      final c = await _api.getCommunity(_c.id);
      final members = c.isMember
          ? await _api.getCommunityMembers(c.id)
          : <CommunityMember>[];
      final requests = c.canManage
          ? await _api.getCommunityJoinRequests(c.id)
          : <CommunityJoinRequest>[];
      if (!mounted) return;
      setState(() {
        _c = c;
        _members = members;
        _requests = requests;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final gone =
          e is ApiException && (e.statusCode == 403 || e.statusCode == 404);
      if (quiet && !gone) return;
      setState(() {
        _error = errorText(e, 'Could not load this community.');
        _loading = false;
      });
    }
  }

  /// Runs a change, reports it and reloads the page.
  Future<bool> _do(Future<void> Function() action, String success) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final ok = await runWithSnack(context, action, success: success);
    if (mounted) setState(() => _busy = false);
    if (ok && mounted) await _load();
    return ok;
  }

  Future<void> _join() async {
    final note = await askText(
      context,
      title: 'Join ${_c.name}',
      label: 'Short note (optional)',
      hint: 'I run 10 km in Patna every weekend.',
      submit: 'Send request',
      max: 200,
    );
    if (note == null) return;
    await _do(
      () => _api.requestJoinCommunity(_c.id, note: note),
      'Request sent. The club will reply soon.',
    );
  }

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CommunityFormScreen(community: _c)),
    );
    if (saved == true && mounted) {
      showSnack(context, 'Changes saved.');
      await _load();
    }
  }

  Future<void> _addRunners() async {
    final List<RosterRunner> runners;
    try {
      runners = await _api.getEligibleRunners(_c.id);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
      return;
    }
    if (!mounted) return;
    final free = _c.maxMembers > 0 ? _c.maxMembers - _c.memberCount : 500;
    final picked = await pickRunners(context, runners, max: free.clamp(0, 500));
    if (picked == null || picked.isEmpty) return;
    await _do(
      () => _api.addCommunityMembers(_c.id, picked.toList()),
      '${picked.length} runner${picked.length == 1 ? '' : 's'} added.',
    );
  }

  Future<void> _askMoreSeats() async {
    final open = _c.limitAppeal?.isPending ?? false;
    final result = await askForLimit(
      context,
      title: open ? 'Edit your request' : 'Ask for more members',
      numberLabel: 'Members you need',
      above: _c.maxMembers,
      max: _mostMembers,
      initialNumber: open ? _c.limitAppeal?.requested : null,
      initialReason: open ? _c.limitAppeal?.reason ?? '' : '',
    );
    if (result == null) return;
    await _do(
      () => _api.saveCommunityLimitAppeal(
        _c.id,
        requestedLimit: result.number,
        reason: result.reason,
        edit: open,
      ),
      'Request sent to the organisers.',
    );
  }

  Future<void> _leave() async {
    if (!await confirmDialog(
          context,
          title: 'Leave ${_c.name}?',
          message:
              'You will no longer see its group chat. ${_c.visibility == 'PRIVATE' ? 'Only the owner can add you back.' : 'You can ask to join again later.'}',
          confirm: 'Leave',
        ) ||
        !mounted) {
      return;
    }
    if (await runWithSnack(context, () => _api.leaveCommunity(_c.id)) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _delete() async {
    if (!await confirmDialog(
          context,
          title: 'Delete ${_c.name}?',
          message:
              'The community and its group chat are removed for all ${_c.memberCount} members. This cannot be undone.',
          confirm: 'Delete',
        ) ||
        !mounted) {
      return;
    }
    if (await runWithSnack(context, () => _api.deleteCommunity(_c.id)) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _removeMember(CommunityMember m) async {
    if (!await confirmDialog(
      context,
      title: 'Remove ${m.name}?',
      message: 'They leave the community and its group chat.',
      confirm: 'Remove',
    )) {
      return;
    }
    await _do(
      () => _api.removeCommunityMember(_c.id, m.id),
      '${m.name} was removed.',
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    appBar: AppBar(
      title: Text(_c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        if (!_loading && _c.visibility == 'PUBLIC' && !_c.frozen)
          IconButton(
            tooltip: 'Share link',
            onPressed: _share,
            icon: const Icon(Icons.link_rounded, size: 22),
          ),
        if (_c.canManage && !_c.frozen)
          IconButton(
            tooltip: 'Edit community',
            onPressed: _edit,
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
        if (_c.isMember)
          PopupMenuButton<String>(
            onSelected: (v) => v == 'delete' ? _delete() : _leave(),
            itemBuilder: (_) => [
              _c.isOwner
                  ? const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete community'),
                    )
                  : const PopupMenuItem(
                      value: 'leave',
                      child: Text('Leave community'),
                    ),
            ],
          ),
      ],
    ),
    body: _loading
        ? const SkeletonList()
        : _error != null
        ? Center(
            child: SingleChildScrollView(
              child: ErrorState(message: _error!, onRetry: () => _load()),
            ),
          )
        : RefreshIndicator(
            onRefresh: () => _load(),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (_busy) const LinearProgressIndicator(minHeight: 2),
                _about(),
                if (_c.canManage && _requests.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _requestsCard(),
                ],
                if (_c.isMember)
                  TrainingCard(
                    key: ValueKey('training${_c.id}'),
                    communityId: _c.id,
                    canManage: _c.canManage && !_c.frozen,
                  ),
                if (_c.isMember) ...[
                  const SizedBox(height: 16),
                  _membersCard(),
                ],
              ],
            ),
          ),
  );

  Widget _about() {
    final text = Theme.of(context).textTheme;
    final appeal = _c.limitAppeal;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              _c.clubName,
              _c.city,
              _c.focus ?? '',
            ].where((s) => s.isNotEmpty).join(' · '),
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(_c.description, style: text.bodyMedium),
          if (_c.ownerName.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Run by ${_c.ownerName}', style: text.bodySmall),
          ],
          const SizedBox(height: 8),
          Text(
            [
              '${_c.memberCount}${_c.maxMembers > 0 ? ' of ${_c.maxMembers}' : ''} members',
              _c.visibility == 'PRIVATE' ? 'Private' : 'Public',
              if (_c.adminCount > 0)
                '${_c.adminCount} admin${_c.adminCount == 1 ? '' : 's'}',
              if (_c.adminsOnlyPost) 'Only admins post',
              if (_c.createdAt.isNotEmpty) 'Started ${_date(_c.createdAt)}',
            ].join(' · '),
            style: text.bodySmall,
          ),
          if (_c.frozen) ...[
            const SizedBox(height: 12),
            Text(
              'Frozen by the organisers${(_c.frozenReason ?? '').isEmpty ? '.' : ': ${_c.frozenReason}'}',
              style: TextStyle(color: AppTheme.errorRed),
            ),
          ],
          if (_c.ground != null) ...[
            const SizedBox(height: 16),
            GroundTile(ground: _c.ground!),
          ] else if (_c.canManage && !_c.frozen) ...[
            const SizedBox(height: 16),
            const Text(
              'This community does not show where it runs yet. Add the ground so members know where to meet.',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _edit,
                child: const Text('Add where you run'),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_c.isMember && _c.channelId != null)
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CommunityChatScreen(community: _c),
                ),
              ),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
              label: const Text('Open group chat'),
            )
          else if (_c.isPending)
            const Text('Your request is waiting for the club to reply.')
          else if (_c.isFull)
            const Text('This community is full right now.')
          else if (!_c.frozen && !_c.isMember)
            ElevatedButton(
              onPressed: _busy ? null : _join,
              child: const Text('Ask to join'),
            ),
          if (_c.isOwner && appeal != null) ...[
            const SizedBox(height: 8),
            if (appeal.isPending) ...[
              Text(
                'You asked for ${appeal.requested} members. Waiting for the organisers.',
                style: text.bodySmall,
              ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: _askMoreSeats,
                    child: const Text('Edit request'),
                  ),
                  TextButton(
                    onPressed: () => _do(
                      () => _api.withdrawCommunityLimitAppeal(_c.id),
                      'Request withdrawn.',
                    ),
                    child: const Text('Withdraw'),
                  ),
                ],
              ),
            ] else ...[
              if (appeal.status == 'APPROVED')
                Text(
                  'Your last request was approved. The limit is now ${_c.maxMembers}.',
                  style: text.bodySmall,
                ),
              if (appeal.status == 'REJECTED')
                Text(
                  'Your request for ${appeal.requested} places was declined. You can ask again with more detail.',
                  style: text.bodySmall,
                ),
              if (_c.maxMembers >= _mostMembers)
                Text(
                  'This community already has the highest limit ($_mostMembers).',
                  style: text.bodySmall,
                )
              else if (!_c.frozen)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _askMoreSeats,
                    child: const Text('Ask for more members'),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _requestsCard() => StatusCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Join requests (${_requests.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (_full) ...[
          const SizedBox(height: 8),
          Text(
            'The community is full (${_c.maxMembers} members). Remove members or ask for more places before approving.',
            style: TextStyle(color: AppTheme.warningOrange),
          ),
        ],
        for (final r in _requests) ...[
          const Divider(height: 24),
          Row(
            children: [
              PersonAvatar(name: r.personName, url: r.personAvatarUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.personName,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    Text(
                      '${_accountRole(r.personRole)} · asked ${_date(r.createdAt)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if ((r.note ?? '').isNotEmpty) Text(r.note!),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _do(
                          () => _api.decideCommunityJoinRequest(
                            r.id,
                            approve: false,
                          ),
                          'Request declined.',
                        ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: _busy || _full || _c.frozen
                      ? null
                      : () => _do(
                          () => _api.decideCommunityJoinRequest(
                            r.id,
                            approve: true,
                          ),
                          '${r.personName} is now a member.',
                        ),
                  child: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );

  Widget _membersCard() {
    final shown = _members
        .where((m) => m.name.toLowerCase().contains(_query))
        .toList();
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Members (${_members.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_c.isOwner && !_c.frozen && !_c.isFull)
                TextButton(
                  onPressed: _busy ? null : _addRunners,
                  child: const Text('Add runners'),
                ),
            ],
          ),
          if (_members.length > 5)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: TextField(
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Search members',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                ),
              ),
            ),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No members match your search.'),
            ),
          for (final m in shown) _memberRow(m),
        ],
      ),
    );
  }

  Widget _memberRow(CommunityMember m) {
    // The owner manages everyone; an admin may only remove plain members.
    final canRemove =
        !m.isOwner && (_c.isOwner || (_c.canManage && !m.isAdmin));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: PersonAvatar(name: m.name, url: m.avatarUrl),
      title: Text(m.name),
      subtitle: Text(
        [
          if (m.isOwner) 'Owner' else if (m.isAdmin) 'Admin',
          _accountRole(m.role),
          if (m.joinedAt.isNotEmpty) 'joined ${_date(m.joinedAt)}',
        ].join(' · '),
      ),
      trailing: canRemove
          ? PopupMenuButton<String>(
              tooltip: 'Manage ${m.name}',
              onSelected: (v) =>
                  v == 'remove' ? _removeMember(m) : _changeAdmin(m),
              itemBuilder: (_) => [
                if (_c.isOwner)
                  PopupMenuItem(
                    value: 'role',
                    child: Text(m.isAdmin ? 'Remove as admin' : 'Make admin'),
                  ),
                const PopupMenuItem(value: 'remove', child: Text('Remove')),
              ],
            )
          : null,
    );
  }
}

/// Where a community runs, with directions when the club gave a map link.
class GroundTile extends StatelessWidget {
  final CommunityGround ground;
  const GroundTile({super.key, required this.ground});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    final sub = [
      ground.area,
      ground.schedule,
    ].where((e) => (e ?? '').isNotEmpty).join(' · ');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.inputFill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.place_outlined, size: 18, color: AppTheme.slateMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ground.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                if (sub.isNotEmpty) Text(sub, style: small),
                if ((ground.meetingNote ?? '').isNotEmpty)
                  Text(ground.meetingNote!, style: small),
              ],
            ),
          ),
          if ((ground.mapUrl ?? '').startsWith('https://'))
            TextButton(
              onPressed: () => launchUrl(
                Uri.parse(ground.mapUrl!),
                mode: LaunchMode.externalApplication,
              ),
              child: const Text('Directions'),
            ),
        ],
      ),
    );
  }
}
