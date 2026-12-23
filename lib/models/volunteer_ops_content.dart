// GENERATED from frontend/src/lib/volunteerOps.ts. Do not edit by hand; item ids are stored on the volunteer record.

class ChecklistGroup {
  final String title;
  final List<(String, String)> items; // (id, label)
  const ChecklistGroup(this.title, this.items);
}

class SopBlock {
  final String? heading;
  final String? tone; // warning | error
  final List<String> points;
  const SopBlock(this.heading, this.tone, this.points);
}

class SopSection {
  final String id, title, summary;
  final List<SopBlock> blocks;
  const SopSection(this.id, this.title, this.summary, this.blocks);
}

const Map<String, List<ChecklistGroup>> kVolunteerChecklists = {
  'Water Stations': [
    ChecklistGroup('Before your shift', [
      (
        'gen-briefing',
        'Attended the volunteer briefing (or read this SOP manual)',
      ),
      ('gen-kit', 'Wearing volunteer jersey, cap and accreditation badge'),
      ('gen-phone', 'Phone charged; race control and supervisor numbers saved'),
      ('gen-report', 'Reported to supervisor at the station on time'),
    ]),
    ChecklistGroup('Station setup', [
      (
        'hyd-signage',
        '\'Water ahead\' sign placed about 200 m before the first table',
      ),
      ('hyd-tables', 'Tables set on the agreed side with a clear runner lane'),
      (
        'hyd-cups',
        'Cups pre-filled half to two-thirds (water first, electrolyte after)',
      ),
      ('hyd-bins', 'Cup-drop bins placed after the last table'),
      (
        'hyd-reserve',
        'Reserve water and ice stock counted; refill plan agreed',
      ),
    ]),
    ChecklistGroup('During the race', [
      (
        'hyd-arm',
        'Holding cups at arm\'s length, standing still, off the course line',
      ),
      ('hyd-shout', 'Calling out \'Water\' / \'Electrolyte\' clearly'),
      (
        'hyd-clear',
        'Slip hazards (cups, spills) cleared from the running lane',
      ),
      ('hyd-sweep', 'Station kept open until the sweep vehicle passed'),
    ]),
    ChecklistGroup('Close-out', [
      ('gen-incidents', 'All incidents at my station logged on the dashboard'),
      (
        'gen-handover',
        'Handed over to supervisor and returned shared equipment',
      ),
      ('gen-checkout', 'Checked out of my shift on the dashboard'),
    ]),
  ],
  'Course Marshals': [
    ChecklistGroup('Before your shift', [
      (
        'gen-briefing',
        'Attended the volunteer briefing (or read this SOP manual)',
      ),
      ('gen-kit', 'Wearing volunteer jersey, cap and accreditation badge'),
      ('gen-phone', 'Phone charged; race control and supervisor numbers saved'),
      ('gen-report', 'Reported to supervisor at the station on time'),
    ]),
    ChecklistGroup('Position setup', [
      (
        'mar-position',
        'At assigned marshal point; turn/route direction confirmed',
      ),
      (
        'mar-barriers',
        'Cones and barriers in place; vehicle access points closed',
      ),
      ('mar-whistle', 'Whistle and flag ready'),
    ]),
    ChecklistGroup('During the race', [
      ('mar-direct', 'Directing runners and keeping spectators off the course'),
      (
        'mar-watch',
        'Watching for runners in distress (wobbling, confusion, collapse)',
      ),
      ('mar-sweep', 'Held position until the sweep vehicle passed'),
    ]),
    ChecklistGroup('Close-out', [
      ('gen-incidents', 'All incidents at my station logged on the dashboard'),
      (
        'gen-handover',
        'Handed over to supervisor and returned shared equipment',
      ),
      ('gen-checkout', 'Checked out of my shift on the dashboard'),
    ]),
  ],
  'Baggage Drop': [
    ChecklistGroup('Before your shift', [
      (
        'gen-briefing',
        'Attended the volunteer briefing (or read this SOP manual)',
      ),
      ('gen-kit', 'Wearing volunteer jersey, cap and accreditation badge'),
      ('gen-phone', 'Phone charged; race control and supervisor numbers saved'),
      ('gen-report', 'Reported to supervisor at the station on time'),
    ]),
    ChecklistGroup('Counter setup', [
      ('bag-racks', 'Racks laid out by bib number range with signage'),
      ('bag-tags', 'Bag tags and markers ready'),
    ]),
    ChecklistGroup('During the event', [
      ('bag-tag-check', 'Every bag tagged with a bib number before accepting'),
      ('bag-id-check', 'Bags returned only against the matching bib'),
      (
        'bag-unclaimed',
        'Unclaimed bags logged and handed to the lost-and-found desk',
      ),
    ]),
    ChecklistGroup('Close-out', [
      ('gen-incidents', 'All incidents at my station logged on the dashboard'),
      (
        'gen-handover',
        'Handed over to supervisor and returned shared equipment',
      ),
      ('gen-checkout', 'Checked out of my shift on the dashboard'),
    ]),
  ],
  'Medal Distribution': [
    ChecklistGroup('Before your shift', [
      (
        'gen-briefing',
        'Attended the volunteer briefing (or read this SOP manual)',
      ),
      ('gen-kit', 'Wearing volunteer jersey, cap and accreditation badge'),
      ('gen-phone', 'Phone charged; race control and supervisor numbers saved'),
      ('gen-report', 'Reported to supervisor at the station on time'),
    ]),
    ChecklistGroup('Finish-area setup', [
      ('med-stock', 'Medal stock counted per category and staged'),
      ('med-lanes', 'Finish chute lanes clear; keep runners moving forward'),
    ]),
    ChecklistGroup('During the finish', [
      ('med-category', 'Matching the medal to the bib colour/category'),
      (
        'med-watch',
        'Watching finishers for collapse; medics alerted immediately',
      ),
    ]),
    ChecklistGroup('Close-out', [
      ('gen-incidents', 'All incidents at my station logged on the dashboard'),
      (
        'gen-handover',
        'Handed over to supervisor and returned shared equipment',
      ),
      ('gen-checkout', 'Checked out of my shift on the dashboard'),
    ]),
  ],
  'Information Desk': [
    ChecklistGroup('Before your shift', [
      (
        'gen-briefing',
        'Attended the volunteer briefing (or read this SOP manual)',
      ),
      ('gen-kit', 'Wearing volunteer jersey, cap and accreditation badge'),
      ('gen-phone', 'Phone charged; race control and supervisor numbers saved'),
      ('gen-report', 'Reported to supervisor at the station on time'),
    ]),
    ChecklistGroup('Desk setup', [
      ('inf-maps', 'Route maps, schedule and FAQ sheets on the desk'),
      ('inf-lost', 'Lost-and-found and lost-child procedure ready'),
    ]),
    ChecklistGroup('During the event', [
      ('inf-log', 'Lost persons / complaints logged as incidents'),
      (
        'inf-escalate',
        'Medical or security questions escalated to race control',
      ),
    ]),
    ChecklistGroup('Close-out', [
      ('gen-incidents', 'All incidents at my station logged on the dashboard'),
      (
        'gen-handover',
        'Handed over to supervisor and returned shared equipment',
      ),
      ('gen-checkout', 'Checked out of my shift on the dashboard'),
    ]),
  ],
};

