import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/api/api_client.dart';
import '../../models/support_model.dart';
import '../../models/volunteer_duty.dart' show indiaDay;
import '../../widgets/contact.dart';
import '../../widgets/metric_badge.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

/// Sections of the creator dashboard (website: frontend/src/lib/influencerDashboard.ts).

const _deliverables = [
  (
    title: 'Course Preview Reel & Route Walkthrough',
    platform: 'Reel / Shorts',
    window: 'Race Week (T-7 Days)',
    description: 'Highlight historical landmarks along the 42.195 km route including Nalanda University Ruins, Vishwa Shanti Stupa, and the Hot Springs.',
    tags: ['#RajgirMarathon2027', '#RunThroughHistory', '#CoursePreview'],
  ),
  (
    title: 'Official Runner Kit & Merchandise Unboxing',
    platform: 'Post / Story Carousel',
    window: 'Expo Days (Friday / Saturday)',
    description: 'Unboxing of official event tech t-shirt, digital bib pass, goodie bag, and timing chip instructions from the Marathon Expo.',
    tags: ['#RajgirMarathon', '#MarathonKit', '#RaceReady'],
  ),
  (
    title: 'Race Day Morning Live & Finish Line Celebrations',
    platform: 'Live Stories & Video',
    window: 'Race Day (04:30 AM - 11:30 AM)',
    description: 'Capture the start corral gun time energy, cheer on runners at the 21K/42K turnaround, and capture triumphant finisher moments.',
    tags: ['#RajgirMarathonLive', '#FinishLine', '#MedalReveal'],
  ),
  (
    title: 'Rajgir Marathon Experience Recap & Heritage Travelogue',
    platform: 'Longform Video / Reel',
    window: 'Post-Race (+3 Days)',
    description: 'Comprehensive summary of the race atmosphere, crowd support, scenic heritage vistas of Bihar, and why runners should join next edition.',
    tags: ['#ExploreBihar', '#MarathonRecap', '#RunRajgir'],
  ),
];

void copyText(BuildContext context, String text) {
  Clipboard.setData(ClipboardData(text: text));
  showSnack(context, 'Copied $text');
}

/// Whether [link] is a public web address the PR desk can open.
String? postLinkError(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null || !uri.isScheme('http') && !uri.isScheme('https')) {
    return 'Start the link with https://';
  }
  if (!uri.host.contains('.')) return 'This does not look like a link.';
  // The support message holds 1,500 characters.
  return link.length > 1000 ? 'This link is too long.' : null;
}

/// The campaign posts. The organisers keep no list of post links, so a link goes to the PR desk as
/// a support ticket, and what is shown here is the state of that ticket.
class CreatorDeliverables extends StatefulWidget {
  const CreatorDeliverables({super.key});

  @override
  State<CreatorDeliverables> createState() => _CreatorDeliverablesState();
}

