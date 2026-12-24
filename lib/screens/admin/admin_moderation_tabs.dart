import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../widgets/ui.dart';
import 'admin_widgets.dart';

bool _pending(Json r) => '${r['status'] ?? ''}'.toUpperCase() == 'PENDING';

/// Everything waiting for a decision: applications and requests for more places.
class AdminAppealsTab extends StatefulWidget {
  const AdminAppealsTab({super.key});

  @override
  State<AdminAppealsTab> createState() => _AdminAppealsTabState();
}

class _AdminAppealsTabState extends State<AdminAppealsTab> {
  final _api = ApiClient();
  final _list = GlobalKey<AdminSectionsState>();

  void _run(Future<void> Function() action, String success) =>
      _list.currentState?.run(action, success);

  @override
  Widget build(BuildContext context) => AdminSections(
    key: _list,
    sections: [
      AdminSection(
        label: 'Applications',
        load: () => _openApplications(_api),
        waiting: (r) => r['type'] != 'team' && _pending(r),
        card: _application,
        empty: 'No applications are waiting',
        note: 'Earlier decisions are under Teams and partners. Creators and volunteers have their own sections.',
      ),
      AdminSection(
        label: 'Late entry',
        load: _api.getAdminRunnerAppeals,
        waiting: _pending,
        card: _late,
        empty: 'No late entry requests',
      ),
      AdminSection(
        label: 'Runner limits',
        load: _api.getAdminQuotaAppeals,
        waiting: _pending,
        card: _runnerLimit,
        empty: 'No requests for more runners',
      ),
      AdminSection(
        label: 'Community limits',
        load: () => _api.getAdminCommunityQuotaAppeals(status: 'all'),
        waiting: (r) => _pending((r['appeal'] as Map).cast<String, dynamic>()),
        card: _communityLimit,
        empty: 'No requests for more communities',
      ),
      AdminSection(
        label: 'Member limits',
        load: () => _api.getAdminCommunities(filter: 'appeals'),
        waiting: (_) => true,
        card: _memberLimit,
        empty: 'No requests for more members',
      ),
      AdminSection(
        label: 'Volunteers',
        load: _api.getAdminVolunteerAppeals,
        waiting: _pending,
        card: _volunteer,
        empty: 'No volunteers have asked again',
      ),
    ],
  );

  Widget _application(Json r) =>
      _applicationCard(context, r, (action, success) => _run(action, success));

  Widget _late(Json r) {
    final id = '${r['id']}';
    final expires = formatInstant(r['expiresAt']);
    return AdminCard(
      title: '${r['fullName'] ?? r['email'] ?? 'Runner'}',
      status: '${r['status']}',
      facts: adminFacts([
        r['categoryDistance'],
        r['email'],
        r['phone'],
        if (r['status'] == 'APPROVED' && expires.isNotEmpty)
          'Can register until $expires',
      ]),
      body: '${r['reason'] ?? ''}',
      actions: !_pending(r)
          ? const []
          : [
              adminAction('Reject', () async {
                final note = await askText(
                  context,
                  title: 'Reject this request?',
                  label: 'Note for the runner (optional)',
                  submit: 'Reject',
                  max: 300,
                );
                if (note == null) return;
                _run(
                  () => _api.reviewAdminRunnerAppeal(
                    id,
                    decision: 'reject',
                    note: note,
                  ),
                  'Request rejected.',
                );
              }),
              adminAction('Approve', () async {
                final hours = await askNumber(
                  context,
                  title: 'Approve late entry',
                  label: 'Hours they have to register',
                  submit: 'Approve',
                  min: 1,
                  max: 720,
                  initial: 48,
                );
                if (hours == null) return;
                _run(
                  () => _api.reviewAdminRunnerAppeal(
                    id,
                    decision: 'approve',
                    hoursValid: hours,
                  ),
                  'Late entry approved.',
                );
              }, primary: true),
            ],
    );
  }

