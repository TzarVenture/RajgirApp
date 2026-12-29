import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../widgets/ui.dart';

/// Messages with the volunteer desk (website /dashboard/volunteer/messages).
class VolunteerDeskScreen extends StatefulWidget {
  /// Defaults to the volunteer desk; vendors pass their expo-desk thread.
  final String title;
  final String mineRole;
  final String emptyMessage;
  final Future<List<Map<String, dynamic>>> Function()? load;
  final Future<void> Function(String body)? send;
  const VolunteerDeskScreen({
    super.key,
    this.title = 'Volunteer desk',
    this.mineRole = 'VOLUNTEER',
    this.emptyMessage =
        'Ask the volunteer desk about your shift, station or kit.',
    this.load,
    this.send,
  });

  @override
  State<VolunteerDeskScreen> createState() => _VolunteerDeskScreenState();
}

class _VolunteerDeskScreenState extends State<VolunteerDeskScreen> {
  final _api = ApiClient();
  final _ctrl = TextEditingController();
  List<Map<String, dynamic>>? _messages;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await (widget.load ?? _api.getVolunteerMessages)();
      if (mounted) {
        setState(() {
          _messages = m;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    final ok = await runWithSnack(
      context,
      () => (widget.send ?? _api.sendVolunteerMessage)(text),
    );
    if (ok) {
      _ctrl.clear();
      await _load();
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final list = _messages;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: list == null
                  ? (_error != null
                        ? ListView(
                            children: [
                              ErrorState(message: _error!, onRetry: _load),
                            ],
                          )
                        : const SkeletonList(count: 4, height: 70))
                  : list.isEmpty
                  ? ListView(
                      children: [
                        EmptyState(
                          icon: Icons.forum_outlined,
                          title: 'No messages yet',
                          message: widget.emptyMessage,
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _bubble(list[i]),
                    ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                border: Border(top: BorderSide(color: AppTheme.borderLight)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Message the volunteer desk',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Send',
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(Map<String, dynamic> m) {
    final role = '${m['authorRole'] ?? ''}';
    final mine = role == widget.mineRole;
    final system = role == 'SYSTEM';
    final when = DateTime.tryParse('${m['createdAt'] ?? ''}')?.toLocal();
    final time = when == null ? '' : DateFormat('d MMM, h:mm a').format(when);
    if (system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Text(
            '${m['body'] ?? ''} · $time',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
          ),
        ),
      );
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: mine ? AppTheme.inkSurface : AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(18),
          border: mine ? null : Border.all(color: AppTheme.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!mine)
              Text(
                '${m['authorName'] ?? 'Volunteer desk'}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.crimsonPrimary,
                ),
              ),
            Text(
              '${m['body'] ?? ''}',
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: mine ? Colors.white : AppTheme.obsidianHeadings,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              time,
              style: TextStyle(
                fontSize: 11,
                color: mine ? const Color(0xB3FFFFFF) : AppTheme.slateMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
