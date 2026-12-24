import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import '../../core/utils/sheets.dart';
import 'admin_widgets.dart';

String _name(Json r) => '${r['firstName'] ?? ''} ${r['lastName'] ?? ''}'.trim();

bool _pending(Json r) =>
    '${r['status'] ?? 'pending'}'.toUpperCase() == 'PENDING';

/// Registered runners, their bib numbers and race kits.
class AdminRunnersTab extends StatefulWidget {
  const AdminRunnersTab({super.key});

  @override
  State<AdminRunnersTab> createState() => _AdminRunnersTabState();
}

class _AdminRunnersTabState extends AdminState<AdminRunnersTab> {
  static bool _noBib(Json r) => '${r['bibNumber'] ?? ''}'.isEmpty;
  static bool _collected(Json r) => r['kitCollectedAt'] != null;

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Runners',
        load: api.getAdminRunners,
        empty: 'No runners yet',
        searchHint: 'Name, bib, registration, email or phone',
        search: (r) => [
          r['fullName'],
          r['registrationNumber'],
          r['bibNumber'],
          r['email'],
          r['phone'],
        ],
        filters: {
          'All': (_) => true,
          'Today': (r) => isTodayInIndia(r['createdAt']),
          'Without bib': _noBib,
          'Kit to collect': (r) => !_collected(r),
          'Kit collected': _collected,
        },
        actions: [
          adminAction('Give bibs to all', _autoAllot, primary: true),
          adminAction('Upload bib numbers', _uploadBibs),
        ],
        export: (
          name: 'runners',
          header: const [
            'Registration number',
            'Name',
            'Distance',
            'Bib',
            'Email',
            'Phone',
            'T-shirt',
            'Net amount',
            'Payment',
            'Kit collected at',
            'Collected by',
            'Registered at',
          ],
          row: (r) => [
            r['registrationNumber'],
            r['fullName'],
            r['distance'],
            r['bibNumber'],
            r['email'],
            r['phone'],
            r['tshirtSize'],
            r['netAmount'],
            r['paymentStatus'],
            formatInstant(r['kitCollectedAt']),
            r['kitCollectedBy'],
            formatInstant(r['createdAt']),
          ],
        ),
        card: _runner,
      ),
    ],
  );

  Widget _runner(Json r) {
    final reg = '${r['registrationNumber']}';
    final name = '${r['fullName'] ?? reg}';
    final bib = '${r['bibNumber'] ?? ''}';
    return AdminCard(
      title: name,
      status: _collected(r) ? 'Kit collected' : 'Kit to collect',
      statusColor: adminStatusColor(_collected(r) ? 'ACTIVE' : 'PENDING'),
      facts: adminFacts([
        bib.isEmpty ? 'No bib yet' : 'Bib $bib',
        r['distance'],
        reg,
        if (r['tshirtSize'] != null) 'T-shirt ${r['tshirtSize']}',
        '${formatInr((r['netAmount'] as num?) ?? 0)} ${r['paymentStatus'] == 'CAPTURED' ? 'paid' : adminLabel(r['paymentStatus']).toLowerCase()}',
        r['email'],
        r['phone'],
      ]),
      body: _collected(r)
          ? 'Collected ${formatInstant(r['kitCollectedAt'])} by '
                '${r['kitCollectedBy'] == 'SELF' ? 'the runner' : r['kitCollectedBy'] ?? 'the runner'}'
          : '',
      actions: [
        adminAction(
          bib.isEmpty ? 'Set bib' : 'Change bib',
          () => form(
            'Bib for $name',
            AdminForm(
              submit: 'Save',
              fields: [
                AdminField(
                  'bib',
                  'Bib number',
                  max: 12,
                  initial: bib,
                  pattern: r'^[A-Za-z0-9-]+$',
                  problem: 'Use letters, numbers and dashes',
                ),
              ],
              save: (v) => api.setAdminBib(reg, '${v['bib']}'.toUpperCase()),
            ),
            'Bib saved.',
          ),
        ),
        if (_collected(r))
          adminAction(
            'Undo collection',
            () => confirmRun(
              'Undo the kit collection?',
              '$name will be listed as still to collect.',
              'Undo',
              () => api.undoAdminKitCollected(reg),
              'Kit marked as not collected.',
            ),
          )
        else
          adminAction(
            'Hand over kit',
            () => form(
              'Kit for $name',
              AdminForm(
                submit: 'Mark as collected',
                fields: [
                  const AdminField.choice('who', 'Who is collecting', {
                    'SELF': 'The runner',
                    'OTHER': 'Someone else',
                  }, initial: 'SELF'),
                  AdminField(
                    'name',
                    'Name of that person',
                    min: 2,
                    max: 64,
                    when: (v) => v['who'] == 'OTHER',
                  ),
                ],
                save: (v) => api.setAdminKitCollected(
                  reg,
                  v['who'] == 'OTHER' ? '${v['name']}' : 'SELF',
                ),
              ),
              'Kit handed over.',
            ),
            primary: true,
          ),
      ],
    );
  }

  void _autoAllot() => confirmRun(
    'Give bibs to all?',
    'Every paid runner without a bib number gets the next free one.',
    'Give bibs',
    () async {
      final n = await api.autoAllotAdminBibs();
      return n == 0
          ? 'No runner was waiting for a bib.'
          : '$n runner${n == 1 ? '' : 's'} got a bib number.';
    },
    '',
  );

  void _uploadBibs() => form(
    'Upload bib numbers',
    AdminForm(
      submit: 'Upload',
      intro: 'A CSV or Excel file with the columns RegistrationNumber and BibNumber.',
      fields: const [
        AdminField.file('file', 'File', extensions: ['csv', 'xlsx'], maxMb: 5),
      ],
      save: (v) async {
        final file = v['file'] as PlatformFile;
        final rows = bibNumberRows(readSheet(file.name, file.bytes!));
        if (rows.isEmpty) {
          throw const InputProblem(
            'No rows found. The file needs the columns RegistrationNumber and BibNumber.',
          );
        }
        final result = await api.bulkAllotAdminBibs(rows);
        final skipped = [
          for (final s in (result['skipped'] as List?) ?? const [])
            '${(s as Map)['registrationNumber']}: ${s['reason']}',
        ];
        final done = '${asInt(result['updatedCount'])} bib numbers saved';
        if (skipped.isNotEmpty && mounted) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              scrollable: true,
              title: Text('$done, ${skipped.length} skipped'),
              content: Text(skipped.take(50).join('\n')),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          );
        }
        return '$done.';
      },
    ),
    'Bib numbers saved.',
  );
}

