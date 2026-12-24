import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/tourism.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';
import 'tourism_package_screen.dart';

/// One hotel or operator: every live offer, facilities, place and reviews.
/// Pops `true` after a booking request was sent.
class TourismPartnerScreen extends StatefulWidget {
  final String partnerId;
  final String name;
  final bool runnerDiscount;
  const TourismPartnerScreen({
    super.key,
    required this.partnerId,
    required this.name,
    this.runnerDiscount = false,
  });

  @override
  State<TourismPartnerScreen> createState() => _TourismPartnerScreenState();
}

class _TourismPartnerScreenState extends State<TourismPartnerScreen> {
  static const _groups = {
    'Room types': {'STAY'},
    'Stay packages': {'PACKAGE'},
    'Tours, transfers and more': {'TOUR', 'TRANSPORT', 'OTHER'},
  };

  Json? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ApiClient().getTourismPartner(widget.partnerId);
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _open(Json p) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TourismPackageScreen(
          package: p,
          runnerDiscount: widget.runnerDiscount,
        ),
      ),
    );
    if (sent == true && mounted) Navigator.pop(context, true);
  }

  static List<Json> _rows(Object? list) => [
    if (list is List)
      for (final r in list)
        if (r is Map) r.cast<String, dynamic>(),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.baseCanvas,
    appBar: AppBar(
      title: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
    body: _data == null && _error == null
        ? const SkeletonList()
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: _data == null
                  ? [ErrorState(message: _error!, onRetry: _load)]
                  : _content(_data!),
            ),
          ),
  );

  List<Widget> _content(Json data) {
    final text = Theme.of(context).textTheme;
    final partner = (data['partner'] as Map?)?.cast<String, dynamic>() ?? {};
    final packages = _rows(data['packages']);
    final reviews = _rows(data['reviews']);
    final amenities = (partner['amenities'] as List?) ?? const [];
    final prices = [
      for (final p in packages)
        if (p['priceInr'] is num) p['priceInr'] as num,
    ]..sort();
    final lat = partner['latitude'], lng = partner['longitude'];
    final rating = ratingLine(partner['rating']);
    return [
      StatusCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${partner['businessName'] ?? widget.name}',
              style: text.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              [
                '${partner['serviceType'] ?? ''}',
                partner['verified'] == true
                    ? 'Verified business'
                    : 'Approved partner',
              ].where((s) => s.isNotEmpty).join(' · '),
              style: text.bodySmall,
            ),
            const SizedBox(height: 8),
            Text(
              [
                '${partner['location'] ?? ''}',
                startLineDistance(partner),
              ].where((s) => s.isNotEmpty).join(' · '),
            ),
            const SizedBox(height: 4),
            Text(
              [
                rating.isEmpty ? 'No reviews yet' : 'Rated $rating',
                if (prices.isNotEmpty) 'From ${formatInr(prices.first)}',
              ].join(' · '),
              style: text.bodySmall,
            ),
            if (lat is num && lng is num)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => openMap(lat, lng),
                icon: const Icon(Icons.place_outlined, size: 18),
                label: const Text('Open in maps'),
              ),
          ],
        ),
      ),
      StartLineLink(startLine: data['startLine']),
      const SizedBox(height: 16),
      if (packages.isEmpty)
        const EmptyState(
          icon: Icons.hotel_outlined,
          title: 'Nothing bookable right now',
          message: 'This partner has no live offers at the moment. Check back closer to race weekend.',
        ),
      for (final g in _groups.entries)
        if (packages.any((p) => g.value.contains(p['kind']))) ...[
          SectionHeader(title: g.key),
          for (final p in packages.where((p) => g.value.contains(p['kind'])))
            TourismPackageCard(
              package: p,
              showPartner: false,
              onTap: () => _open(p),
            ),
          const SizedBox(height: 12),
        ],
      if (amenities.isNotEmpty) ...[
        const SectionHeader(title: 'Property amenities'),
        StatusCard(
          child: Text(
            amenities.map((a) => tourismAmenities[a] ?? '$a').join(', '),
          ),
        ),
        const SizedBox(height: 24),
      ],
      if (reviews.isNotEmpty) ...[
        const SectionHeader(title: 'Guest reviews'),
        StatusCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final r in reviews) ReviewTile(review: r)],
          ),
        ),
      ],
    ];
  }
}
