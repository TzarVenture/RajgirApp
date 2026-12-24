import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import 'admin_widgets.dart';

const _topics = {
  'GENERAL': 'General',
  'REGISTRATION': 'Registration',
  'PAYMENT': 'Payment',
  'KIT': 'Race kit',
  'RESULTS': 'Results',
  'VOLUNTEER': 'Volunteering',
  'PARTNER': 'Partners',
};
const _priorities = {
  'LOW': 'Low',
  'NORMAL': 'Normal',
  'HIGH': 'High',
  'URGENT': 'Urgent',
};

/// Questions and problems people sent to the organisers.
class AdminSupportTab extends StatefulWidget {
  const AdminSupportTab({super.key});

  @override
  State<AdminSupportTab> createState() => _AdminSupportTabState();
}

class _AdminSupportTabState extends AdminState<AdminSupportTab> {
  static bool _open(Json r) => r['status'] != 'RESOLVED';

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Support',
        load: api.getAdminSupportTickets,
        empty: 'No support tickets',
        searchHint: 'Name, email, ticket number or subject',
        search: (r) => [
          r['requesterName'],
          r['requesterEmail'],
          r['ticketNumber'],
          r['subject'],
          r['registrationNumber'],
        ],
        filters: {
          'Open': _open,
          'Urgent': (r) =>
              _open(r) && const {'HIGH', 'URGENT'}.contains(r['priority']),
          'Resolved': (r) => !_open(r),
          'All': (_) => true,
        },
        actions: [adminAction('Add a ticket', _create, primary: true)],
        card: _ticket,
      ),
    ],
  );

  Widget _ticket(Json r) {
    final id = '${r['id']}';
    final status = '${r['status'] ?? 'OPEN'}';
    final note = '${r['resolutionNote'] ?? ''}';
    return AdminCard(
      title: '${r['subject'] ?? 'Ticket'}',
      status: status,
      facts: adminFacts([
        r['ticketNumber'],
        _topics[r['category']] ?? adminLabel(r['category']),
        if (r['priority'] != 'NORMAL') '${adminLabel(r['priority'])} priority',
        r['requesterName'],
        adminLabel(r['requesterRole']),
        r['requesterEmail'],
        r['registrationNumber'],
        formatInstant(r['createdAt']),
      ]),
      body: [
        '${r['message'] ?? ''}',
        if (note.isNotEmpty) 'Answer: $note',
      ].where((t) => t.isNotEmpty).join('\n\n'),
      actions: [
        if (status == 'OPEN')
          adminAction(
            'Start',
            () => run(
              () => api.updateAdminSupportTicket(id, {'status': 'IN_PROGRESS'}),
              'Marked as in progress.',
            ),
          ),
        if (_open(r))
          adminAction(
            'Resolve',
            () => noteRun(
              'Resolve this ticket?',
              'Answer, shown to the person (optional)',
              'Resolve',
              (answer) => api.updateAdminSupportTicket(id, {
                'status': 'RESOLVED',
                if (answer.isNotEmpty) 'resolutionNote': answer,
              }),
              'Ticket resolved.',
              max: 500,
              initial: note,
            ),
            primary: true,
          ),
      ],
    );
  }

  void _create() => form(
    'Add a ticket',
    AdminForm(
      submit: 'Add ticket',
      intro: 'For questions that came by phone, email or at the desk.',
      fields: const [
        AdminField('requesterName', 'Name', max: 120),
        AdminField('requesterEmail', 'Email', max: 160, email: true),
        AdminField.choice('category', 'Topic', _topics, initial: 'GENERAL'),
        AdminField.choice(
          'priority',
          'Priority',
          _priorities,
          initial: 'NORMAL',
        ),
        AdminField('subject', 'Subject', max: 200),
        AdminField('message', 'Message', max: 4000, lines: 3),
      ],
      save: api.createAdminSupportTicket,
    ),
    'Ticket added.',
  );
}

const _audiences = {
  'ALL_USERS': 'Everyone',
  'ALL_RUNNERS': 'All runners',
  'RUNNERS_AWAITING_RACE': 'Runners who have not chosen a race',
  'VOLUNTEERS': 'Volunteers',
};

/// Messages to many people at once.
class AdminBroadcastsTab extends StatefulWidget {
  const AdminBroadcastsTab({super.key});

  @override
  State<AdminBroadcastsTab> createState() => _AdminBroadcastsTabState();
}