/// Checklist for a role (falls back to the common before/close-out groups).
List<ChecklistGroup> volunteerChecklistFor(String? role) =>
    kVolunteerChecklists[role] ??
    [
      kVolunteerChecklists.values.first.first,
      kVolunteerChecklists.values.first.last,
    ];

const List<SopSection> kSopSections = [
  SopSection(
    'hydration-layout',
    'Hydration station layout',
    'How a station is laid out, from the advance sign to the cup-drop zone.',
    [
      SopBlock('Layout in running order', null, [
        'About 200 m before: \'Water ahead\' sign so runners can choose a side.',
        'Tables 1-2: water. Tables 3-4: electrolyte. Any fruit or energy items last.',
        'Tables on the agreed side (both sides for large stations) with a clear running lane of at least 3 m.',
        '50-100 m after the last table: cup-drop zone with bins and a volunteer sweeping cups off the road.',
        'Medical point or first-aid kit within sight of the station.',
      ]),
      SopBlock('Serving', null, [
        'Fill cups half to two-thirds: full cups spill and runners cannot drink from them on the move.',
        'Stand still and hold the cup out at arm\'s length; let runners take it. Never step into the running line.',
        'Call out what you hold (\'Water!\', \'Electrolyte!\').',
        'Keep restocking from the back of the table; front-line servers do not leave the line.',
        'Stay open until the sweep vehicle passes, even if few runners are left.',
      ]),
    ],
  ),
  SopSection(
    'heat-illness',
    'Heat exhaustion recognition',
    'Spot heat illness early, act, and escalate the red flags immediately.',
    [
      SopBlock('Signs of heat exhaustion', null, [
        'Heavy sweating with pale, cool or clammy skin',
        'Dizziness, headache, nausea or vomiting',
        'Muscle cramps, weakness, fast weak pulse',
        'Runner slowing sharply, wobbling or stopping',
      ]),
      SopBlock('What to do', null, [
        'Stop the runner and move them to shade; lay them down with legs raised.',
        'Loosen tight clothing; cool with wet cloths or sponges and fanning.',
        'If fully alert and not vomiting: small sips of water or electrolyte.',
        'Call the medical team or race control. Stay with the runner; do not let them continue until a medic clears them.',
      ]),
      SopBlock(
        'Red flags: possible heat stroke. Press SOS and call 108',
        'error',
        [
          'Confusion, slurred speech, strange behaviour or aggression',
          'Collapse, seizure or unconsciousness',
          'Very hot skin (it may be dry or still sweaty)',
          'Start cooling straight away (cold water, ice packs at neck, armpits and groin) while help comes. Give nothing to drink if the runner is not fully alert.',
        ],
      ),
      SopBlock('Also watch for', 'warning', [
        'A confused or vomiting runner who has been drinking a lot of plain water may have low blood sodium. Do not give more water; get a medic.',
        'Any runner with chest pain or breathlessness out of proportion to effort: SOS immediately.',
      ]),
    ],
  ),
  SopSection(
    'radio',
    'Radio etiquette',
    'Keep the channel clear so emergencies get through.',
    [
      SopBlock('Every call', null, [
        'Listen first; never talk over another call.',
        'Press, wait one second, then speak. Hold the radio 5 cm from your mouth.',
        'Call format: \'Control, this is Water Point 4.\' Wait for \'Go ahead.\'',
        'Keep it short: location, bib number, what is happening, what you need.',
        'Repeat back instructions you receive (\'Copy, sending runner to medical tent\').',
        'Use \'Over\' when you expect a reply and \'Out\' when the call is finished.',
        'Spell bib letters with the phonetic alphabet (Alpha, Bravo, Charlie...).',
      ]),
      SopBlock('Emergencies', 'error', [
        'Start with \'Emergency, emergency, emergency\' so all other traffic stops.',
        'Then give location, bib number and the problem. Also press SOS on this dashboard.',
      ]),
      SopBlock('Do not', null, [
        'Share names, phone numbers or medical details on an open channel: use the bib number.',
        'Use codes you were not briefed on, or chat on the channel.',
        'Let your battery run flat; tell your supervisor before it does.',
      ]),
    ],
  ),
  SopSection(
    'lost-person',
    'Lost child or lost person',
    'Keep them with you and safe; never hand a child to anyone unverified.',
    [
      SopBlock(null, null, [
        'Stay with the person at your station; keep them visible and calm.',
        'Log a \'Lost person\' incident with a description (age, clothing) and your location.',
        'Hand a child over only to the information desk or police, or to a guardian verified by race control.',
      ]),
    ],
  ),
];
