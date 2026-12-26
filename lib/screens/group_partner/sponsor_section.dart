import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../widgets/modern_kit.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart' show Json;
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'portal_parts.dart';

const sponsorOfferCategories = [
  'Hydration & Nutrition',
  'Gear & Merchandise',
  'On-Course Activation',
  'Cash / Title Support',
  'Media & Digital',
  'Recovery & Medical',
  'Custom Offer',
  'Others',
];

const giveawayChannels = {
  'KIT_BAG': 'Runner kit bag insert',
  'PODIUM_PRIZE': 'Winner or podium prize',
  'EXPO_SAMPLE': 'Expo booth sampling',
  'LUCKY_DRAW': 'Lucky draw or raffle',
  'DIGITAL_PERK': 'Digital perk or coupon code',
  'OTHER': 'Something else',
};

const submissionStatusLabels = {
  'PENDING': 'In review',
  'IN_DISCUSSION': 'In discussion',
  'APPROVED': 'Approved',
  'REJECTED': 'Not approved',
};

/// A sponsor's offers and giveaways: add, edit until approved, pause a live giveaway.
class SponsorPortalSection extends StatefulWidget {
  /// `overview` or `deliverables`.
  final String section;
  final Json profile;

  /// Changes when the dashboard was loaded again.
  final int version;
  final VoidCallback onEdit;
  final VoidCallback onSupport;
  final ValueChanged<String> onOpen;
  const SponsorPortalSection({
    super.key,
    required this.section,
    required this.profile,
    required this.version,
    required this.onEdit,
    required this.onSupport,
    required this.onOpen,
  });

  @override
  State<SponsorPortalSection> createState() => _SponsorPortalSectionState();
}

class _SponsorPortalSectionState extends State<SponsorPortalSection> {
  final _api = ApiClient();
  bool _loading = true;
  String? _error;
  List<Json> _offers = const [];
  List<Json> _giveaways = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SponsorPortalSection old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  /// The server keeps offers and giveaways from sponsors that were not approved.
  bool get _rejected => widget.profile['status'] == 'rejected';

  Future<void> _load() async {
    if (_rejected) {
      setState(() => _loading = false);
      return;
    }
    try {
      final res = await _api.getSponsorSubmissions();
      List<Json> rows(String key) => [
        for (final e in (res[key] as List?) ?? const [])
          (e as Map).cast<String, dynamic>(),
      ];
      if (!mounted) return;
      setState(() {
        _offers = rows('offers');
        _giveaways = rows('giveaways');
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _do(Future<void> Function() action, String success) async {
    if (await runWithSnack(context, action, success: success) && mounted) {
      await _load();
    }
  }

  Future<void> _edit(bool offer, [Json? item]) async {
    final what = offer ? 'offer' : 'giveaway';
    final saved = await showAppSheet<bool>(
      context,
      title: item == null ? 'New $what' : 'Edit $what',
      builder: (_) => _SubmissionForm(offer: offer, item: item),
    );
    if (saved != true || !mounted) return;
    showSnack(context, 'Sent to the organisers for review.');
    await _load();
  }

  Future<void> _delete(bool offer, Json item) async {
    if (!await confirmDialog(
      context,
      title: 'Delete ${item['title']}?',
      message: 'The organisers will no longer see it.',
      confirm: 'Delete',
    )) {
      return;
    }
    final id = '${item['id']}';
    await _do(
      () =>
          offer ? _api.deleteSponsorOffer(id) : _api.deleteSponsorGiveaway(id),
      'Deleted.',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SkeletonList(count: 2);
    if (_rejected && widget.section != 'overview') {
      return EmptyState(
        icon: Icons.block_rounded,
        title: 'Your sponsor application was not approved',
        message: 'You cannot send offers or giveaways. Contact the partnerships desk if you have questions.',
        actionLabel: 'Contact support',
        onAction: widget.onSupport,
      );
    }
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (widget.section == 'overview') return _overview();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TabIntro(
          'Offers & giveaways',
          subtitle: 'Everything you send is reviewed by the organisers first.',
        ),
        SectionHeader(
          title: 'Offers',
          actionLabel: 'Add offer',
          onAction: () => _edit(true),
        ),
        if (_offers.isEmpty)
          const EmptyState(
            icon: Icons.handshake_outlined,
            title: 'No offers yet',
            message: 'Tell the organisers what you would like to support.',
          ),
        for (final o in _offers) _card(true, o),
        const SizedBox(height: 12),
        SectionHeader(
          title: 'Giveaways',
          actionLabel: 'Add giveaway',
          onAction: () => _edit(false),
        ),
        if (_giveaways.isEmpty)
          const EmptyState(
            icon: Icons.card_giftcard_outlined,
            title: 'No giveaways yet',
            message: 'Add samples, prizes or coupon codes for runners.',
          ),
        for (final g in _giveaways) _card(false, g),
      ],
    );
  }

  Widget _overview() {
    final p = widget.profile;
    int approved(List<Json> rows) =>
        rows.where((r) => r['status'] == 'APPROVED').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_rejected)
          NoticeCard(
            tone: NoticeTone.error,
            title: 'Your sponsor application was not approved',
            message: 'Contact the partnerships desk if you have questions.',
            actionLabel: 'Contact support',
            onAction: widget.onSupport,
          )
        else ...[
          CountGrid([
            (
              label: 'Offers',
              value: '${_offers.length}',
              hint: '${approved(_offers)} approved',
              onTap: () => widget.onOpen('deliverables'),
            ),
            (
              label: 'Giveaways',
              value: '${_giveaways.length}',
              hint: '${approved(_giveaways)} approved',
              onTap: () => widget.onOpen('deliverables'),
            ),
          ]),
          const SizedBox(height: 2),
        ],
        FactsCard(
          title: 'Sponsorship summary',
          subtitle: 'The final tier is agreed with the organisers.',
          rows: [
            ('Brand', p['brandName']),
            ('Tier of interest', p['tierInterest']),
            ('Budget band', p['budgetBand']),
            ('Industry', p['industry']),
            ('Website', filled(p['brandWebsite'], 'Not set')),
            (
              p['status'] == 'approved' ? 'Approved proposal' : 'Your proposal',
              filled(p['proposalDeliverables'], 'Not added yet'),
            ),
          ],
          actionLabel: 'Edit brand profile',
          onAction: widget.onEdit,
        ),
      ],
    );
  }

