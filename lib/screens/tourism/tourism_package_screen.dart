import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/utils/tourism.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'tourism_partner_screen.dart';

/// One stay, package, transfer or tour: details, reviews and the booking form.
/// Pops `true` after a booking request was sent.
class TourismPackageScreen extends StatefulWidget {
  final Json package;

  /// Runners with a paid registration get the partner's runner discount.
  final bool runnerDiscount;
  const TourismPackageScreen({
    super.key,
    required this.package,
    this.runnerDiscount = false,
  });

  @override
  State<TourismPackageScreen> createState() => _TourismPackageScreenState();
}

class _TourismPackageScreenState extends State<TourismPackageScreen> {
  late Json _pkg = widget.package;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await ApiClient().getTourismPackageDetail('${_pkg['id']}');
      if (mounted) setState(() => _pkg = {..._pkg, ...detail});
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _book() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TourismBookingScreen(
          package: _pkg,
          runnerDiscount: widget.runnerDiscount,
        ),
      ),
    );
    if (sent == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _openPartner(Json partner) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TourismPartnerScreen(
          partnerId: '${partner['id']}',
          name: '${partner['businessName'] ?? 'Partner'}',
          runnerDiscount: widget.runnerDiscount,
        ),
      ),
    );
    if (sent == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final partner = (_pkg['partner'] as Map?)?.cast<String, dynamic>() ?? {};
    final includes = (_pkg['includes'] as List?) ?? const [];
    final amenities = <Object?>{
      ...?(_pkg['amenities'] as List?),
      ...?(partner['amenities'] as List?),
    };
    final reviews = ((_pkg['reviews'] as List?) ?? const [])
        .whereType<Map>()
        .toList();
    final rating = ratingLine(_pkg['rating']);
    final discount = (_pkg['runnerDiscountPct'] as num?)?.toInt() ?? 0;
    final image = '${_pkg['imageUrl'] ?? ''}';
    final lat = partner['latitude'], lng = partner['longitude'];
    final soldOut = !_loading && (freeStartDays(_pkg)?.isEmpty ?? false);
    final nights = (_pkg['durationNights'] as num?)?.toInt() ?? 0;
    final rawDesc = '${_pkg['description'] ?? _pkg['summary'] ?? ''}'
        .trim()
        .replaceFirst(RegExp(r'^[•\-\s]+(?=\n|\r|$)'), '')
        .trim();

    return Scaffold(
      backgroundColor: AppTheme.baseCanvas,
      appBar: AppBar(title: Text(tourismKinds[_pkg['kind']] ?? 'Details')),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceElevated,
          border: Border(top: BorderSide(color: AppTheme.borderLight)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(child: PriceText(package: _pkg)),
                const SizedBox(width: 12),
                SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _loading || _error != null || soldOut
                        ? null
                        : _book,
                    child: Text(
                      soldOut ? 'Fully booked' : 'Book',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (image.isNotEmpty)
            Stack(
              children: [
                SizedBox(
                  height: 230,
                  width: double.infinity,
                  child: TourismPhoto(url: image),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.52),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _heroPill(tourismKinds[_pkg['kind']] ?? 'Offer'),
                      if (discount > 0)
                        _heroPill(
                          '$discount% off for runners',
                          bg: AppTheme.successGreen,
                        ),
                      if (rating.isNotEmpty)
                        _heroPill(
                          '★ $rating',
                          bg: Colors.black.withValues(alpha: 0.6),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header card
                StatusCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_pkg['title'] ?? ''}',
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      PartnerLine(partner: partner),
                      if (partner.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _tagPill(
                              partner['verified'] == true
                                  ? 'Verified business'
                                  : 'Approved partner',
                              partner['verified'] == true
                                  ? AppTheme.successGreen
                                  : const Color(0xFF1D4ED8),
                              icon: partner['verified'] == true
                                  ? Icons.verified_rounded
                                  : Icons.check_circle_outline_rounded,
                            ),
                            _tagPill(
                              rating.isEmpty ? 'No reviews yet' : rating,
                              AppTheme.stupaGoldDark,
                              icon: Icons.star_rounded,
                            ),
                          ],
                        ),
                      ],
                      if (partner['id'] != null) ...[
                        const Divider(height: 20),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _openPartner(partner),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'See all rooms and offers from ${partner['businessName'] ?? 'this partner'}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.crimsonPrimary,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppTheme.crimsonPrimary,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (soldOut) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.warningOrange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.warningOrange.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fully booked',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.warningOrange,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'There are no free dates left for this offer. Check the other stays.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
                if (discount > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.successGreen.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.successGreen.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.local_offer_outlined,
                          size: 18,
                          color: AppTheme.successGreen,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.runnerDiscount
                                ? 'Your $discount% runner discount is applied when you book.'
                                : '$discount% off for runners with a paid registration.',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.successGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  ErrorState(message: _error!, onRetry: _load),
                ],
                if (rawDesc.isNotEmpty) ...[
                  _heading('About this stay'),
                  StatusCard(
                    child: Text(
                      rawDesc,
                      style: text.bodyMedium?.copyWith(height: 1.5),
                    ),
                  ),
                ],
                if (includes.isNotEmpty) ...[
                  _heading('What is included'),
                  StatusCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < includes.length; i++)
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: i == includes.length - 1 ? 0 : 10,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: AppTheme.successGreen.withValues(
                                      alpha: 0.12,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: AppTheme.successGreen,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${includes[i]}',
                                    style: text.bodyMedium?.copyWith(
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (amenities.isNotEmpty) ...[
                  _heading('Facilities'),
                  StatusCard(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final a in amenities)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.baseCanvas,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Text(
                              tourismAmenities[a] ?? '$a',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.obsidianHeadings,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (_pkg['availableFrom'] != null ||
                    '${_pkg['cancellationPolicy'] ?? ''}'.isNotEmpty ||
                    (lat is num && lng is num) ||
                    _pkg['startLine'] != null) ...[
                  _heading('Good to know'),
                  StatusCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_pkg['availableFrom'] != null)
                          _infoRow(
                            Icons.calendar_today_outlined,
                            'Availability',
                            '${formatDay(_pkg['availableFrom'])} to ${formatDay(_pkg['availableTo'])}${_pkg['kind'] == 'PACKAGE' && nights > 0 ? ' · Lasts $nights night${nights == 1 ? '' : 's'}' : ''}',
                          ),
                        if (_pkg['kind'] == 'STAY' && _pkg['maxNights'] != null)
                          _infoRow(
                            Icons.bed_outlined,
                            'Stay rules',
                            'Up to ${_pkg['maxGuestsPerUnit']} guests a room · ${_pkg['minNights']} to ${_pkg['maxNights']} nights',
                          ),
                        if ('${_pkg['cancellationPolicy'] ?? ''}'.isNotEmpty)
                          _infoRow(
                            Icons.policy_outlined,
                            'Cancellation policy',
                            '${_pkg['cancellationPolicy']}',
                          ),
                        if (lat is num && lng is num)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              alignment: Alignment.centerLeft,
                            ),
                            onPressed: () => openMap(lat, lng),
                            icon: const Icon(Icons.place_outlined, size: 18),
                            label: const Text('Open property in Google Maps'),
                          ),
                        StartLineLink(startLine: _pkg['startLine']),
                      ],
                    ),
                  ),
                ],
                if (reviews.isNotEmpty) ...[
                  _heading('Reviews (${reviews.length})'),
                  for (final r in reviews) ReviewTile(review: r),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroPill(String label, {Color? bg}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg ?? AppTheme.crimsonPrimary,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
  );

  Widget _tagPill(String label, Color color, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );

  Widget _infoRow(IconData icon, String title, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppTheme.crimsonPrimary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.slateMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  color: AppTheme.obsidianHeadings,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _heading(String t) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      t,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

Future<void> openMap(num lat, num lng) => launchUrl(
  Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
  mode: LaunchMode.externalApplication,
);

/// Where the race starts, with a link to the map. Shows nothing when the server did not send it.
class StartLineLink extends StatelessWidget {
  final Object? startLine;
  const StartLineLink({super.key, this.startLine});

  @override
  Widget build(BuildContext context) {
    final line = startLine;
    if (line is! Map || line['latitude'] is! num || line['longitude'] is! num) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: () =>
            openMap(line['latitude'] as num, line['longitude'] as num),
        icon: const Icon(Icons.flag_outlined, size: 18),
        label: Text('Start line: ${line['name'] ?? 'Rajgir'}'),
      ),
    );
  }
}

/// One bookable offer in a list.
class TourismPackageCard extends StatelessWidget {
  final Json package;
  final VoidCallback onTap;

  /// Off on the partner's own page.
  final bool showPartner;
  const TourismPackageCard({
    super.key,
    required this.package,
    required this.onTap,
    this.showPartner = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = package;
    final text = Theme.of(context).textTheme;
    final partner = (p['partner'] as Map?)?.cast<String, dynamic>() ?? const {};
    final discount = (p['runnerDiscountPct'] as num?)?.toInt() ?? 0;
    final rating = ratingLine(p['rating']);
    final image = '${p['imageUrl'] ?? ''}';
    final includes = ((p['includes'] as List?) ?? const []).take(3).join(', ');
    final amenities = <Object?>{
      ...?(p['amenities'] as List?),
      ...?(partner['amenities'] as List?),
    }.map((a) => tourismAmenities[a] ?? '$a').toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (image.isNotEmpty) TourismPhoto(url: image),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (p['featured'] == true)
                    Text(
                      'Featured',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.crimsonPrimary,
                      ),
                    ),
                  Text('${p['title'] ?? ''}', style: text.titleMedium),
                  if (showPartner) ...[
                    const SizedBox(height: 4),
                    PartnerLine(partner: partner),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    '${p['summary'] ?? ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, height: 1.45),
                  ),
                  if (includes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Includes $includes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ],
                  if (amenities.isNotEmpty)
                    Text(
                      [
                        amenities.take(4).join(', '),
                        if (amenities.length > 4)
                          '+${amenities.length - 4} more',
                      ].join(' '),
                      style: text.bodySmall,
                    ),
                  const SizedBox(height: 12),
                  PriceText(package: p),
                  if (p['availableFrom'] != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${formatDay(p['availableFrom'])} to ${formatDay(p['availableTo'])}',
                      style: text.bodySmall,
                    ),
                  ],
                  if (discount > 0 || rating.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (discount > 0) '$discount% off for paid runners',
                        if (rating.isNotEmpty) 'Rated $rating',
                      ].join(' · '),
                      style: text.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TourismPhoto extends StatelessWidget {
  final String url;
  const TourismPhoto({super.key, required this.url});

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 9,
    child: Image.network(
      url,
      fit: BoxFit.cover,
      cacheWidth: 1000,
      errorBuilder: (_, __, ___) => ColoredBox(
        color: AppTheme.inputFill,
        child: Icon(Icons.image_outlined, color: AppTheme.coolGrey),
      ),
    ),
  );
}

class PriceText extends StatelessWidget {
  final Json package;
  const PriceText({super.key, required this.package});

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      // Unknown until an offer opened from a booking has loaded.
      text: package['priceInr'] is num
          ? formatInr(package['priceInr'] as num)
          : '',
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppTheme.obsidianHeadings,
      ),
      children: [
        TextSpan(
          text: ' ${package['unitLabel'] ?? ''}',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppTheme.slateMuted,
          ),
        ),
      ],
    ),
  );
}