/// Alerts and incidents reported by volunteers on the course.
class AdminLiveRaceTab extends StatefulWidget {
  const AdminLiveRaceTab({super.key});

  @override
  State<AdminLiveRaceTab> createState() => _AdminLiveRaceTabState();
}

class _AdminLiveRaceTabState extends AdminState<AdminLiveRaceTab> {
  static bool _open(Json r) => r['status'] != 'RESOLVED';
  static bool _sos(Json r) => r['isSos'] == true;

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Incidents',
        load: api.getAdminIncidents,
        empty: 'No incidents reported',
        note: 'Pull down to refresh during the race.',
        filters: {
          'Open': _open,
          'Open SOS': (r) => _open(r) && _sos(r),
          'Resolved': (r) => !_open(r),
          'All': (_) => true,
        },
        search: (r) => [
          r['type'],
          r['location'],
          r['runnerBib'],
          r['description'],
          (r['volunteer'] as Map?)?['fullName'],
        ],
        searchHint: 'Type, place, bib or volunteer',
        card: _incident,
      ),
    ],
  );

  Widget _incident(Json r) {
    final id = '${r['id']}';
    final volunteer = (r['volunteer'] as Map?) ?? const {};
    final note = '${r['resolutionNote'] ?? ''}';
    return AdminCard(
      title: _sos(r) ? 'SOS: ${adminLabel(r['type'])}' : adminLabel(r['type']),
      status: '${r['status'] ?? 'OPEN'}',
      statusColor: _open(r) && _sos(r) ? adminStatusColor('OPEN_SOS') : null,
      facts: adminFacts([
        '${adminLabel(r['severity'])} severity',
        r['location'],
        if (r['runnerBib'] != null) 'Bib ${r['runnerBib']}',
        formatInstant(r['createdAt']),
        volunteer['fullName'],
        volunteer['phone'],
        if (volunteer['assignedStation'] != null)
          'Stationed at ${volunteer['assignedStation']}',
      ]),
      body: [
        '${r['description'] ?? ''}',
        if (note.isNotEmpty) 'Outcome: $note',
      ].where((t) => t.isNotEmpty).join('\n\n'),
      actions: [
        if (r['status'] == 'OPEN')
          adminAction(
            'Acknowledge',
            () => run(
              () => api.updateAdminIncident(id, 'ACKNOWLEDGED'),
              'Incident acknowledged.',
            ),
          ),
        if (_open(r))
          adminAction(
            'Resolve',
            () => noteRun(
              'Resolve this incident?',
              'What was done (optional)',
              'Resolve',
              (note) => api.updateAdminIncident(id, 'RESOLVED', note),
              'Incident resolved.',
              max: 1000,
            ),
            primary: true,
          ),
      ],
    );
  }
}