class _CreatorDeliverablesState extends State<CreatorDeliverables> {
  final _api = ApiClient();
  List<SupportTicket>? _tickets;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _api.getMySupportTickets();
      if (!mounted) return;
      setState(() {
        _error = null;
        _tickets = [
          for (final r in rows)
            if (r is Map) SupportTicket.fromJson(r.cast<String, dynamic>()),
        ];
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  static String _subject(String title) => 'Post link: $title';

  /// The newest ticket for this post: the server lists the newest first.
  SupportTicket? _ticket(String title) =>
      _tickets?.where((t) => t.subject == _subject(title)).firstOrNull;

  Future<void> _send(String title) async {
    final link = await showDialog<String>(
      context: context,
      builder: (_) => const _LinkDialog(),
    );
    if (link == null || !mounted) return;
    final ok = await runWithSnack(
      context,
      () => _api.createSupportTicket(
        topic: 'DELIVERABLES_CONTENT',
        subject: _subject(title),
        message: 'Published post for "$title": $link',
      ),
      success: 'Link sent to the PR desk.',
    );
    if (ok && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sent = _deliverables.where((d) => _ticket(d.title) != null).length;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          HeroCard(
            gradient: AppTheme.nightGradient,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'CAMPAIGN POSTS',
                  style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFF2C46A),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _tickets == null
                      ? 'Your campaign posts'
                      : '$sent of ${_deliverables.length} post links sent',
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: _deliverables.isEmpty
                        ? 0
                        : sent / _deliverables.length,
                    minHeight: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFFF4047)),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _error == null
                      ? 'Send the public link after you publish. The PR desk replies here.'
                      : 'Could not check which links were sent. Pull down to try again.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: Color(0xB3FFFFFF),
                  ),
                ),
              ],
            ),
          ),
          for (final (i, d) in _deliverables.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: StatusCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${i + 1} · ${d.platform} · ${d.window}',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(d.title, style: text.titleMedium),
                    const SizedBox(height: 4),
                    Text(d.description, style: text.bodyMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final t in d.tags)
                          ActionChip(
                            tooltip: 'Copy $t',
                            label: Text(t),
                            onPressed: () => copyText(context, t),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._status(d.title),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _status(String title) {
    final t = _ticket(title);
    final note = t?.resolutionNote ?? '';
    return [
      if (t != null) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: MetricBadge(
            label: switch (t.status) {
              'RESOLVED' => 'Answered by the PR desk',
              'IN_PROGRESS' => 'The PR desk is looking at it',
              _ => 'Sent to the PR desk',
            },
            variant: t.status == 'RESOLVED'
                ? BadgeVariant.success
                : BadgeVariant.gold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ticket ${t.ticketNumber}${note.isEmpty ? '' : '\nReply: $note'}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton(
        onPressed: () => _send(title),
        child: Text(t == null ? 'Submit post link' : 'Send a new link'),
      ),
    ];
  }
}

class _LinkDialog extends StatefulWidget {
  const _LinkDialog();

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  final _link = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _submit() {
    final error = postLinkError(_link.text);
    if (error != null) {
      setState(() => _error = error);
    } else {
      Navigator.pop(context, _link.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Submit post link'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Before you send it:\n'
            '• Include #RajgirMarathon2027 and tag @rajgirmarathon\n'
            '• Set the post to Public\n'
            '• Add the paid partnership label if it applies',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _link,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'Public link',
              hintText: 'https://www.instagram.com/reel/...',
              errorText: _error,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        style: TextButton.styleFrom(foregroundColor: AppTheme.slateMuted),
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _submit, child: const Text('Send')),
    ],
  );
}

/// The six campaign steps, with a way to each one that can be done now.
class CreatorMilestones extends StatelessWidget {
  final Map<String, dynamic> profile;
  final bool approved, rejected;
  final String passNumber, promoCode;

  /// Opens a dashboard tab.
  final ValueChanged<int> onTab;
  const CreatorMilestones({
    super.key,
    required this.profile,
    required this.approved,
    required this.rejected,
    required this.passNumber,
    required this.promoCode,
    required this.onTab,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final on = indiaDay(profile['submittedAt'] as String?);
    final steps = [
      (
        'Creator proposal submitted',
        'For ${profile['primaryPlatform'] ?? 'your channel'}${on.isEmpty ? '' : ' on $on'}.',
        true,
        null,
      ),
      (
        'Media accreditation review',
        approved
            ? 'Media accreditation granted by the organisers.'
            : rejected
            ? 'Your proposal was not accepted for this edition.'
            : 'The PR team answers within 48 to 72 hours.',
        approved,
        null,
      ),
      (
        'Collect your press pass at the expo',
        approved
            ? 'Pass $passNumber is ready to print or show.'
            : 'Unlocked once the organisers approve your proposal.',
        false,
        approved ? 1 : null,
      ),
      (
        'Get the brand kit',
        'Logo, race hashtags and heritage clips.',
        false,
        3,
      ),
      (
        'Share your 10% community code',
        'Your code: $promoCode',
        false,
        approved ? 3 : null,
      ),
      (
        'Publish the course preview reel',
        'The first post of your campaign, before race week.',
        false,
        approved ? 2 : null,
      ),
    ];
    return StatusCard(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Road to race day', style: text.titleMedium),
          ),
          for (final (title, detail, done, tab) in steps)
            ListTile(
              leading: Icon(
                done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: done ? AppTheme.successGreen : AppTheme.coolGrey,
                semanticLabel: done ? 'Done' : 'Not done',
              ),
              title: Text(title, style: text.titleSmall),
              subtitle: Text(detail, style: text.bodySmall),
              trailing: tab == null
                  ? null
                  : const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: tab == null ? null : () => onTab(tab),
            ),
        ],
      ),
    );
  }
}