class PartnerLine extends StatelessWidget {
  final Map<String, dynamic> partner;
  const PartnerLine({super.key, required this.partner});

  @override
  Widget build(BuildContext context) => Text(
    [
      '${partner['businessName'] ?? ''}${partner['verified'] == true ? ' (verified)' : ''}',
      '${partner['location'] ?? ''}',
      startLineDistance(partner),
    ].where((s) => s.isNotEmpty).join(' · '),
    style: Theme.of(context).textTheme.bodySmall,
  );
}

class StarRow extends StatelessWidget {
  final int rating;
  final ValueChanged<int>? onChanged;
  const StarRow({super.key, required this.rating, this.onChanged});

  @override
  Widget build(BuildContext context) => Semantics(
    label: onChanged == null ? '$rating of 5 stars' : null,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          onChanged == null
              ? Icon(
                  i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 16,
                  color: AppTheme.stupaGold,
                )
              : IconButton(
                  tooltip: '$i star${i == 1 ? '' : 's'}',
                  onPressed: () => onChanged!(i),
                  icon: Icon(
                    i <= rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 32,
                    color: AppTheme.stupaGold,
                  ),
                ),
      ],
    ),
  );
}

class ReviewTile extends StatelessWidget {
  final Map review;
  final Widget? action;
  const ReviewTile({super.key, required this.review, this.action});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    final reply = '${review['partnerReply'] ?? ''}';
    final author = '${review['authorName'] ?? 'Guest'}'.trim();
    final initial = author.isNotEmpty ? author[0].toUpperCase() : '?';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.crimsonSoft,
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.crimsonPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        author,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Row(
                        children: [
                          StarRow(
                            rating: (review['rating'] as num?)?.round() ?? 0,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              formatDay(review['createdAt']),
                              style: small,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if ('${review['comment'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '${review['comment']}',
                style: const TextStyle(fontSize: 14.5, height: 1.4),
              ),
            ],
            if (reply.isNotEmpty &&
                (review['replies'] as List? ?? const []).isEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.baseCanvas,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Reply from the partner: $reply', style: small),
              ),
            ],
            ReviewReplies(review: review),
            if (action != null) action!,
          ],
        ),
      ),
    );
  }
}

