import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../models/support_model.dart';
import '../../models/support_content.dart';
import '../../core/storage/session_storage.dart';
import '../../models/user_model.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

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
        title: Text(widget.customTitle ?? 'Help & Support Desk'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadTickets,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.crimsonPrimary,
          unselectedLabelColor: AppTheme.slateMuted,
          indicatorColor: AppTheme.crimsonPrimary,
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
              child: const Row(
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
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Ticket ${_lastCreated!.ticketNumber} Created',
                          style: const TextStyle(
                            color: AppTheme.successGreen,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        MetricBadge(
                          label: _lastCreated!.priority,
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
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => _tabController.animateTo(1),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text(
                        'View in My Tickets →',
                        style: TextStyle(
                          color: AppTheme.successGreen,
                          fontWeight: FontWeight.w700,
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
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.crimsonBorder),
                ),
                child: Text(
                  _formError!,
                  style: const TextStyle(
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
                      borderRadius: BorderRadius.circular(12),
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
          borderRadius: BorderRadius.circular(12),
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
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: selected ? activeColor : AppTheme.obsidianHeadings,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: AppTheme.slateMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMyTicketsTab() {
    if (_isLoadingTickets) {
      return const Center(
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
                style: const TextStyle(color: AppTheme.crimsonPrimary),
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
              const Icon(
                Icons.inbox_outlined,
                size: 52,
                color: AppTheme.coolGrey,
              ),
              const SizedBox(height: 12),
              const Text(
                'No Support Tickets Yet',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Have a question about your bib, payment, or roster? Raise a ticket and our helpdesk will respond.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.slateMuted),
              ),
              const SizedBox(height: 20),
              CustomButton(
                text: 'Raise a Ticket',
                onPressed: () => _tabController.animateTo(0),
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      t.ticketNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppTheme.obsidianHeadings,
                      ),
                    ),
                    Row(
                      children: [
                        if (t.priority == 'URGENT') ...[
                          const MetricBadge(
                            label: 'URGENT',
                            variant: BadgeVariant.primary,
                          ),
                          const SizedBox(width: 6),
                        ],
                        MetricBadge(
                          label: t.status,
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
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  t.message,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.charcoalBody,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${t.category} • ${_formatDate(t.createdAt)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.slateMuted,
                  ),
                ),
                if (t.resolutionNote != null &&
                    t.resolutionNote!.isNotEmpty) ...[
                  const Divider(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Helpdesk Resolution',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.successGreen,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t.resolutionNote!,
                          style: const TextStyle(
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
    Widget card(Widget child, {Color? color}) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: child,
    );
    Widget contact(IconData icon, String title, String value, String note) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.crimsonSoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 18, color: AppTheme.crimsonPrimary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slateMuted,
                      ),
                    ),
                    SelectableText(
                      value,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      note,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.coolGrey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.crimsonSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            d.badge,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.crimsonPrimary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          d.title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppTheme.obsidianHeadings,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          d.subtitle,
          style: const TextStyle(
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
                const Icon(
                  Icons.verified_user_outlined,
                  color: AppTheme.successGreen,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Authenticated Identity',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      Text(
                        widget.me!.fullName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Your account details are linked automatically to every inquiry, for faster resolution without back-and-forth emails.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.slateMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            color: const Color(0xFFF0FDF4),
          ),
        const SizedBox(height: 18),
        const Text(
          'Knowledge Base & Frequently Asked Questions',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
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
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'No answers match your search. Raise a ticket and our team will help.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.slateMuted),
            ),
          ),
        for (final f in faqs)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderLight),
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
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      f.question,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                children: [
                  Text(
                    f.answer,
                    style: const TextStyle(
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
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              contact(
                Icons.mail_outline_rounded,
                'Official Helpdesk Email',
                d.deskEmail,
                d.slaNote,
              ),
              contact(
                Icons.call_outlined,
                'Helplines',
                d.deskPhone,
                'Available 09:00 AM – 06:00 PM IST',
              ),
              if (isRunner) ...[
                contact(
                  Icons.storefront_outlined,
                  'Expo Help Desk (In-Person)',
                  'Kund Ground, Rajgir',
                  'Operating during expo hours: 10:00 AM - 8:00 PM, 10:00 AM - 6:00 PM',
                ),
                const Text(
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
