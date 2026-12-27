import 'sports.dart' show sportNames, CalendarChoices;

import 'package:material_ui/material_ui.dart';

import 'boxing.dart' show BoxSettings;
import 'news21.dart' show NewsSettings;
import 'world.dart';
import 'preferences.dart';
import 'session.dart';
import 'designs.dart';
import 'glass.dart';
import 'telegram.dart';

const areasByTopic = {
  'boxing': 'mancBox',
  'football': 'mancBall',
  'crime': 'mancCrime',
  'lifestyle': 'mancLifestyle',
  'health': 'mancHealth',
  'psychology': 'mancPsychology',
  'tech': 'mancTech',
  'mystery': 'mancMystery',
  'fun': 'mancFun',
  'food': 'mancFood',
  'facts': 'mancFacts',
  'gaming': 'mancGaming',
  'records': 'mancRecords',
  'cinema': 'mancCinema',
  'news': 'mancNews',
};
String? feedFor(String area) =>
    areasByTopic.entries.where((e) => e.value == area).firstOrNull?.key;
const sportTabs = {
  'mancBox': [
    'Boxing News',
    'Fightcards',
    'Ergebnisse',
    'Aktuelle Weltmeister',
    'Boxervergleich',
    'Favoriten',
  ],
  'mancBall': [
    'Football News',
    'Live-Ergebnisse',
    'Spielplan',
    'Spielergebnisse',
    'Tabellen',
    'Torschützen',
    'Vereine',
    'Spieler',
    'Favoriten',
  ],
  'mancMMA': [
    'News',
    'Fightcards',
    'Ergebnisse',
    'Champions',
    'Ranglisten',
    'Kämpfervergleich',
    'Favoriten',
  ],
};
List<String> sectionsFor(String area) {
  if (sportTabs.containsKey(area)) return sportTabs[area]!;
  final k = feedFor(area);
  if (k != null) {
    return [
      for (final f in worldFilters[k] ?? <(String, String)>[]) f.$1,
      'Favoriten',
    ];
  }
  if (area == 'mancSpace' || area == 'mancCalendar') return [];
  return ['Aktuelles', 'Spielplan', 'Ergebnisse'];
}

List<String> sectionSelection(Preferences p, String area) {
  final allowed = sectionsFor(area);
  return List<String>.from(p.options['hubParts/$area'] ?? [])
      .where(allowed.contains)
      .toSet()
      .toList();
}

bool inSection(String k, String label, Json row) {
  final filters = worldFilters[k] ?? [];
  final index = filters.indexWhere((f) => f.$1 == label);
  if (index < 0) return false;
  final text = [
    row['title'],
    row['summary'],
    row['tag'],
    row['media'],
    if (row['image'] != null) 'image',
  ].join(' ');
  if (RegExp(filters[index].$2, caseSensitive: false).hasMatch(text)) {
    return true;
  }
  return categoryFor(k, row) == index + 1;
}

List<Json> hubArticles(Preferences p, String k, String? selected) {
  final area = areasByTopic[k]!;
  final labels = sectionSelection(p, area);
  if (selected == 'Favoriten') {
    return savedWorld(p).where((r) => r['topic'] == k).toList();
  }
  if (sportTabs.containsKey(area)) return editions(p, k);
  return editions(p, k)
      .where(
        (r) => selected == null
            ? labels.any((l) => inSection(k, l, r))
            : inSection(k, selected, r),
      )
      .toList();
}

int areaUnread(Preferences p, String area) {
  final k = feedFor(area);
  if (k == null || p.options['hub/$area'] != true) return 0;
  final labels = sectionSelection(p, area);
  if (sportTabs.containsKey(area) && !labels.any((v) => v.endsWith('News'))) {
    return 0;
  }
  final read = seen(p, k);
  return hubArticles(p, k, null).where((r) => !read.contains(r['url'])).length;
}

Future<void> sectionSettings(BuildContext c, Session s, String area) =>
    Navigator.push<void>(
      c,
      MaterialPageRoute(builder: (_) => HubSections(s, area)),
    );

class HubSections extends StatelessWidget {
  final Session s;
  final String area;
  const HubSections(this.s, this.area, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.preferences, k = feedFor(area);
    return Scaffold(
      appBar: AppBar(title: Text(area)),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SceneBackground(p),
          ListenableBuilder(
            listenable: p,
            builder: (c, _) {
              final picked = sectionSelection(p, area);
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (k != null)
                    Glass(
                      ListTile(
                        title: const Text('Benachrichtigungen'),
                        trailing: const Icon(Icons.notifications_outlined),
                        onTap: () => Navigator.push(
                          c,
                          MaterialPageRoute(
                            builder: (_) => k == 'boxing'
                                ? BoxSettings(s)
                                : NewsSettings(s, k),
                          ),
                        ),
                      ),
                    ),
                  if (sportNames.containsKey(area)) CalendarChoices(s, area),
                  for (final label in sectionsFor(area))
                    CheckboxListTile(
                      value: picked.contains(label),
                      title: Text(label),
                      onChanged: (v) {
                        final next = sectionSelection(p, area);
                        if (!next.remove(label)) next.add(label);
                        p.set('hubParts/$area', next);
                      },
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class HubFeed extends StatefulWidget {
  final Session s;
  final String topic;
  const HubFeed(this.s, this.topic, {super.key});
  @override
  State<HubFeed> createState() => _Feed();
}

class _Feed extends State<HubFeed> {
  String? active;
  @override
  Widget build(BuildContext c) {
    final p = widget.s.preferences, k = widget.topic, area = areasByTopic[k]!;
    return ListenableBuilder(
      listenable: p,
      builder: (c, _) {
        final choices = sectionSelection(p, area);
        final selection = choices.contains(active)
            ? active
            : choices.firstOrNull;
        return World(
          widget.s,
          key: ValueKey((area, selection)),
          topic: k,
          hubLabel: area,
          filtered: selection == null ? [] : hubArticles(p, k, selection),
          controls: Wrap(
            spacing: 6,
            children: [
              for (final v in choices)
                ChoiceChip(
                  label: Text(v),
                  selected: v == selection,
                  onSelected: (_) => setState(() => active = v),
                ),
              if (choices.isEmpty)
                TextButton(
                  onPressed: () => sectionSettings(c, widget.s, area),
                  child: const Text('Unterkategorien auswählen'),
                ),
            ],
          ),
        );
      },
    );
  }
}