  Widget _runnerLimit(Json r) {
    final type = '${r['type']}';
    final id = '${r['id']}';
    final contact = (r['contact'] as Map?) ?? const {};
    return AdminCard(
      title: '${r['organizationName'] ?? 'Group'}',
      status: '${r['status']}',
      facts: adminFacts([
        adminLabel(type),
        'Has ${r['currentQuota'] ?? 50}, asked for ${r['requestedQuota'] ?? '?'} runners',
        contact['email'],
      ]),
      body: '${r['reason'] ?? ''}',
      actions: !_pending(r)
          ? const []
          : _limitActions(
              what: 'Runner limit',
              min: 51,
              max: 100000,
              asked: r['requestedQuota'],
              withNote: false,
              decide: (decision, limit, _) => _api.reviewAdminQuotaAppeal(
                type,
                id,
                decision: decision,
                approvedQuota: limit,
              ),
            ),
    );
  }

  Widget _communityLimit(Json r) {
    final appeal = ((r['appeal'] as Map?) ?? const {}).cast<String, dynamic>();
    final owner = (r['owner'] as Map?) ?? const {};
    final has = (r['max'] as num?)?.toInt() ?? 5;
    return AdminCard(
      title: '${r['organisation'] ?? 'Organiser'}',
      status: '${appeal['status']}',
      facts: adminFacts([
        'Uses ${r['used'] ?? 0} of $has, asked for ${appeal['requested'] ?? '?'} communities',
        owner['email'],
      ]),
      body: '${appeal['reason'] ?? ''}',
      actions: !_pending(appeal)
          ? const []
          : _limitActions(
              what: 'Community limit',
              min: has + 1,
              max: 1000,
              asked: appeal['requested'],
              decide: (decision, limit, note) =>
                  _api.reviewAdminCommunityQuotaAppeal(
                    '${r['userId']}',
                    decision: decision,
                    approvedLimit: limit,
                    note: note,
                  ),
            ),
    );
  }

  Widget _memberLimit(Json r) {
    final appeal = ((r['limitAppeal'] as Map?) ?? const {})
        .cast<String, dynamic>();
    final has = (r['maxMembers'] as num?)?.toInt() ?? 1;
    return AdminCard(
      title: '${r['name'] ?? 'Community'}',
      status: '${appeal['status']}',
      facts: adminFacts([
        '${r['memberCount'] ?? 0} of $has members, asked for ${appeal['requested'] ?? '?'}',
        (r['owner'] as Map?)?['email'],
      ]),
      body: '${appeal['reason'] ?? ''}',
      actions: _limitActions(
        what: 'Member limit',
        min: has + 1,
        max: 100000,
        asked: appeal['requested'],
        decide: (decision, limit, note) => _api.reviewAdminCommunityLimitAppeal(
          '${r['id']}',
          decision: decision,
          approvedLimit: limit,
          note: note,
        ),
      ),
    );
  }

  List<AdminAction> _limitActions({
    required String what,
    required int min,
    required int max,
    required Object? asked,
    required Future<void> Function(String decision, int? limit, String? note)
    decide,
    bool withNote = true,
  }) => [
    adminAction('Reject', () async {
      String? note;
      if (withNote) {
        note = await askText(
          context,
          title: 'Reject this request?',
          label: 'Note for the organiser (optional)',
          submit: 'Reject',
          max: 300,
        );
        if (note == null) return;
      } else if (!await confirmDialog(
        context,
        title: 'Reject this request?',
        message: 'The limit stays as it is.',
        confirm: 'Reject',
      )) {
        return;
      }
      _run(() => decide('reject', null, note), 'Request rejected.');
    }),
    adminAction('Approve', () async {
      final limit = await askNumber(
        context,
        title: 'Approve a higher limit',
        label: what,
        submit: 'Approve',
        min: min,
        max: max,
        initial: (asked as num?)?.toInt(),
      );
      if (limit == null) return;
      _run(() => decide('approve', limit, null), '$what set to $limit.');
    }, primary: true),
  ];

