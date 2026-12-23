import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/errors/api_exception.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';

/// Support Tickets & Payments Ledger tab for [AdminDashboardScreen].
class AdminSupportPaymentsTab extends StatefulWidget {
  const AdminSupportPaymentsTab({super.key});

  @override
  State<AdminSupportPaymentsTab> createState() =>
      _AdminSupportPaymentsTabState();
}

class _AdminSupportPaymentsTabState extends State<AdminSupportPaymentsTab> {
  int _sub = 0; // 0 = Support, 1 = Payments
  bool _loading = true;
  List<Map<String, dynamic>> _tickets = const [];
  List<Map<String, dynamic>> _payments = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        ApiClient().getAdminSupportTickets(),
        ApiClient().getAdminPayments(),
      ]);
      if (!mounted) return;
      setState(() {
        _tickets = res[0];
        _payments = res[1];
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _updateTicketStatus(String id, String status) async {
    try {
      await ApiClient().updateAdminSupportTicket(id, {'status': status});
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _updatePayment(String id, String status) async {
    try {
      await ApiClient().updateAdminPaymentStatus(id, status);
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: Text('Support (${_tickets.length})'),
                  selected: _sub == 0,
                  selectedColor: AppTheme.crimsonSoft,
                  onSelected: (_) => setState(() => _sub = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: Text('Payments (${_payments.length})'),
                  selected: _sub == 1,
                  selectedColor: AppTheme.crimsonSoft,
                  onSelected: (_) => setState(() => _sub = 1),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.crimsonPrimary,
                  ),
                )
              : RefreshIndicator(
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _load,
                  child: _sub == 0 ? _buildTickets() : _buildPayments(),
                ),
        ),
      ],
    );
  }

  Widget _buildTickets() {
    if (_tickets.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No support tickets.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _tickets.length,
      itemBuilder: (_, i) {
        final t = _tickets[i];
        final status = t['status'] as String? ?? 'OPEN';
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t['subject'] as String? ?? 'Ticket',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    MetricBadge(
                      label: status,
                      variant: status == 'OPEN'
                          ? BadgeVariant.warning
                          : BadgeVariant.success,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${t['topic'] ?? 'GENERAL'} • ${t['priority'] ?? 'NORMAL'}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.crimsonPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (t['message'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    t['message'] as String,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
                if (status != 'RESOLVED' && status != 'CLOSED') ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _updateTicketStatus(
                            t['id'] as String,
                            'IN_PROGRESS',
                          ),
                          child: const Text('In Progress'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _updateTicketStatus(
                            t['id'] as String,
                            'RESOLVED',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.successGreen,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Resolve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPayments() {
    if (_payments.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No payment records.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _payments.length,
      itemBuilder: (_, i) {
        final p = _payments[i];
        final status = p['status'] as String? ?? 'PENDING';
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '₹${p['amount'] ?? 0} • ${p['provider'] ?? 'RAZORPAY'}',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        p['userEmail'] as String? ??
                            p['reference'] as String? ??
                            '',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      MetricBadge(
                        label: status,
                        variant: status == 'CAPTURED'
                            ? BadgeVariant.success
                            : BadgeVariant.warning,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (s) => _updatePayment(p['id'] as String, s),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'CAPTURED',
                      child: Text('Mark Captured'),
                    ),
                    PopupMenuItem(
                      value: 'PENDING',
                      child: Text('Mark Pending'),
                    ),
                    PopupMenuItem(
                      value: 'REFUNDED',
                      child: Text('Mark Refunded'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Broadcasts, Audit Logs, and Settings tab for [AdminDashboardScreen].
class AdminBroadcastsLogsTab extends StatefulWidget {
  const AdminBroadcastsLogsTab({super.key});

  @override
  State<AdminBroadcastsLogsTab> createState() => _AdminBroadcastsLogsTabState();
}

class _AdminBroadcastsLogsTabState extends State<AdminBroadcastsLogsTab> {
  int _sub = 0; // 0 = Broadcasts, 1 = Audit Logs, 2 = Settings
  bool _loading = true;
  List<Map<String, dynamic>> _campaigns = const [];
  List<Map<String, dynamic>> _logs = const [];
  List<Map<String, dynamic>> _settings = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        ApiClient().getAdminCampaigns(),
        ApiClient().getAdminAuditLogs(limit: 80),
        ApiClient().getAdminSettings(),
      ]);
      if (!mounted) return;
      setState(() {
        _campaigns = res[0];
        _logs = res[1];
        _settings = res[2];
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createBroadcast() async {
    final titleCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    String audience = 'ALL';
    bool sendNow = true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('New Broadcast'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: msgCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Message'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: audience,
                  decoration: const InputDecoration(labelText: 'Audience'),
                  items: const ['ALL', 'RUNNERS', 'VOLUNTEERS', 'PARTNERS']
                      .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => audience = v);
                  },
                ),
                SwitchListTile(
                  title: const Text('Send Immediately'),
                  value: sendNow,
                  onChanged: (v) => setDlg(() => sendNow = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.crimsonPrimary,
              ),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      try {
        await ApiClient().createAdminCampaign({
          'title': titleCtrl.text.trim(),
          'message': msgCtrl.text.trim(),
          'audience': audience,
          'channel': 'IN_APP',
          'sendNow': sendNow,
        });
        _load();
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
    titleCtrl.dispose();
    msgCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      floatingActionButton: _sub == 0
          ? FloatingActionButton.extended(
              onPressed: _createBroadcast,
              backgroundColor: AppTheme.crimsonPrimary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.campaign_rounded),
              label: const Text('Broadcast'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Broadcasts'),
                    selected: _sub == 0,
                    onSelected: (_) => setState(() => _sub = 0),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Audit Logs'),
                    selected: _sub == 1,
                    onSelected: (_) => setState(() => _sub = 1),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Settings'),
                    selected: _sub == 2,
                    onSelected: (_) => setState(() => _sub = 2),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.crimsonPrimary,
                    ),
                  )
                : RefreshIndicator(
                    color: AppTheme.crimsonPrimary,
                    onRefresh: _load,
                    child: _sub == 0
                        ? _buildCampaigns()
                        : _sub == 1
                        ? _buildLogs()
                        : _buildSettings(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampaigns() {
    if (_campaigns.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No broadcasts yet.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      itemCount: _campaigns.length,
      itemBuilder: (_, i) {
        final c = _campaigns[i];
        final status = c['status'] as String? ?? 'DRAFT';
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: StatusCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c['title'] as String? ?? 'Campaign',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    MetricBadge(
                      label: status,
                      variant: status == 'SENT'
                          ? BadgeVariant.success
                          : BadgeVariant.warning,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  c['message'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slateMuted,
                  ),
                ),
                if (status != 'SENT') ...[
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () async {
                      await ApiClient().sendAdminCampaign(c['id'] as String);
                      _load();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.crimsonPrimary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Send Now'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLogs() {
    if (_logs.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No audit logs.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _logs.length,
      itemBuilder: (_, i) {
        final l = _logs[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          child: StatusCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l['action'] ?? 'ACTION'} • ${l['targetType'] ?? ''}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l['summary'] as String? ?? l['details'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slateMuted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettings() {
    if (_settings.isEmpty) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No platform settings.')),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _settings.length,
      itemBuilder: (_, i) {
        final s = _settings[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          child: StatusCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['key'] as String? ?? '',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        s['value'] as String? ?? '',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.slateMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