/// Volunteer applications and where approved volunteers work.
class AdminVolunteersTab extends StatefulWidget {
  const AdminVolunteersTab({super.key});

  @override
  State<AdminVolunteersTab> createState() => _AdminVolunteersTabState();
}

class _AdminVolunteersTabState extends AdminState<AdminVolunteersTab> {
  static bool _is(Json r, String status) =>
      '${r['status'] ?? 'pending'}'.toLowerCase() == status;
  static bool _assigned(Json r) => '${r['assignedStation'] ?? ''}'.isNotEmpty;

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Volunteers',
        load: api.getAdminVolunteers,
        empty: 'No volunteers yet',
        searchHint: 'Name, email, phone, role or station',
        search: (r) => [
          r['fullName'],
          r['email'],
          r['phone'],
          r['rolePreference'],
          r['assignedRole'],
          r['assignedStation'],
        ],
        filters: {
          'All': (_) => true,
          'Pending': _pending,
          'Approved': (r) => _is(r, 'approved'),
          'Without station': (r) => _is(r, 'approved') && !_assigned(r),
          'Rejected': (r) => _is(r, 'rejected'),
        },
        export: (
          name: 'volunteers',
          header: const [
            'Name',
            'Email',
            'Phone',
            'Status',
            'Preferred role',
            'Assigned role',
            'Station',
            'Sector',
            'T-shirt',
          ],
          row: (r) => [
            r['fullName'],
            r['email'],
            r['phone'],
            r['status'],
            r['rolePreference'],
            r['assignedRole'],
            r['assignedStation'],
            r['assignedSector'],
            r['tShirtSize'],
          ],
        ),
        card: _volunteer,
      ),
    ],
  );

  Widget _volunteer(Json r) {
    final id = '${r['id']}';
    final name = '${r['fullName'] ?? 'Volunteer'}';
    return AdminCard(
      title: name,
      status: '${r['status'] ?? 'pending'}',
      facts: adminFacts([
        r['rolePreference'],
        r['email'],
        r['phone'],
        if (asInt(r['reappealCount']) > 0) 'Asked again',
        if (_assigned(r))
          '${r['assignedRole'] ?? 'Works'} at ${r['assignedStation']}',
      ]),
      body: [
        if (_is(r, 'rejected') && r['rejectionNote'] != null)
          'Rejected: ${r['rejectionNote']}',
        if (r['reappealReason'] != null) 'Appeal: ${r['reappealReason']}',
      ].join('\n'),
      actions: [
        adminAction(
          'Details',
          () => showAdminDetails(context, name, {
            'Applied': formatInstant(r['submittedAt']),
            'Available': (r['availability'] as List?)?.join(', '),
            'T-shirt': r['tShirtSize'],
            'Languages': r['languagesSpoken'],
            'Food': r['dietaryRestrictions'],
            'Medical training': r['medicalCertification'] == true
                ? 'Yes'
                : 'No',
            'Emergency contact': adminFacts([
              r['emergencyContactName'],
              r['emergencyContactPhone'],
            ]),
            'Duty': adminLabel(r['dutyStatus']),
            'Sector': r['assignedSector'],
            'Supervisor': adminFacts([
              r['supervisorName'],
              r['supervisorPhone'],
            ]),
            'Shift starts': formatInstant(r['shiftStart']),
            'Shift ends': formatInstant(r['shiftEnd']),
          }),
        ),
        if (!_is(r, 'rejected'))
          adminAction(
            'Reject',
            () => noteRun(
              'Reject $name?',
              'Note for the volunteer (optional)',
              'Reject',
              (note) => api.rejectAdminVolunteer(id, note),
              'Volunteer rejected.',
            ),
          ),
        if (_is(r, 'approved'))
          adminAction(
            _assigned(r) ? 'Change station' : 'Assign',
            () => _assign(r),
            primary: !_assigned(r),
          )
        else
          adminAction(
            'Approve',
            () =>
                run(() => api.approveAdminVolunteer(id), 'Volunteer approved.'),
            primary: true,
          ),
      ],
    );
  }

  void _assign(Json r) => form(
    'Assign ${r['fullName'] ?? 'volunteer'}',
    AdminForm(
      submit: 'Save',
      intro: 'Leave a field empty to clear it.',
      fields: [
        AdminField(
          'assignedRole',
          'Role',
          min: 0,
          max: 64,
          initial: r['assignedRole'] ?? r['rolePreference'],
        ),
        AdminField(
          'assignedStation',
          'Station',
          min: 0,
          max: 64,
          initial: r['assignedStation'],
        ),
        AdminField(
          'assignedSector',
          'Sector',
          min: 0,
          max: 32,
          initial: r['assignedSector'],
        ),
        AdminField(
          'supervisorName',
          'Supervisor',
          min: 0,
          max: 128,
          initial: r['supervisorName'],
        ),
        AdminField(
          'supervisorPhone',
          'Supervisor mobile',
          min: 0,
          initial: r['supervisorPhone'],
          pattern: r'^(\d{10})?$',
          problem: 'Enter 10 digits',
        ),
        AdminField.dateTime(
          'shiftStart',
          'Shift starts',
          initial: r['shiftStart'],
        ),
        AdminField.dateTime('shiftEnd', 'Shift ends', initial: r['shiftEnd']),
      ],
      save: (v) {
        final start = DateTime.tryParse('${v['shiftStart']}');
        final end = DateTime.tryParse('${v['shiftEnd']}');
        if (start != null && end != null && !end.isAfter(start)) {
          throw const InputProblem('The shift must end after it starts.');
        }
        return api.assignAdminVolunteer(
          '${r['id']}',
          {...v}..removeWhere((_, value) => value == null),
        );
      },
    ),
    'Assignment saved.',
  );
}