/// When and where media people are expected during race weekend.
class MediaItinerary extends StatelessWidget {
  const MediaItinerary({super.key});

  static const _days = [
    (
      'Friday, 10:00 AM - 8:00 PM',
      'Media badge pickup and lounge access',
      'Collect press lanyards, vehicle passes, and camera tags at the RICC Press Desk.',
    ),
    (
      'Saturday, 3:00 PM - 5:00 PM',
      'Official media briefing and press conference',
      'Briefing with the race director, route safety briefing, and elite athlete photo call.',
    ),
    (
      'Sunday, 4:15 AM - 12:00 PM',
      'Start corral and finish gantry',
      'Elevated photo platform access, live story broadcast zone, and post-race podium.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Race weekend media itinerary', style: text.titleMedium),
          for (final (time, title, detail) in _days) ...[
            const SizedBox(height: 16),
            Text(time, style: text.bodySmall),
            Text(title, style: text.titleSmall),
            Text(detail, style: text.bodyMedium),
          ],
          const SizedBox(height: 12),
          Text('Times may change until race week.', style: text.bodySmall),
        ],
      ),
    );
  }
}

/// How to reach the press desk.
class PressContacts extends StatelessWidget {
  const PressContacts({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('PR and media contacts', style: text.titleMedium),
          const SizedBox(height: 12),
          const ContactRow(
            icon: Icons.mail_outline_rounded,
            title: 'PR and media email',
            value: EventContacts.helpEmail,
            note: 'Media clearance and press releases',
          ),
          const ContactRow(
            icon: Icons.call_outlined,
            title: 'Media liaison hotlines',
            value: EventContacts.helplines,
            note: 'Available 8:00 AM - 8:00 PM IST',
          ),
          const ContactRow(
            icon: Icons.location_on_outlined,
            title: 'Race day media lounge',
            value: 'RICC Main Stadium, Media Center (Hall B)',
            note: 'Wi-Fi, camera charging stations, and refreshments',
          ),
          Text(
            'Filming permits: high-altitude drones need the district security tags issued at the Saturday media briefing.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Elite interviews: ask for one-to-one interviews at least 48 hours before race morning.',
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Saves the marathon logo to the phone.
class LogoDownload extends StatelessWidget {
  const LogoDownload({super.key});

  Future<void> _save(BuildContext context) async {
    try {
      final data = await rootBundle.load('assets/images/rajgir_new_logo.png');
      final path = await FilePicker.platform.saveFile(
        fileName: 'rajgir-marathon-logo.png',
        type: FileType.image,
        bytes: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      if (path != null && context.mounted) showSnack(context, 'Logo saved.');
    } catch (_) {
      if (context.mounted) {
        showSnack(context, 'Could not save the logo.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => StatusCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Official logo', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Image.asset(
          'assets/images/rajgir_new_logo.png',
          height: 88,
          cacheHeight: 264,
          semanticLabel: 'Rajgir Marathon logo',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _save(context),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Save PNG'),
        ),
      ],
    ),
  );
}

const _allTags =
    '#RajgirMarathon2027 #RunThroughHistory #ExploreBihar #BiharSports #RajgirHeritage @rajgirmarathon @bihartourism';

/// The tags every sponsored post needs.
class CampaignTags extends StatelessWidget {
  const CampaignTags({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return StatusCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Required hashtags and tags', style: text.titleMedium),
          Text(
            'Use these in every sponsored post so the PR desk can verify it.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final t in _allTags.split(' '))
                ActionChip(
                  label: Text(t),
                  onPressed: () => copyText(context, t),
                ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => copyText(context, _allTags),
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy all tags'),
          ),
        ],
      ),
    );
  }
}