  Widget _volunteer(Json r) {
    final id = '${r['id']}';
    void decide(String decision) async {
      final note = await askText(
        context,
        title: decision == 'approve'
            ? 'Approve this volunteer?'
            : 'Reject this volunteer?',
        label: 'Note for the volunteer (optional)',
        submit: decision == 'approve' ? 'Approve' : 'Reject',
        max: 300,
      );
      if (note == null) return;
      _run(
        () => _api.reviewAdminVolunteerAppeal(id, decision, note: note),
        decision == 'approve' ? 'Volunteer approved.' : 'Volunteer rejected.',
      );
    }

    return AdminCard(
      title: '${r['fullName'] ?? 'Volunteer'}',
      status: '${r['status']}',
      facts: adminFacts([r['rolePreference'], r['email'], r['phone']]),
      body: '${r['reappealReason'] ?? ''}',
      actions: !_pending(r)
          ? const []
          : [
              adminAction('Reject', () => decide('reject')),
              adminAction('Approve', () => decide('approve'), primary: true),
            ],
    );
  }
}

Future<List<Json>> _openApplications(ApiClient api) async => [
  for (final r in await api.getAdminApplications())
    if (r['type'] != 'team' && _pending(r)) r,
];

const _kinds = {
  'team': 'Teams',
  'corporate': 'Companies',
  'school': 'Schools',
  'sponsor': 'Sponsors',
  'vendor': 'Vendors',
  'tourism': 'Tourism',
};

String _applicant(Json r) =>
    '${r['companyName'] ?? r['schoolName'] ?? r['brandName'] ?? r['businessName'] ?? r['teamName'] ?? 'Applicant'}';

/// One group or partner: what they told us, and approving or rejecting them.
Widget _applicationCard(
  BuildContext context,
  Json r,
  void Function(Future<void> Function() action, String success) run,
) {
  final type = '${r['type']}';
  final id = '${r['id']}';
  final name = _applicant(r);
  final contact = contactOf(r);
  final status = '${r['status'] ?? 'pending'}'.toLowerCase();
  Future<void> review(String decision) =>
      ApiClient().reviewAdminApplication(type, id, decision: decision);
  return AdminCard(
    title: name,
    status: status,
    facts: adminFacts([
      _kinds[type]?.replaceFirst('Companies', 'Company'),
      contact['fullName'],
      contact['email'],
      contact['phone'],
      if (r['maxRunnerQuota'] != null) 'Up to ${r['maxRunnerQuota']} runners',
    ]),
    actions: [
      adminAction(
        'Details',
        () => showAdminDetails(context, name, {
          'Applied': formatInstant(r['submittedAt'] ?? r['createdAt']),
          'City': r['city'],
          'Join code': r['teamJoinCode'],
          'Club': r['clubAffiliation'],
          'Members': r['estimatedMembers'],
          'Runners expected': r['estimatedPasses'],
          'GSTIN': r['gstin'],
          'Students expected': r['estimatedStudents'],
          'Board': r['boardAffiliation'],
          'Tier': r['tierInterest'],
          'Budget': r['budgetBand'],
          'Industry': r['industry'],
          'Website': r['brandWebsite'],
          'Proposal': r['proposalDeliverables'],
          'Stall': r['stallNumber'],
          'Stall category': r['stallCategory'],
          'Stall size': r['stallSize'],
          'FSSAI number': r['fssaiNumber'],
          'Service': r['serviceType'],
          'Location': r['location'],
          'Rooms or vehicles': r['inventoryCapacity'],
          'Runner discount': r['discountOffering'],
          if (type == 'tourism')
            'Verified': r['verified'] == true
                ? 'Yes'
                : 'No, ${asInt(r['documentCount'])} documents uploaded',
          'Notes': r['notes'],
        }),
      ),
      // Teams join without a review.
      if (type != 'team') ...[
        if (status != 'rejected')
          adminAction('Reject', () async {
            if (await confirmDialog(
              context,
              title: 'Reject $name?',
              message:
                  'Their account is suspended and they are told.'
                  '${'${r['stallNumber'] ?? ''}'.isEmpty ? '' : ' Stall ${r['stallNumber']} goes back on sale.'}',
              confirm: 'Reject',
            )) {
              run(() => review('reject'), 'Application rejected.');
            }
          }),
        if (status == 'pending' || status == 'rejected')
          adminAction(
            status == 'pending' ? 'Approve' : 'Approve again',
            () => run(() => review('approve'), 'Application approved.'),
            primary: status == 'pending',
          ),
      ],
    ],
  );
}