/// Applications from content creators.
class AdminCreatorsTab extends StatefulWidget {
  const AdminCreatorsTab({super.key});

  @override
  State<AdminCreatorsTab> createState() => _AdminCreatorsTabState();
}

class _AdminCreatorsTabState extends AdminState<AdminCreatorsTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Creators',
        load: api.getAdminCreators,
        empty: 'No creators yet',
        searchHint: 'Name, email or platform',
        search: (r) => [
          r['fullName'],
          r['stageName'],
          r['email'],
          r['primaryPlatform'],
        ],
        filters: {
          'All': (_) => true,
          'Pending': _pending,
          for (final s in ['Approved', 'Rejected'])
            s: (r) => '${r['status']}'.toLowerCase() == s.toLowerCase(),
        },
        card: _creator,
      ),
    ],
  );

  Widget _creator(Json r) {
    final id = '${r['id']}';
    final name = '${r['fullName'] ?? 'Creator'}';
    final status = '${r['status'] ?? 'pending'}'.toLowerCase();
    Future<void> review(String decision) =>
        api.reviewAdminApplication('influencer', id, decision: decision);
    return AdminCard(
      title: name,
      status: status,
      facts: adminFacts([
        if (r['stageName'] != null) 'Known as ${r['stageName']}',
        r['primaryPlatform'],
        if (r['followerCount'] != null) '${r['followerCount']} followers',
        r['email'],
        r['phone'],
        r['profileUrl'],
      ]),
      actions: [
        if (status != 'rejected')
          adminAction(
            'Reject',
            () => confirmRun(
              'Reject $name?',
              'They are told that the application was not accepted.',
              'Reject',
              () => review('reject'),
              'Creator rejected.',
            ),
          ),
        if (status != 'approved')
          adminAction(
            'Approve',
            () => run(() => review('approve'), 'Creator approved.'),
            primary: true,
          ),
      ],
    );
  }
}

