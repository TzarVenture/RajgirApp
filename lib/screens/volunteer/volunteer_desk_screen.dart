import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../widgets/ui.dart';

/// Messages & Live Updates with the volunteer desk or expo desk
/// (matches website `/dashboard/volunteer/messages` & `/dashboard/vendor/messages`).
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

class _VolunteerDeskScreenState extends State<VolunteerDeskScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  late final TabController _tabs;
  List<Map<String, dynamic>>? _messages;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _load() async {
    try {
      final m = await (widget.load ?? _api.getVolunteerMessages)();
      if (mounted) {
        setState(() {
          _messages = m;
          _error = null;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await runWithSnack(
      context,
      () => (widget.send ?? _api.sendVolunteerMessage)(text),
    );
    if (ok) {
      _ctrl.clear();
      await _load();
      if (mounted && _tabs.index != 0) _tabs.animateTo(0);
    }
    if (mounted) setState(() => _sending = false);
  }

  String _timeOf(Map<String, dynamic> m) {
    final when = DateTime.tryParse('${m['createdAt'] ?? ''}')?.toLocal();
    return when == null ? '' : DateFormat('d MMM yyyy, h:mm a').format(when);
  }

  (IconData, Color) _updateStyle(String body) {
    final low = body.toLowerCase();
    if (low.contains('cancelled') || low.contains('rejected')) {
      return (Icons.cancel_outlined, AppTheme.errorRed);
    }
    if (low.contains('payment confirmed') || low.contains('approved')) {
      return (Icons.check_circle_outline_rounded, AppTheme.successGreen);
    }
    if (low.contains('changes requested')) {
      return (Icons.edit_note_rounded, AppTheme.warningOrange);
    }
    if (low.contains('interest') || low.contains('appeal')) {
      return (Icons.front_hand_outlined, const Color(0xFF1D4ED8));
    }
    return (Icons.info_outline_rounded, AppTheme.slateMuted);
  }

  @override
  Widget build(BuildContext context) {
    final all = _messages;
    final chats = all == null
        ? const <Map<String, dynamic>>[]
        : all.where((m) => '${m['authorRole'] ?? ''}' != 'SYSTEM').toList();
    final updates = all == null
        ? const <Map<String, dynamic>>[]
        : all
              .where((m) => '${m['authorRole'] ?? ''}' == 'SYSTEM')
              .toList()
              .reversed
              .toList();
    final hint = 'Message the ${widget.title.toLowerCase()}…';

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                  const SizedBox(width: 6),
                  const Flexible(
                    child: Text(
                      'Messages',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _countPill(chats.length, _tabs.index == 0),
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.show_chart_rounded, size: 16),
                  const SizedBox(width: 6),
                  const Flexible(
                    child: Text(
                      'Live Updates',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _countPill(updates.length, _tabs.index == 1),
                ],
              ),
            ),
          ],
        ),
      ),
      body: all == null
          ? (_error != null
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [ErrorState(message: _error!, onRetry: _load)],
                  )
                : const SkeletonList(count: 4, height: 76))
          : TabBarView(
              controller: _tabs,
              children: [
                // Tab 1: Direct Messages + composer
                Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        color: AppTheme.crimsonPrimary,
                        onRefresh: _load,
                        child: chats.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.all(24),
                                children: [
                                  EmptyState(
                                    icon: Icons.forum_outlined,
                                    title: 'No messages yet',
                                    message: widget.emptyMessage,
                                  ),
                                ],
                              )
                            : ListView.builder(
                                controller: _scroll,
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.all(16),
                                itemCount: chats.length,
                                itemBuilder: (_, i) => _bubble(chats[i]),
                              ),
                      ),
                    ),
                    SafeArea(
                      top: false,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          border: Border(
                            top: BorderSide(color: AppTheme.borderLight),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _ctrl,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 2000,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: InputDecoration(
                                  hintText: hint,
                                  counterText: '',
                                  filled: true,
                                  fillColor: AppTheme.inputFill,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(
                                      color: AppTheme.borderLight,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(
                                      color: AppTheme.borderLight,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: _sending ? null : _send,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.crimsonPrimary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: _sending
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.send_rounded, size: 17),
                              label: const Text('Send'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                // Tab 2: Live Updates timeline
                RefreshIndicator(
                  color: AppTheme.crimsonPrimary,
                  onRefresh: _load,
                  child: updates.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24),
                          children: const [
                            EmptyState(
                              icon: Icons.show_chart_rounded,
                              title: 'No live updates yet',
                              message: 'Decisions, approvals, and status updates appear here automatically.',
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(16),
                          itemCount: updates.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) => _updateCard(updates[i]),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _countPill(int count, bool active) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: active
          ? AppTheme.crimsonPrimary.withValues(alpha: 0.12)
          : AppTheme.inputFill,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      '$count',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: active ? AppTheme.crimsonPrimary : AppTheme.slateMuted,
      ),
    ),
  );

  Widget _bubble(Map<String, dynamic> m) {
    final role = '${m['authorRole'] ?? ''}';
    final mine = role == widget.mineRole;
    final sender = mine
        ? '${m['authorName'] ?? 'You'}'
        : '${m['authorName'] ?? widget.title}';
    final time = _timeOf(m);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: mine ? AppTheme.surfaceElevated : AppTheme.inputFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: mine
                ? AppTheme.crimsonPrimary.withValues(alpha: 0.25)
                : AppTheme.borderLight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    sender,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: mine
                          ? AppTheme.obsidianHeadings
                          : AppTheme.crimsonPrimary,
                    ),
                  ),
                ),
                if (time.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    time,
                    style: TextStyle(fontSize: 11, color: AppTheme.slateMuted),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            Text(
              '${m['body'] ?? ''}',
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: AppTheme.obsidianHeadings,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _updateCard(Map<String, dynamic> m) {
    final body = '${m['body'] ?? ''}';
    final time = _timeOf(m);
    final (icon, color) = _updateStyle(body);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
                if (time.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.slateMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