/// The conversation under a review: owner, organiser and guest replies, oldest first.
class ReviewReplies extends StatelessWidget {
  final Map review;
  const ReviewReplies({super.key, required this.review});

  @override
  Widget build(BuildContext context) {
    final replies = [
      for (final r in (review['replies'] as List? ?? const []))
        if (r is Map) r,
    ];
    if (replies.isEmpty) return const SizedBox.shrink();
    final small = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final r in replies)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text:
                          '${r['authorName'] ?? ''}${switch ('${r['authorRole']}') {
                            'OWNER' => ' (host)',
                            'ADMIN' => ' (organisers)',
                            _ => '',
                          }}: ',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(
                      text:
                          '${r['body'] ?? ''}${r['editedAt'] == null ? '' : ' (edited)'}',
                    ),
                  ],
                ),
                style: small,
              ),
            ),
        ],
      ),
    );
  }
}

/// Dates, rooms and guest details with a live price. Nothing is charged at this step.
class TourismBookingScreen extends StatefulWidget {
  final Json package;
  final bool runnerDiscount;
  const TourismBookingScreen({
    super.key,
    required this.package,
    required this.runnerDiscount,
  });

  @override
  State<TourismBookingScreen> createState() => _TourismBookingScreenState();
}

class _TourismBookingScreenState extends State<TourismBookingScreen> {
  static const _maxUnits = 10;

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _requests = TextEditingController();
  DateTime? _start;
  DateTime? _end;
  int _units = 1;
  int _guests = 1;
  bool _sending = false;
  String? _error;