const _roles = {
  'RUNNER': 'Runner',
  'VOLUNTEER': 'Volunteer',
  'INFLUENCER': 'Creator',
  'TEAM_CAPTAIN': 'Team captain',
  'CORPORATE_MANAGER': 'Corporate manager',
  'SCHOOL_COORDINATOR': 'School coordinator',
  'SPONSOR': 'Sponsor',
  'VENDOR': 'Vendor',
  'TOURISM_PARTNER': 'Tourism partner',
  'SUPER_ADMIN': 'Admin',
};

/// The server never lets anyone hand out admin access.
final _openRoles = {..._roles}..remove('SUPER_ADMIN');

const _accountStatuses = {
  'ACTIVE': 'Active',
  'PENDING_ONBOARDING': 'Setting up',
  'PENDING_APPROVAL': 'Waiting for approval',
  'SUSPENDED': 'Suspended',
};

/// Every account, and how many there are of each role.
class AdminUsersTab extends StatefulWidget {
  final String? myId;
  const AdminUsersTab({super.key, this.myId});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends AdminState<AdminUsersTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Users',
        load: () => api.getAdminUsers(limit: 500),
        empty: 'No users yet',
        searchHint: 'Name, email, phone or role',
        search: (u) => [_name(u), u['email'], u['phone'], _roles[u['role']]],
        filters: {
          'All': (_) => true,
          for (final r in _roles.entries) r.value: (u) => u['role'] == r.key,
          'No role yet': (u) => u['role'] == null,
          'Suspended': (u) => u['status'] == 'SUSPENDED',
        },
        actions: [adminAction('Add user', _create, primary: true)],
        card: _user,
      ),
      AdminSection(
        label: 'Roles',
        load: _countRoles,
        empty: 'No accounts yet',
        note: 'Counts cover the 500 newest accounts.',
        card: (r) => AdminCard(
          title: '${r['label']}',
          facts: adminFacts([
            '${r['total']} accounts',
            '${r['active']} active',
            '${r['pending']} waiting',
            '${r['suspended']} suspended',
          ]),
        ),
      ),
    ],
  );

  Future<List<Json>> _countRoles() async {
    final users = await api.getAdminUsers(limit: 500);
    return [
      for (final r in {..._roles, null: 'No role yet'}.entries)
        () {
          final of = users.where((u) => u['role'] == r.key).toList();
          int count(bool Function(String) test) =>
              of.where((u) => test('${u['status']}')).length;
          return <String, dynamic>{
            'label': r.value,
            'total': of.length,
            'active': count((s) => s == 'ACTIVE'),
            'pending': count((s) => s.startsWith('PENDING')),
            'suspended': count((s) => s == 'SUSPENDED'),
          };
        }(),
    ];
  }

  Widget _user(Json u) {
    final id = '${u['id']}';
    final name = _name(u);
    final title = name.isEmpty ? '${u['email'] ?? 'User'}' : name;
    final suspended = u['status'] == 'SUSPENDED';
    final me = id == widget.myId;
    final locked = me || u['role'] == 'SUPER_ADMIN';
    return AdminCard(
      title: me ? '$title (you)' : title,
      status: '${u['status'] ?? 'ACTIVE'}',
      facts: adminFacts([
        _roles[u['role']] ?? 'No role yet',
        u['email'],
        u['phone'],
        if (formatInstant(u['createdAt']).isNotEmpty)
          'Joined ${formatInstant(u['createdAt'])}',
      ]),
      actions: [
        adminAction('Edit', () => _edit(u, locked: locked)),
        if (!locked) ...[
          adminAction(
            suspended ? 'Reactivate' : 'Suspend',
            () => suspended
                ? run(
                    () => api.setAdminUserStatus(id, 'ACTIVE'),
                    'Account reactivated.',
                  )
                : confirmRun(
                    'Suspend $title?',
                    'They cannot use their account until you reactivate it.',
                    'Suspend',
                    () => api.setAdminUserStatus(id, 'SUSPENDED'),
                    'Account suspended.',
                  ),
          ),
          adminAction(
            'Delete',
            () => confirmRun(
              'Delete $title?',
              'The account is removed for good.',
              'Delete',
              () => api.deleteAdminUser(id),
              'Account deleted.',
            ),
          ),
        ],
      ],
    );
  }

  void _edit(Json u, {required bool locked}) => form(
    'Edit account',
    AdminForm(
      submit: 'Save',
      intro: locked
          ? 'Role and status cannot be changed for this account.'
          : null,
      fields: [
        AdminField('firstName', 'First name', max: 64, initial: u['firstName']),
        AdminField('lastName', 'Last name', max: 64, initial: u['lastName']),
        AdminField(
          'email',
          'Email',
          max: 128,
          email: true,
          initial: u['email'],
        ),
        AdminField(
          'phone',
          'Mobile number',
          min: '${u['phone'] ?? ''}'.isEmpty ? 0 : 1,
          max: 20,
          initial: u['phone'],
        ),
        if (!locked) ...[
          AdminField.choice('role', 'Role', {
            if (u['role'] == null) '': 'No role yet',
            ..._openRoles,
          }, initial: '${u['role'] ?? ''}'),
          AdminField.choice(
            'status',
            'Status',
            _accountStatuses,
            initial: '${u['status'] ?? 'ACTIVE'}',
          ),
        ],
      ],
      save: (v) => api.updateAdminUser(
        '${u['id']}',
        // Only what changed, so an odd value already stored does not block the rest.
        {...v}..removeWhere((k, value) => '$value' == '${u[k] ?? ''}'),
      ),
    ),
    'Account saved.',
  );

  void _create() => form(
    'Add user',
    AdminForm(
      submit: 'Create account',
      fields: [
        AdminField.choice('role', 'Role', _openRoles, initial: 'RUNNER'),
        const AdminField('firstName', 'First name', max: 64),
        const AdminField('lastName', 'Last name', max: 64),
        const AdminField('email', 'Email', max: 128, email: true),
        const AdminField('phone', 'Mobile number (optional)', max: 20, min: 0),
        const AdminField(
          'password',
          'Password',
          min: 8,
          max: 128,
          secret: true,
        ),
      ],
      save: (v) => api.createAdminUser({...v}..removeWhere((_, x) => x == '')),
    ),
    'Account created.',
  );
}

