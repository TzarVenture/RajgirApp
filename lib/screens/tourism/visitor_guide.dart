import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_theme.dart';
import '../../widgets/status_card.dart';
import '../../widgets/ui.dart';

typedef _Entry = ({String title, String tag, String text});

/// Sights, food, travel and emergency numbers. Same text as the website (frontend/src/lib/tourism.ts).
const _guide = <String, List<_Entry>>{
  'Temples and sights': [
    (
      title: 'Vishwa Shanti Stupa',
      tag: 'Race venue',
      text: 'Gleaming white peace pagoda on Ratnagiri Hill; the marathon start and finish line.',
    ),
    (
      title: 'Griddhakuta (Vulture Peak)',
      tag: 'Buddhist heritage',
      text: 'Where the Buddha is said to have taught the Lotus Sutra. A short, scenic climb.',
    ),
    (
      title: 'Cyclopean Wall',
      tag: 'Ancient history',
      text: 'Remains of a roughly 2,500-year-old fortification of ancient Magadha.',
    ),
    (
      title: 'Venu Vana and Karanda Tank',
      tag: 'Buddhist heritage',
      text:
          'Bamboo grove and pond associated with the Buddha\'s stay in Rajgir.',
    ),
    (
      title: 'Brahma Kund hot springs',
      tag: 'Pilgrimage',
      text:
          'Natural hot springs and temples, visited by pilgrims for centuries.',
    ),
    (
      title: 'Nalanda ruins',
      tag: 'UNESCO site',
      text: 'UNESCO World Heritage site of the ancient university, about 12 km away.',
    ),
  ],
  'Adventure': [
    (
      title: 'Rajgir ropeway',
      tag: 'Easy',
      text: 'Chairlift up to the Vishwa Shanti Stupa with valley views.',
    ),
    (
      title: 'Glass bridge and nature safari',
      tag: 'Family',
      text: 'Zoo safari and the glass bridge in the forest reserve.',
    ),
    (
      title: 'Hill trekking',
      tag: 'Moderate',
      text:
          'Trails across the five hills of Rajgir; best in the early morning.',
    ),
  ],
  'Food': [
    (
      title: 'Litti chokha and Bihari thali',
      tag: 'Local cuisine · Rajgir market',
      text: 'The classic pre-race carb meal is a lighter thali; save litti for after.',
    ),
    (
      title: 'Race-eve pasta dinner',
      tag: 'Official event · Expo venue',
      text: 'Available as an add-on at registration.',
    ),
    (
      title: 'Tea and snack stalls',
      tag: 'Snacks · Near Kund Ground',
      text: 'Open early on race morning.',
    ),
  ],
  'Getting here': [
    (
      title: 'Air',
      tag: 'Patna (PAT) or Gaya (GAY) airport',
      text: 'About 2 to 2.5 hours by road to Rajgir. Official AC shuttles run from both.',
    ),
    (
      title: 'Train',
      tag: 'Rajgir station, or Gaya / Patna Junction',
      text: 'Rajgir has a direct station; Patna Junction and Gaya Jn. are the main hubs.',
    ),
    (
      title: 'Road',
      tag: 'Patna - Bakhtiyarpur - Rajgir',
      text: 'Around 100 km by road. Buses and local taxis available.',
    ),
    (
      title: 'Local',
      tag: 'Auto, e-rickshaw and taxi',
      text: 'Fares are fixed per route at the stand; confirm before boarding.',
    ),
  ],
};

const _emergency = {
  'National emergency': '112',
  'Ambulance': '108',
  'Police': '100',
  'Women helpline': '1091',
};

class VisitorGuide extends StatelessWidget {
  const VisitorGuide({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final group in _guide.entries) ...[
          SectionHeader(title: group.key),
          StatusCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, e) in group.value.indexed) ...[
                  if (i > 0) const Divider(height: 24),
                  Text(e.title, style: text.titleMedium),
                  Text(e.tag, style: text.bodySmall),
                  const SizedBox(height: 4),
                  Text(e.text),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
        const SectionHeader(title: 'Emergency numbers'),
        StatusCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final e in _emergency.entries)
                ListTile(
                  leading: Icon(
                    Icons.call_outlined,
                    color: AppTheme.crimsonPrimary,
                  ),
                  title: Text(e.key),
                  trailing: Text(e.value, style: text.titleMedium),
                  onTap: () => launchUrl(Uri(scheme: 'tel', path: e.value)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
