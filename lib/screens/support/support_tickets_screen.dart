import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/support_model.dart';
import '../../models/support_content.dart';
import '../../core/storage/session_storage.dart';
import '../../models/user_model.dart';
import '../../widgets/contact.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

/// The name of a ticket topic. A few topics share an id between desks, so a topic that is not on
/// [desk] is written out from its id.
String supportTopicLabel(SupportDesk desk, String id) {
  if (id == 'OTHER') return 'Other enquiry';
  for (final t in desk.topics) {
    if (t.id == id) return t.label;
  }
  final words = id.replaceAll('_', ' ').toLowerCase().trim();
  return words.isEmpty ? '' : words[0].toUpperCase() + words.substring(1);
}

({String label, String hint}) supportStatus(String status) => switch (status
    .toUpperCase()) {
  'IN_PROGRESS' => (label: 'In progress', hint: 'Someone is working on it.'),
  'RESOLVED' ||
  'CLOSED' => (label: 'Resolved', hint: 'Answered. See the reply below.'),
  _ => (label: 'Open', hint: 'Received. Race operations will pick it up.'),
};

class SupportTicketsScreen extends StatefulWidget {
  final ApiRole? userRole;
  final String? customTitle;
  const SupportTicketsScreen({super.key, this.userRole, this.customTitle});

  @override
  State<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends State<SupportTicketsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ApiClient _api = ApiClient();

  // Ticket creation form
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();

  late List<SupportTopicOption> _topics;
  late SupportDesk _desk;
  ApiUser? _me;
  late String _selectedTopic;
  String _selectedPriority = 'NORMAL';
  bool _isSubmitting = false;
  String? _formError;
  CreatedTicketResponse? _lastCreated;

  // Ticket history
  bool _isLoadingTickets = true;
  String? _listError;
  List<SupportTicket> _tickets = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _desk =
        kSupportDesks[widget.userRole?.name ?? ''] ?? kSupportDesks['RUNNER']!;
    // Topic ids match the website's helpdesk (frontend/src/lib/supportData.ts / portalSupportConfig.ts).
    _topics = _desk.topics
        .map((t) => SupportTopicOption(id: t.id, label: t.label))
        .toList();
    SessionStorage.getCachedUser().then((u) {
      if (mounted) setState(() => _me = u);
    });
    _selectedTopic = _topics.first.id;
    _loadTickets();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    setState(() {
      _isLoadingTickets = true;
      _listError = null;
    });

    try {
      final raw = await _api.getMySupportTickets();
      final parsed = raw
          .whereType<Map>()
          .map((e) => SupportTicket.fromJson(e.cast<String, dynamic>()))
          .toList();
      if (mounted) {
        setState(() {
          _tickets = parsed;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _listError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _listError = 'Failed to load your support tickets.');
      }
    } finally {
      if (mounted) setState(() => _isLoadingTickets = false);
    }
  }