const _flags = {
  'canManageRunners': 'Runners',
  'canAllotBibs': 'Bib numbers',
  'canManageVolunteers': 'Volunteers',
  'canManageInfluencers': 'Creators',
  'canManageGroups': 'Teams and groups',
  'canManagePartners': 'Partners',
  'canManageIncidents': 'Incidents',
};

/// What each staff member is meant to look after.
class AdminPermissionsTab extends StatefulWidget {
  const AdminPermissionsTab({super.key});

  @override
  State<AdminPermissionsTab> createState() => _AdminPermissionsTabState();
}

class _AdminPermissionsTabState extends AdminState<AdminPermissionsTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Permissions',
        load: api.getAdminPermissions,
        empty: 'No staff profiles yet',
        note: 'These are recorded for reference. Every admin can still open every section.',
        card: (r) {
          final user = ((r['user'] as Map?) ?? const {})
              .cast<String, dynamic>();
          final name = _name(user);
          final can = [
            for (final f in _flags.entries)
              if (r[f.key] == true) f.value,
          ];
          return AdminCard(
            title: name.isEmpty ? '${user['email'] ?? 'Staff'}' : name,
            status: r['isActive'] == false ? 'Not active' : 'Active',
            statusColor: adminStatusColor(
              r['isActive'] == false ? 'DISABLED' : 'ACTIVE',
            ),
            facts: adminFacts([r['designation'], user['email']]),
            body: can.isEmpty
                ? 'Looks after nothing yet'
                : 'Looks after: ${can.join(', ')}',
            actions: [
              adminAction(
                'Edit',
                () => form(
                  name.isEmpty ? 'Edit permissions' : name,
                  AdminForm(
                    submit: 'Save',
                    fields: [
                      AdminField(
                        'designation',
                        'Position',
                        max: 64,
                        initial: r['designation'],
                      ),
                      for (final f in _flags.entries)
                        AdminField.toggle(
                          f.key,
                          f.value,
                          initial: r[f.key] == true,
                        ),
                      AdminField.toggle(
                        'isActive',
                        'Active',
                        initial: r['isActive'] != false,
                      ),
                    ],
                    save: (v) => api.updateAdminPermissions('${r['id']}', v),
                  ),
                  'Permissions saved.',
                ),
              ),
            ],
          );
        },
      ),
    ],
  );
}
