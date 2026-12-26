import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/device_location.dart';
import '../../widgets/modern_kit.dart';
import '../../widgets/ui.dart';

/// Race morning: where each race starts (with directions) and GPS check-in at the start area
/// (website /dashboard/runner/check-in, API race-day/me).
class RaceDayCheckInScreen extends StatefulWidget {
  const RaceDayCheckInScreen({super.key});

  @override
  State<RaceDayCheckInScreen> createState() => _RaceDayCheckInScreenState();
}

class _RaceDayCheckInScreenState extends State<RaceDayCheckInScreen> {
  final _api = ApiClient();
  List<Map<String, dynamic>>? _races;
  String? _error;
  String? _busy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await _api.getMyRaceDay();
      if (!mounted) return;
      setState(() {
        _races = [
          for (final r in (data['races'] as List? ?? const []))
            (r as Map).cast<String, dynamic>(),
        ];
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = errorText(
            e,
            'Could not load race day. Pull down to try again.',
          ),
        );
      }
    }
  }

  String _time(Object? iso) {
    final t = DateTime.tryParse('${iso ?? ''}')?.toLocal();
    return t == null ? '' : DateFormat('d MMM, h:mm a').format(t);
  }

  Future<void> _checkIn(Map<String, dynamic> race) async {
    final id = race['registrationId'] as String;
    setState(() => _busy = id);
    try {
      final fix = await currentFix();
      if (fix == null) {
        if (mounted) {
          showSnack(
            context,
            'Turn on location and allow it for this app, then try again.',
            error: true,
          );
        }
        return;
      }
      final res = await _api.raceDayCheckIn(
        registrationId: id,
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracyM: fix.accuracy,
      );
      if (!mounted) return;
      final status = res['status'];
      final msg = switch (status) {
        'ARRIVED' => 'You are checked in. Have a great race!',
        'ALREADY' => 'You were already checked in.',
        'TOO_FAR' =>
          'You are about ${res['distanceM']} m away. Move within ${res['radiusM']} m of the start and try again.',
        'IMPRECISE' =>
          'Your location is not precise enough (±${res['accuracyM']} m). Step into the open and try again.',
        _ => 'Check-in sent.',
      };
      showSnack(
        context,
        msg,
        error: status == 'TOO_FAR' || status == 'IMPRECISE',
      );
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Race-day check-in')),
    body: RefreshIndicator(
      onRefresh: _load,
      child: _races == null && _error == null
          ? const SkeletonList(count: 2, height: 200)
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null)
                  ErrorState(message: _error!, onRetry: _load)
                else if (_races!.isEmpty)
                  const EmptyState(
                    icon: Icons.flag_outlined,
                    title: 'No paid race yet',
                    message:
                        'Check-in opens on race morning for paid race entries.',
                  )
                else ...[
                  const TabIntro(
                    'Check in at the start',
                    subtitle: 'On race morning, check in from the start area with your phone\'s location.',
                  ),
                  for (final r in _races!) _raceCard(r),
                ],
              ],
            ),
    ),
  );

  Widget _raceCard(Map<String, dynamic> r) {
    final cat = (r['category'] as Map?)?.cast<String, dynamic>() ?? const {};
    final loc = (r['location'] as Map?)?.cast<String, dynamic>();
    final window = (r['window'] as Map?)?.cast<String, dynamic>() ?? const {};
    final arrival = (r['arrival'] as Map?)?.cast<String, dynamic>();
    final state = '${window['state'] ?? ''}';
    final (label, color) = arrival != null
        ? ('Checked in ${_time(arrival['arrivedAt'])}', AppTheme.successGreen)
        : switch (state) {
            'OPEN' => ('Check-in open', AppTheme.crimsonPrimary),
            'NOT_YET_OPEN' => (
              'Opens ${_time(window['opensAt'])}',
              AppTheme.warningOrange,
            ),
            _ => ('Check-in closed', AppTheme.slateMuted),
          };
    final canCheckIn = arrival == null && state == 'OPEN' && loc != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${cat['distance'] ?? ''} · ${cat['title'] ?? ''}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.obsidianHeadings,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: StatusPill(label, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              if ((r['bibNumber'] ?? '').toString().isNotEmpty)
                'Bib #${r['bibNumber']}',
              if ((cat['startTime'] ?? '').toString().isNotEmpty)
                'Gun ${cat['startTime']}',
            ].join(' · '),
            style: TextStyle(fontSize: 12.5, color: AppTheme.slateMuted),
          ),
          const SizedBox(height: 14),
          if (loc == null)
            Text(
              'The organisers have not published the start location yet.',
              style: TextStyle(fontSize: 13.5, color: AppTheme.charcoalBody),
            )
          else ...[
            NavRowLite(
              icon: Icons.place_outlined,
              title: '${loc['name'] ?? 'Race start'}',
              subtitle: loc['directions'] as String?,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => launchUrl(
                Uri.parse('${loc['mapsUrl']}'),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.directions_outlined, size: 18),
              label: const Text('Directions in Maps'),
            ),
          ],
          if (arrival == null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: canCheckIn && _busy == null
                    ? () => _checkIn(r)
                    : null,
                icon: _busy == r['registrationId']
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.my_location_rounded),
                label: const Text('Check in here'),
              ),
            ),
            if (loc != null && window['closesAt'] != null) ...[
              const SizedBox(height: 6),
              Text(
                'Open ${_time(window['opensAt'])} to ${_time(window['closesAt'])}, within ${loc['checkInRadiusM'] ?? 300} m of the start.',
                style: TextStyle(fontSize: 12, color: AppTheme.slateMuted),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Icon + title + optional subtitle, without tap or chevron.
class NavRowLite extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  const NavRowLite({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      IconTile(icon, color: AppTheme.crimsonPrimary, size: 34),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.obsidianHeadings,
              ),
            ),
            if ((subtitle ?? '').isNotEmpty)
              Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: AppTheme.slateMuted,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