  Future<void> _submitTicket() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _formError = null;
    });

    try {
      final res = await _api.createSupportTicket(
        topic: _selectedTopic,
        priority: _selectedPriority,
        subject: _subjectController.text.trim(),
        message: _messageController.text.trim(),
      );

      final created = CreatedTicketResponse.fromJson(res);
      _subjectController.clear();
      _messageController.clear();

      if (mounted) {
        setState(() {
          _lastCreated = created;
          _isSubmitting = false;
        });
        await _loadTickets();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _formError = e.message;
          _isSubmitting = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _formError = 'Could not submit your ticket. Please try again.';
          _isSubmitting = false;
        });
      }
    }
  }

  BadgeVariant _statusBadge(String status) {
    switch (status.toUpperCase()) {
      case 'RESOLVED':
      case 'CLOSED':
        return BadgeVariant.success;
      case 'IN_PROGRESS':
        return BadgeVariant.gold;
      default:
        return BadgeVariant.primary;
    }
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
    } catch (_) {
      return iso;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Text(widget.customTitle ?? 'Help & support'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadTickets,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            const Tab(text: 'Help & FAQ'),
            const Tab(text: 'Raise a Ticket'),
            Tab(text: 'My Tickets (${_tickets.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _SupportFaqTab(
            desk: _desk,
            me: _me,
            role: widget.userRole,
            onRaise: () => _tabController.animateTo(1),
          ),
          _buildRaiseTicketTab(),
          _buildMyTicketsTab(),
        ],
      ),
    );
  }

  Widget _buildRaiseTicketTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusCard(
              backgroundColor: AppTheme.warmHeritage,
              border: Border.all(color: AppTheme.stupaGoldBorder),
              child: Row(
                children: [
                  Icon(
                    Icons.support_agent_rounded,
                    color: AppTheme.stupaGoldDark,
                    size: 28,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tickets are linked directly to your verified Rajgir Marathon account and registration number for faster resolution.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.charcoalBody,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (_lastCreated != null) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.successSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(
                          'Ticket ${_lastCreated!.ticketNumber} Created',
                          style: TextStyle(
                            color: AppTheme.successGreen,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                        MetricBadge(
                          label: _lastCreated!.priority == 'URGENT'
                              ? 'Urgent'
                              : 'Normal',
                          variant: BadgeVariant.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Subject: ${_lastCreated!.subject}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Expected Resolution: ${_lastCreated!.expectedResolution}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => _tabController.animateTo(2),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: Text(
                        'View in My Tickets →',
                        style: TextStyle(
                          color: AppTheme.successGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            if (_formError != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.crimsonSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.crimsonBorder),
                ),
                child: Text(
                  _formError!,
                  style: TextStyle(
                    color: AppTheme.crimsonPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            StatusCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Topic',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedTopic,
                        items: _topics
                            .map(
                              (t) => DropdownMenuItem(
                                value: t.id,
                                child: Text(
                                  t.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedTopic = v);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'Priority',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _priorityChip(
                          id: 'NORMAL',
                          title: 'Normal',
                          subtitle: '24h SLA',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _priorityChip(
                          id: 'URGENT',
                          title: 'Urgent',
                          subtitle: '2-4h Race Ops',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  CustomTextField(
                    controller: _subjectController,
                    label: 'Subject',
                    hint: 'Brief summary of your issue',
                    validator: (v) {
                      final s = v?.trim() ?? '';
                      if (s.length < 3 || s.length > 100) {
                        return 'Subject must be 3 to 100 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  CustomTextField(
                    controller: _messageController,
                    label: 'Message',
                    hint: 'Describe the issue in detail (minimum 10 characters)...',
                    maxLines: 5,
                    validator: (v) {
                      final m = v?.trim() ?? '';
                      if (m.length < 10 || m.length > 1500) {
                        return 'Message must be 10 to 1500 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 22),

                  CustomButton(
                    text: 'Submit Support Ticket',
                    icon: Icons.send_rounded,
                    isLoading: _isSubmitting,
                    width: double.infinity,
                    onPressed: _submitTicket,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priorityChip({
    required String id,
    required String title,
    required String subtitle,
  }) {
    final selected = _selectedPriority == id;
    final isUrgent = id == 'URGENT';
    final activeColor = isUrgent
        ? AppTheme.crimsonPrimary
        : AppTheme.obsidianHeadings;

    return GestureDetector(
      onTap: () => setState(() => _selectedPriority = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.08)
              : AppTheme.inputFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? activeColor : AppTheme.borderLight,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: selected ? activeColor : AppTheme.obsidianHeadings,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11, color: AppTheme.slateMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyTicketsTab() {
    if (_isLoadingTickets) {
      return Center(
        child: CircularProgressIndicator(color: AppTheme.crimsonPrimary),
      );
    }

    if (_listError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _listError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.crimsonPrimary),
              ),
              const SizedBox(height: 12),
              CustomButton(text: 'Retry', onPressed: _loadTickets),
            ],
          ),
        ),
      );
    }

    if (_tickets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.inbox_outlined, size: 52, color: AppTheme.coolGrey),
              const SizedBox(height: 12),
              const Text(
                'No Support Tickets Yet',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Have a question about your bib, payment, or roster? Raise a ticket and our helpdesk will respond.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: 'Raise a Ticket',
                onPressed: () => _tabController.animateTo(1),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTickets,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _tickets.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final t = _tickets[index];
          return StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      t.ticketNumber,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (t.priority == 'URGENT') ...[
                          const MetricBadge(
                            label: 'Urgent',
                            variant: BadgeVariant.primary,
                          ),
                          const SizedBox(width: 6),
                        ],
                        MetricBadge(
                          label: supportStatus(t.status).label,
                          variant: _statusBadge(t.status),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  t.subject,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  t.message,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.charcoalBody,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${supportTopicLabel(_desk, t.category)} • ${_formatDate(t.createdAt)}\n${supportStatus(t.status).hint}',
                  style: TextStyle(fontSize: 11, color: AppTheme.slateMuted),
                ),
                if (t.resolutionNote != null &&
                    t.resolutionNote!.isNotEmpty) ...[
                  const Divider(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.successSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Helpdesk Resolution',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.successGreen,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t.resolutionNote!,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.charcoalBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Website helpdesk landing: desk header, linked identity, searchable FAQ, direct contacts.
class _SupportFaqTab extends StatefulWidget {
  final SupportDesk desk;
  final ApiUser? me;
  final ApiRole? role;
  final VoidCallback onRaise;
  const _SupportFaqTab({
    required this.desk,
    required this.me,
    required this.role,
    required this.onRaise,
  });

  @override
  State<_SupportFaqTab> createState() => _SupportFaqTabState();
}

class _SupportFaqTabState extends State<_SupportFaqTab>
    with AutomaticKeepAliveClientMixin {
  String _cat = 'all';
  String _q = '';
  String? _supervisor, _supervisorPhone;

  @override
  void initState() {
    super.initState();
    if (widget.role == ApiRole.VOLUNTEER) _loadSupervisor();
  }

  Future<void> _loadSupervisor() async {
    try {
      final v = (await ApiClient().getVolunteerMe())?.volunteer;
      if (!mounted || v == null) return;
      setState(() {
        _supervisor = v.supervisorName;
        _supervisorPhone = v.supervisorPhone;
      });
    } catch (_) {
      // The other contacts are enough without it.
    }
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final d = widget.desk;
    final q = _q.toLowerCase();
    final faqs = d.faqs
        .where((f) => _cat == 'all' || f.category == _cat)
        .where(
          (f) =>
              q.isEmpty ||
              f.question.toLowerCase().contains(q) ||
              f.answer.toLowerCase().contains(q),
        )
        .toList();
    final isRunner = widget.role == null || widget.role == ApiRole.RUNNER;
    final isVolunteer = widget.role == ApiRole.VOLUNTEER;
    Widget card(Widget child, {Color? color}) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: child,
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.crimsonSoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            d.badge,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.crimsonPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          d.title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          d.subtitle,
          style: TextStyle(
            fontSize: 13,
            color: AppTheme.slateMuted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        if (widget.me != null)
          card(
            Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: AppTheme.successGreen,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Authenticated Identity',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      Text(
                        widget.me!.fullName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Your account details are linked automatically to every inquiry, for faster resolution without back-and-forth emails.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            color: AppTheme.successSoft,
          ),
        const SizedBox(height: 18),
        Text(
          'Knowledge Base & Frequently Asked Questions',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          onChanged: (v) => setState(() => _q = v.trim()),
          decoration: const InputDecoration(
            hintText: 'Search help topics...',
            prefixIcon: Icon(Icons.search_rounded),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: d.categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(d.categories[i].label),
              selected: _cat == d.categories[i].id,
              onSelected: (_) => setState(() => _cat = d.categories[i].id),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (faqs.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'No answers match your search. Raise a ticket and our team will help.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.slateMuted),
            ),
          ),
        for (final f in faqs)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            color: AppTheme.surfaceElevated,
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: AppTheme.borderLight),
            ),
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.categoryLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      f.question,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                children: [
                  Text(
                    f.answer,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.charcoalBody,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: widget.onRaise,
            icon: const Icon(Icons.support_agent_rounded, size: 18),
            label: const Text('Still need help? Raise a ticket'),
          ),
        ),
        const SizedBox(height: 18),
        card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Direct Contact',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              if (isVolunteer) ...[
                const ContactRow(
                  icon: Icons.sos_rounded,
                  title: 'Medical SOS and incident escalation',
                  value: EventContacts.medicalSos,
                  note: 'For medical emergencies on the course',
                ),
                if ((_supervisorPhone ?? '').isNotEmpty)
                  ContactRow(
                    icon: Icons.person_outline_rounded,
                    title: 'Your sector supervisor',
                    value: _supervisorPhone!,
                    note: _supervisor,
                  ),
                const ContactRow(
                  icon: Icons.settings_input_antenna_rounded,
                  title: 'VHF radio protocol',
                  value: 'Channel 4 (Field & Course Safety)',
                ),
              ],
              ContactRow(
                icon: Icons.mail_outline_rounded,
                title: 'Official Helpdesk Email',
                value: d.deskEmail,
                note: d.slaNote,
              ),
              ContactRow(
                icon: Icons.call_outlined,
                title: isVolunteer
                    ? 'Volunteer operations control desk'
                    : 'Helplines',
                value: d.deskPhone,
                note: isVolunteer
                    ? 'Operational 05:00 AM – 08:00 PM IST'
                    : widget.role == ApiRole.INFLUENCER
                    ? 'Available 08:00 AM – 08:00 PM IST'
                    : 'Available 09:00 AM – 06:00 PM IST',
              ),
              if (isVolunteer)
                Text(
                  'Urgent race morning inquiries: call the control desk or use radio channel 4. Tickets are not watched live on race morning.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.charcoalBody,
                    height: 1.4,
                  ),
                ),
              if (isRunner) ...[
                const ContactRow(
                  icon: Icons.storefront_outlined,
                  title: 'Expo Help Desk (In-Person)',
                  value: 'Kund Ground, Rajgir',
                  note:
                      'Friday 10:00 AM - 8:00 PM, Saturday 10:00 AM - 6:00 PM',
                ),
                Text(
                  'Urgent race morning inquiries: on-site helpdesks and technical timing desks open from 04:30 AM at the main start/finish arena.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.charcoalBody,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
