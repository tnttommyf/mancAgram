import 'hub_audio.dart' as sound show countries, languages, topics;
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
    'Ranglisten',
    'Boxervergleich',
    'Favoriten',
  ],
  'mancBall': [
    'Football News',
    'Live-Ergebnisse',
    'Spielplan',
    'Spielergebnisse',
    'Tabellen',
    'Mannschaftsvergleich',
    'Spielervergleich',
    'Weltmeister',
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
  if(area=='f1') return ['Aktuelles','Spielplan','Ergebnisse','Fahrer','Teams','Fahrerwertung','Konstrukteurswertung','Weltmeister'];

  if (area == 'mancSpace' || area == 'mancCalendar') return [];
  return ['Aktuelles', 'Spielplan', 'Ergebnisse',if(sportNames.containsKey(area))'Weltmeister'];
}

void setHubArea(Preferences p,String area,bool enable) {
  final key='hubParts/$area';
  if(enable && area!='audio' && !p.options.containsKey(key) && p.options['hub/$area']!=true && sectionsFor(area).isNotEmpty){
    p.options[key]=sectionsFor(area).toList();
  }
  p.set('hub/$area',enable);
}

List<String> sectionSelection(Preferences p, String area) {
  final allowed = sectionsFor(area);
  final stored=List<String>.from(p.options['hubParts/$area'] ?? <String>[]);
  if(!p.options.containsKey('hubNewParts/$area')){
    if(area=='mancBall'&&stored.isNotEmpty)stored.addAll(['Spielervergleich','Mannschaftsvergleich']);
    if(area=='mancBox'&&stored.contains('Boxervergleich'))stored.add('Ranglisten');
  }
  return stored
      .where(allowed.contains)
      .toSet()
      .toList();
}

bool politicalFun(Json row) => const ['NDR · extra 3','NewsThump','Der Postillon'].contains(row['source']) ||
 RegExp(r'\b(politik\w*|politisch\w*|politic\w*|kanzler\w*|bundestag\w*|parteien?|regierung\w*|president\w*|präsident\w*|minister\w*|trump|merz|putin|afd|cdu|spd|election\w*|wahlen|krieg|parlament\w*|democrats?|republicans?)\b',caseSensitive:false).hasMatch("${row['title']} ${row['summary']}");

bool inSection(String k, String label, Json row) {
  if(k=='fun' && politicalFun(row)) return false;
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

TextStyle hubHeadingStyle(BuildContext c) {
  final theme = Theme.of(c);
  final base = theme.textTheme.titleMedium!;
  return base.copyWith(
    fontSize: (base.fontSize ?? 16) * 1.3,
    fontWeight: FontWeight.bold,
    color: theme.colorScheme.primary,
  );
}

class HubHeading extends StatelessWidget {
  final String text;
  const HubHeading(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 18, 12, 10),
    child: Text(text, style: hubHeadingStyle(context)),
  );
}

class HubSections extends StatelessWidget {
  final Session s;
  final String area;
  const HubSections(this.s, this.area, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.preferences, k = feedFor(area);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          area == 'audio'
              ? 'Radio & Podcasts'
              : sportNames.containsKey(area) && k == null && area != 'mancMMA'
              ? sportNames[area]!
              : area,
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SceneBackground(p),
          ListenableBuilder(
            listenable: p,
            builder: (c, _) {
              if (area == 'audio') {
                Widget choices(
                  String title,
                  String key,
                  Map<String, String> labels,
                  Iterable<String> defaults,
                ) {
                  final values = List<String>.from(p.options[key] ?? defaults);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      HubHeading(title),
                      Glass(
                        Column(
                          children: [
                            for (final entry in labels.entries)
                              SwitchListTile(
                                title: Text(entry.value),
                                value: values.contains(entry.key),
                                onChanged: (on) {
                                  if (on) {
                                    values.add(entry.key);
                                  } else {
                                    values.remove(entry.key);
                                  }
                                  if (key == 'countries' &&
                                      p.options['stationView'] == entry.key &&
                                      !on) {
                                    p.options['stationView'] = 'Favoriten';
                                  }
                                  p.set(key, values);
                                },
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    choices(
                      'Radioländer',
                      'countries',
                      sound.countries,
                      sound.countries.keys,
                    ),
                    choices('Podcast-Sprachen', 'spoken', sound.languages, [
                      'DE',
                    ]),
                    choices('Podcast-Themen', 'interests', {
                      for (final topic in sound.topics) topic: topic,
                    }, sound.topics),
                  ],
                );
              }
              final picked = sectionSelection(p, area);
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (k != null) ...[
                    const HubHeading('Benachrichtigungen'),
                    Glass(
                      k == 'boxing'
                          ? BoxSettings(s, embedded: true)
                          : NewsSettings(s, k, embedded: true),
                    ),
                  ],
                  if (sportNames.containsKey(area)) ...[
                    const HubHeading('Kalender'),
                    Glass(CalendarChoices(s, area)),
                  ],
                  const HubHeading('Inhalte & Funktionen'),
                  Glass(
                    Column(
                      children: [
                        for (final label in sectionsFor(area))
                          SwitchListTile(
                            dense:true, value: picked.contains(label),
                            title: Text(label),
                            onChanged: (v) {
                              final next = sectionSelection(p, area);
                              if (!next.remove(label)) next.add(label);
                              if(area=='mancBall'||area=='mancBox')p.options['hubNewParts/$area']=true;
                              p.set('hubParts/$area', next);
                            },
                          ),
                      ],
                    ),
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