  Json get _pkg => widget.package;
  bool get _isStay => _pkg['kind'] == 'STAY';

  /// Days the choice covers, or null before dates are chosen.
  int? get _days => _start == null
      ? null
      : _isStay
      ? _end?.difference(_start!).inDays
      : shortestSpan(_pkg);

  /// Fewest places left on the chosen dates; null when unknown.
  int? get _left {
    final days = _days;
    return days == null || days < 1 ? null : placesLeft(_pkg, _start!, days);
  }

  int get _unitLimit => (_left ?? _maxUnits).clamp(1, _maxUnits);

  void _setDates(DateTime start, [DateTime? end]) => setState(() {
    _start = start;
    _end = end;
    _units = _units.clamp(1, _unitLimit);
    _guests = _guests.clamp(1, _units * _perUnit);
    _error = null;
  });

  int get _perUnit => (_pkg['maxGuestsPerUnit'] as num?)?.toInt() ?? 1;

  PriceEstimate get _estimate => estimatePrice(
    _pkg,
    start: _start,
    end: _end,
    units: _units,
    guests: _isStay ? _guests : null,
    runnerDiscount: widget.runnerDiscount,
  );

  @override
  void initState() {
    super.initState();
    SessionStorage.getCachedUser().then((user) {
      if (!mounted || user == null) return;
      if (_name.text.isEmpty) _name.text = user.fullName;
      if (_phone.text.isEmpty) _phone.text = user.phone ?? '';
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _requests.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    // Bookings start from tomorrow at the earliest.
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
    DateTime utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);

    // Days without a place are greyed out. Older servers do not send the places left.
    final free = freeStartDays(_pkg);
    final open = free?.map(dayKey).toSet();
    bool canStart(DateTime d) => open == null || open.contains(dayKey(d));

    final from = free != null && free.isNotEmpty
        ? free.first
        : parseDay(_pkg['availableFrom']);
    final to = parseDay(_pkg['availableTo']);
    final first = from == null || local(from).isBefore(tomorrow)
        ? tomorrow
        : local(from);
    final last = to == null
        ? first.add(const Duration(days: 365))
        : DateTime(to.year, to.month, to.day + (_isStay ? 1 : 0));
    if (last.isBefore(first) || (free != null && free.isEmpty)) {
      setState(() => _error = 'There are no free dates left for this offer.');
      return;
    }
    if (_isStay) {
      final least = shortestSpan(_pkg);
      final most = (_pkg['maxNights'] as num?)?.toInt() ?? 30;
      final range = await showDateRangePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        helpText: 'Check-in and check-out',
        initialDateRange: _start != null && _end != null
            ? DateTimeRange(start: local(_start!), end: local(_end!))
            : null,
        selectableDayPredicate: (day, start, end) {
          if (start != null && end == null && day.isAfter(start)) {
            final nights = utc(day).difference(utc(start)).inDays;
            return nights >= least &&
                nights <= most &&
                (placesLeft(_pkg, utc(start), nights) ?? 1) > 0;
          }
          return canStart(day) || DateUtils.isSameDay(day, end);
        },
      );
      if (range == null || !mounted) return;
      _setDates(utc(range.start), utc(range.end));
    } else {
      final day = await showDatePicker(
        context: context,
        firstDate: first,
        lastDate: last,
        initialDate: _start == null ? first : local(_start!),
        selectableDayPredicate: canStart,
      );
      if (day == null || !mounted) return;
      _setDates(utc(day));
    }
  }