/// Every team, company, school and partner, whatever their status.
class AdminDirectoryTab extends StatefulWidget {
  const AdminDirectoryTab({super.key});

  @override
  State<AdminDirectoryTab> createState() => _AdminDirectoryTabState();
}

class _AdminDirectoryTabState extends AdminState<AdminDirectoryTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Teams and partners',
        load: api.getAdminApplications,
        empty: 'No teams or partners yet',
        searchHint: 'Name, contact, email or phone',
        search: (r) => [
          _applicant(r),
          contactOf(r)['fullName'],
          contactOf(r)['email'],
          contactOf(r)['phone'],
          r['teamJoinCode'],
        ],
        filters: {
          'All': (_) => true,
          for (final k in _kinds.entries) k.value: (r) => r['type'] == k.key,
        },
        export: (
          name: 'teams-and-partners',
          header: const ['Name', 'Type', 'Status', 'Contact', 'Email', 'Phone'],
          row: (r) => [
            _applicant(r),
            r['type'],
            r['status'],
            contactOf(r)['fullName'],
            contactOf(r)['email'],
            contactOf(r)['phone'],
          ],
        ),
        card: (r) => _applicationCard(context, r, run),
      ),
    ],
  );
}

/// Communities and reported chats.
class AdminModerationTab extends StatefulWidget {
  const AdminModerationTab({super.key});

  @override
  State<AdminModerationTab> createState() => _AdminModerationTabState();
}

class _AdminModerationTabState extends State<AdminModerationTab> {
  final _api = ApiClient();
  final _list = GlobalKey<AdminSectionsState>();

  void _run(Future<void> Function() action, String success) =>
      _list.currentState?.run(action, success);

  @override
  Widget build(BuildContext context) => AdminSections(
    key: _list,
    sections: [
      AdminSection(
        label: 'Chat reports',
        load: _api.getAdminChatReports,
        waiting: _open,
        card: _report,
        empty: 'No reported chats',
      ),
      AdminSection(
        label: 'Communities',
        load: _api.getAdminCommunities,
        card: _community,
        empty: 'No communities yet',
        searchHint: 'Community, city or owner',
        search: (r) => [
          r['name'],
          r['city'],
          (r['owner'] as Map?)?['name'],
          (r['owner'] as Map?)?['email'],
        ],
        filters: {
          'All': (_) => true,
          'Active': (r) => r['frozenAt'] == null && r['deletedAt'] == null,
          'Frozen': (r) => r['frozenAt'] != null && r['deletedAt'] == null,
          'Deleted': (r) => r['deletedAt'] != null,
        },
      ),
    ],
  );

  bool _open(Json r) =>
      const {'PENDING', 'UNDER_REVIEW'}.contains('${r['status']}');