class _AdminBroadcastsTabState extends AdminState<AdminBroadcastsTab> {
  static bool _sent(Json r) => r['status'] == 'SENT';

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Broadcasts',
        load: api.getAdminCampaigns,
        empty: 'No broadcasts yet',
        filters: {
          'All': (_) => true,
          'Sent': _sent,
          'Drafts': (r) => !_sent(r),
        },
        actions: [adminAction('New broadcast', _create, primary: true)],
        card: _broadcast,
      ),
    ],
  );

  Widget _broadcast(Json r) => AdminCard(
    title: '${r['title'] ?? ''}',
    status: '${r['status'] ?? 'DRAFT'}',
    facts: adminFacts([
      _audiences[r['audience']] ?? adminLabel(r['audience']),
      if (_sent(r)) '${r['recipientCount'] ?? 0} people',
      formatInstant(r['sentAt'] ?? r['createdAt']),
      if (r['createdByEmail'] != null) 'by ${r['createdByEmail']}',
    ]),
    body: '${r['message'] ?? ''}',
    actions: [
      if (!_sent(r))
        adminAction(
          'Send now',
          () => confirmRun(
            'Send this broadcast?',
            'It goes to: ${_audiences[r['audience']] ?? r['audience']}. It cannot be taken back.',
            'Send',
            () => api.sendAdminCampaign('${r['id']}'),
            'Sent.',
          ),
          primary: true,
        ),
    ],
  );

  void _create() => form(
    'New broadcast',
    AdminForm(
      submit: 'Save',
      fields: const [
        AdminField.choice(
          'audience',
          'Who gets it',
          _audiences,
          initial: 'ALL_RUNNERS',
        ),
        AdminField('title', 'Title', max: 160),
        AdminField('message', 'Message', max: 2000, lines: 3),
        AdminField.toggle(
          'sendNow',
          'Send now',
          hint: 'It cannot be taken back. Leave this off to save a draft.',
        ),
      ],
      save: (v) async {
        await api.createAdminCampaign({...v, 'channel': 'IN_APP'});
        return v['sendNow'] == true ? 'Broadcast sent.' : 'Saved as a draft.';
      },
    ),
    'Saved.',
  );
}

/// Who changed what.
class AdminAuditTab extends StatefulWidget {
  const AdminAuditTab({super.key});

  @override
  State<AdminAuditTab> createState() => _AdminAuditTabState();
}

class _AdminAuditTabState extends AdminState<AdminAuditTab> {
  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Audit log',
        load: () => api.getAdminAuditLogs(limit: 500),
        empty: 'Nothing recorded yet',
        note: 'The latest changes made by staff.',
        searchHint: 'Person, action or record',
        search: (r) => [
          r['summary'],
          r['actorEmail'],
          adminLabel(r['action']),
          adminLabel(r['targetType']),
        ],
        export: (
          name: 'audit-log',
          header: const ['When', 'Who', 'Action', 'Record', 'Summary'],
          row: (r) => [
            formatInstant(r['createdAt']),
            r['actorEmail'],
            r['action'],
            r['targetType'],
            r['summary'],
          ],
        ),
        card: (r) => AdminCard(
          title: '${r['summary'] ?? adminLabel(r['action'])}',
          facts: adminFacts([
            adminLabel(r['action']),
            r['actorEmail'],
            formatInstant(r['createdAt']),
          ]),
        ),
      ),
    ],
  );
}

/// Named values kept for the website.
class AdminSettingsTab extends StatefulWidget {
  const AdminSettingsTab({super.key});

  @override
  State<AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends AdminState<AdminSettingsTab> {
  List<Json> _settings = const [];

  @override
  Widget build(BuildContext context) => AdminSections(
    key: list,
    sections: [
      AdminSection(
        label: 'Settings',
        load: () async => _settings = await api.getAdminSettings(),
        empty: 'No settings yet',
        note: 'These are saved for later use. The website and app do not read them yet.',
        searchHint: 'Name, value or group',
        search: (r) => [r['key'], r['value'], r['category'], r['description']],
        actions: [adminAction('Add setting', _edit, primary: true)],
        card: (r) => AdminCard(
          title: '${r['description'] ?? adminLabel(r['key'])}',
          facts: adminFacts([r['key'], adminLabel(r['category'])]),
          body: '${r['value'] ?? ''}',
          actions: [adminAction('Change', () => _edit(r))],
        ),
      ),
    ],
  );

  void _edit([Json? r]) => form(
    r == null ? 'Add setting' : '${r['key']}',
    AdminForm(
      submit: 'Save',
      fields: [
        if (r == null)
          const AdminField(
            'key',
            'Name',
            max: 80,
            pattern: r'^[a-z0-9_]+$',
            problem: 'Use small letters, numbers and underscores',
            hint: 'It cannot be changed later.',
          ),
        AdminField('value', 'Value', max: 500, lines: 2, initial: r?['value']),
        AdminField(
          'category',
          'Group',
          max: 40,
          initial: r?['category'] ?? 'GENERAL',
        ),
        AdminField(
          'description',
          'What it is for (optional)',
          min: 0,
          max: 200,
          initial: r?['description'],
        ),
      ],
      save: (v) {
        // Saving an existing name would replace its value without asking.
        if (r == null && _settings.any((s) => s['key'] == v['key'])) {
          throw const InputProblem('This name is already used.');
        }
        return api.upsertAdminSetting({
          if (r != null) 'key': r['key'],
          ...v,
          'category': '${v['category']}'.toUpperCase(),
        });
      },
    ),
    'Setting saved.',
  );
}