  Widget _card(bool offer, Json item) {
    final status = '${item['status'] ?? 'PENDING'}';
    final approved = status == 'APPROVED';
    final active = item['isActive'] != false;
    final note = '${item['adminNote'] ?? ''}';
    final channel = item['distributionChannel'];
    final facts = offer
        ? [item['offerCategory'], item['estimatedValue']]
        : [
            giveawayChannels[channel] ?? channel,
            item['quantity'],
            if ('${item['couponCode'] ?? ''}'.isNotEmpty)
              'Code ${item['couponCode']}',
          ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              approved && !active
                  ? 'Paused'
                  : submissionStatusLabels[status] ?? status,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: approved && active
                    ? AppTheme.successGreen
                    : status == 'REJECTED'
                    ? AppTheme.errorRed
                    : AppTheme.warningOrange,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${item['title'] ?? ''}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              facts.where((f) => f != null && '$f'.isNotEmpty).join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Text('${item['description'] ?? ''}'),
            if (note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('From the organisers: $note'),
            ],
            Wrap(
              children: [
                if (!approved) ...[
                  TextButton(
                    onPressed: () => _edit(offer, item),
                    child: Text(
                      status == 'REJECTED' ? 'Edit and resend' : 'Edit',
                    ),
                  ),
                  TextButton(
                    onPressed: () => _delete(offer, item),
                    child: const Text('Delete'),
                  ),
                ] else if (!offer)
                  TextButton(
                    onPressed: () => _do(
                      () => _api.toggleSponsorGiveawayActive(
                        '${item['id']}',
                        !active,
                      ),
                      active ? 'Giveaway paused.' : 'Giveaway resumed.',
                    ),
                    child: Text(active ? 'Pause' : 'Resume'),
                  )
                else
                  const SizedBox(height: 8),
                if (status == 'REJECTED' || approved)
                  TextButton(
                    onPressed: () async {
                      final reason = await askText(
                        context,
                        title: status == 'REJECTED'
                            ? 'Appeal this decision'
                            : 'Ask for a change',
                        label: status == 'REJECTED'
                            ? 'Why should the organisers reconsider?'
                            : 'What should change?',
                        submit: 'Send',
                        min: 5,
                        max: 1000,
                      );
                      if (reason == null) return;
                      await _do(
                        () => _api.appealSponsorItem(
                          offer ? 'offer' : 'giveaway',
                          '${item['id']}',
                          reason,
                        ),
                        'Sent to the organisers.',
                      );
                    },
                    child: Text(
                      status == 'REJECTED' ? 'Appeal' : 'Ask for a change',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SubmissionForm extends StatefulWidget {
  final bool offer;
  final Json? item;
  const _SubmissionForm({required this.offer, this.item});

  @override
  State<_SubmissionForm> createState() => _SubmissionFormState();
}

class _SubmissionFormState extends State<_SubmissionForm> {
  final _form = GlobalKey<FormState>();
  late final Json _i = widget.item ?? const {};
  late final _title = TextEditingController(text: '${_i['title'] ?? ''}');
  late final _about = TextEditingController(text: '${_i['description'] ?? ''}');
  late final _value = TextEditingController(
    text: '${_i['estimatedValue'] ?? ''}',
  );
  late final _quantity = TextEditingController(text: '${_i['quantity'] ?? ''}');
  late final _audience = TextEditingController(
    text: '${_i['targetAudience'] ?? ''}',
  );
  late final _coupon = TextEditingController(text: '${_i['couponCode'] ?? ''}');
  late final Map<String, String> _choices = widget.offer
      ? {for (final c in sponsorOfferCategories) c: c}
      : giveawayChannels;

  /// Choosing this opens a box for the sponsor's own words.
  late final String _own = widget.offer ? 'Others' : 'OTHER';
  late final String _saved =
      '${_i[widget.offer ? 'offerCategory' : 'distributionChannel'] ?? ''}';
  late String _choice = _saved.isEmpty
      ? _choices.keys.first
      : _choices.containsKey(_saved)
      ? _saved
      : _own;
  late final _other = TextEditingController(
    text: _choices.containsKey(_saved) ? '' : _saved,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _title,
      _about,
      _value,
      _quantity,
      _audience,
      _coupon,
      _other,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final api = ApiClient();
    final id = '${_i['id']}';
    final own = _other.text.trim();
    final choice = _choice == _own && own.isNotEmpty ? own : _choice;
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _about.text.trim(),
      if (widget.offer) ...{
        'offerCategory': choice,
        'estimatedValue': _value.text.trim(),
      } else ...{
        'distributionChannel': choice,
        'quantity': _quantity.text.trim(),
        'targetAudience': _audience.text.trim(),
        'couponCode': _coupon.text.trim(),
      },
    };
    try {
      if (widget.offer) {
        await (widget.item == null
            ? api.createSponsorOffer(body)
            : api.updateSponsorOffer(id, body));
      } else {
        await (widget.item == null
            ? api.createSponsorGiveaway(body)
            : api.updateSponsorGiveaway(id, body));
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e);
        });
      }
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    int max, {
    int min = 0,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: c,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 3,
      decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
      validator: (v) {
        final l = (v ?? '').trim().length;
        if (l < min) {
          return min == 1 ? 'Fill this in' : 'Enter at least $min characters';
        }
        return l > max ? 'Use at most $max characters' : null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        _field(_title, 'Title', 128, min: 1),
        DropdownButtonFormField<String>(
          initialValue: _choice,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: widget.offer ? 'Category' : 'How runners get it',
          ),
          items: [
            for (final c in _choices.entries)
              DropdownMenuItem(
                value: c.key,
                child: Text(c.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _choice = v ?? _choice),
        ),
        const SizedBox(height: 16),
        if (_choice == _own)
          _field(
            _other,
            widget.offer
                ? 'What kind of offer is it?'
                : 'How will runners get it?',
            widget.offer ? 64 : 48,
            min: 1,
          ),
        if (widget.offer)
          _field(_value, 'Estimated value (optional)', 64)
        else ...[
          _field(_quantity, 'Quantity, such as 1,500 units', 64, min: 1),
          _field(_audience, 'Who it is for (optional)', 128),
          _field(_coupon, 'Coupon code (optional)', 48),
        ],
        _field(_about, 'Description', 2000, min: 10, lines: 3),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: TextStyle(color: AppTheme.errorRed)),
          ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Sending...' : 'Send for review'),
        ),
      ],
    ),
  );
}