  Future<void> _send() async {
    final valid = _form.currentState!.validate();
    final problem = _estimate.problem;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (!valid) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ApiClient().createTourismBooking({
        'packageId': _pkg['id'],
        'startDate': dayKey(_start!),
        if (_isStay) 'endDate': dayKey(_end!),
        'units': _units,
        if (_isStay) 'guests': _guests,
        'guestName': _name.text.trim(),
        'guestPhone': _phone.text.trim(),
        if (_requests.text.trim().isNotEmpty)
          'specialRequests': _requests.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final estimate = _estimate;
    final perRoom = _perUnit;
    final left = _left;
    final dates = _start == null
        ? (_isStay ? 'Check-in and check-out' : 'Choose a date')
        : _isStay
        ? '${formatDay(dayKey(_start!))} to ${_end == null ? '' : formatDay(dayKey(_end!))}'
        : formatDay(dayKey(_start!));
    return Scaffold(
      backgroundColor: AppTheme.surfaceElevated,
      appBar: AppBar(title: const Text('Request a booking')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('${_pkg['title'] ?? ''}', style: text.titleMedium),
            const SizedBox(height: 4),
            PriceText(package: _pkg),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickDates,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(dates),
            ),
            if (left != null && left > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '$left left on ${_isStay ? 'these dates' : 'this date'}.',
                  style: text.bodySmall,
                ),
              ),
            const SizedBox(height: 8),
            _stepper(
              _isStay
                  ? 'Rooms'
                  : _pkg['kind'] == 'PACKAGE'
                  ? 'People'
                  : 'Seats',
              _units,
              _unitLimit,
              (v) => setState(() {
                _units = v;
                _guests = _guests.clamp(1, _units * perRoom);
              }),
            ),
            if (_isStay)
              _stepper(
                'Guests',
                _guests,
                _units * perRoom,
                (v) => setState(() => _guests = v),
              ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [LengthLimitingTextInputFormatter(120)],
              decoration: const InputDecoration(labelText: 'Guest name'),
              validator: (v) => (v ?? '').trim().length < 2
                  ? 'Enter the main guest\'s name'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [LengthLimitingTextInputFormatter(16)],
              decoration: const InputDecoration(labelText: 'Phone'),
              validator: (v) => isIndianMobile(v ?? '')
                  ? null
                  : 'Enter a 10 digit phone number',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _requests,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Special requests (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            if (estimate.problem == null)
              StatusCard(
                child: Column(
                  children: [
                    if (estimate.discount > 0) ...[
                      _line('Price', formatInr(estimate.subtotal)),
                      _line(
                        'Runner discount',
                        '-${formatInr(estimate.discount)}',
                      ),
                    ],
                    _line('Total', formatInr(estimate.total), strong: true),
                  ],
                ),
              )
            else if (_start != null && _error == null)
              Text(
                estimate.problem!,
                style: TextStyle(color: AppTheme.warningOrange),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: AppTheme.errorRed),
                ),
              ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _sending ? null : _send,
              child: Text(_sending ? 'Sending...' : 'Send request'),
            ),
            const SizedBox(height: 8),
            Text(
              'Nothing is charged now. You pay once the partner accepts.',
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value, {bool strong = false}) {
    final style = TextStyle(
      fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
      color: strong ? AppTheme.obsidianHeadings : AppTheme.charcoalBody,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }

  Widget _stepper(
    String label,
    int value,
    int max,
    ValueChanged<int> onChanged,
  ) => Row(
    children: [
      Expanded(child: Text(label)),
      IconButton(
        tooltip: 'Fewer ${label.toLowerCase()}',
        onPressed: value > 1 ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove_rounded),
      ),
      SizedBox(
        width: 32,
        child: Text(
          '$value',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppTheme.obsidianHeadings,
          ),
        ),
      ),
      IconButton(
        tooltip: 'More ${label.toLowerCase()}',
        onPressed: value < max ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add_rounded),
      ),
    ],
  );
}