  Widget _community(Json r) {
    final id = '${r['id']}';
    final name = '${r['name'] ?? 'Community'}';
    final frozen = r['frozenAt'] != null;
    final deleted = r['deletedAt'] != null;
    Future<String?> reason(String title, String submit) => askText(
      context,
      title: title,
      label: 'Reason, shown to the owner',
      submit: submit,
      min: 3,
      max: 300,
    );
    return AdminCard(
      title: name,
      status: deleted
          ? 'DELETED'
          : frozen
          ? 'FROZEN'
          : 'ACTIVE',
      facts: adminFacts([
        '${r['memberCount'] ?? 0} of ${r['maxMembers'] ?? '?'} members',
        adminLabel(r['visibility']),
        r['city'],
        (r['owner'] as Map?)?['name'],
      ]),
      body: frozen ? '${r['frozenReason'] ?? ''}' : '',
      actions: deleted
          ? const []
          : [
              if (frozen)
                adminAction(
                  'Unfreeze',
                  () => _run(
                    () => _api.setAdminCommunityFrozen(id, false),
                    'Community unfrozen.',
                  ),
                )
              else
                adminAction('Freeze', () async {
                  final why = await reason('Freeze $name?', 'Freeze');
                  if (why == null) return;
                  _run(
                    () => _api.setAdminCommunityFrozen(id, true, reason: why),
                    'Community frozen.',
                  );
                }),
              adminAction('Delete', () async {
                final why = await reason('Delete $name?', 'Delete');
                if (why == null) return;
                _run(
                  () => _api.deleteAdminCommunity(id, reason: why),
                  'Community deleted.',
                );
              }),
            ],
    );
  }

  Widget _report(Json r) {
    final id = '${r['id']}';
    final person = '${(r['reportedUser'] as Map?)?['name'] ?? 'this person'}';
    final evidence = [
      for (final e in (r['evidence'] as List?) ?? const [])
        if (e is Map && '${e['body'] ?? e['text'] ?? ''}'.isNotEmpty)
          '${e['senderName'] ?? 'Member'}: ${e['body'] ?? e['text']}',
    ];
    Future<void> resolve(
      String status,
      String success, {
      String? action,
      String? notes,
    }) async => _run(
      () => _api.resolveAdminChatReport(
        id,
        status: status,
        actionTaken: action,
        adminNotes: notes,
      ),
      success,
    );
    return AdminCard(
      title: '${r['reason'] ?? 'Report'}',
      status: '${r['status']}',
      facts: adminFacts([
        'About $person',
        'From ${(r['reporter'] as Map?)?['name'] ?? 'a member'}',
        formatInstant(r['createdAt']),
        if ('${r['actionTaken'] ?? 'NONE'}' != 'NONE')
          adminLabel(r['actionTaken']),
      ]),
      body: [
        '${r['description'] ?? ''}',
        // The latest messages say the most.
        ...evidence.skip(evidence.length > 5 ? evidence.length - 5 : 0),
      ].where((t) => t.isNotEmpty).join('\n'),
      actions: !_open(r)
          ? const []
          : [
              adminAction(
                'Dismiss',
                () => resolve('DISMISSED', 'Report dismissed.'),
              ),
              if (r['status'] == 'PENDING')
                adminAction(
                  'Look into it',
                  () => resolve('UNDER_REVIEW', 'Marked as under review.'),
                ),
              adminAction('Suspend', () async {
                if (await confirmDialog(
                  context,
                  title: 'Suspend $person?',
                  message: 'They lose access to their account straight away.',
                  confirm: 'Suspend',
                )) {
                  await resolve(
                    'RESOLVED',
                    'Account suspended.',
                    action: 'USER_SUSPENDED',
                  );
                }
              }),
              adminAction('Warn', () async {
                final note = await askText(
                  context,
                  title: 'Warn $person?',
                  message: 'Leave it empty to send the standard warning.',
                  label: 'Warning, sent to them',
                  submit: 'Send warning',
                  max: 1000,
                );
                if (note == null) return;
                await resolve(
                  'RESOLVED',
                  'Warning sent.',
                  action: 'WARNING',
                  notes: note,
                );
              }, primary: true),
            ],
    );
  }
}
