import 'hub_magazine.dart';
import 'hub_topics.dart';
import 'appearance.dart' show tr;
import 'mma.dart';

import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'session.dart';
import 'glass.dart';
import 'designs.dart';
import 'sports.dart';
import 'world.dart';
import 'hub_audio.dart' hide topics;

final hubAreas = {
  for (final e in areasByTopic.entries) e.value: topics[e.key]!.$2,

  'mancMMA': Icons.sports_kabaddi,

  'mancSpace': Icons.bookmark,
  'nfl': Icons.sports_football,
  'tennis': Icons.sports_tennis,
  'darts': Icons.adjust,
  'f1': Icons.sports_motorsports,
  'motogp': Icons.two_wheeler,
  'basket': Icons.sports_basketball,
  'hockey': Icons.sports_hockey,
  'snooker': Icons.circle_outlined,
  'wwe': Icons.sports_kabaddi,
  'rugby': Icons.sports_rugby,
};
List<String> hubOrder(Preferences p) => {
  ...List<String>.from(p.options['hubOrder46'] ?? [])
      .where(hubAreas.containsKey),
  ...hubAreas.keys,
}.toList();
Iterable<MapEntry<String, IconData>> visibleHub(Preferences p) sync* {
  for (final k in hubOrder(p)) {
    if (p.options['hub/$k'] == true) yield MapEntry(k, hubAreas[k]!);
  }
  if (sportNames.keys.any((k) => calendarEnabled(p.options, k))) {
    yield const MapEntry('mancCalendar', Icons.event);
  }
}

String areaName(String key) =>
    feedFor(key) != null || key == 'mancMMA' ? key : sportNames[key] ?? key;
List<int> navigationOrder(Preferences p) {
  final order = [1, 2, 3];
  if (p.options['hubVisible'] != false) {
    order.insert((p.options['hubPosition'] as int? ?? 0).clamp(0, 3), 4);
  }
  return order;
}

// The player itself stays pinned. Its settings card can be sorted independently.
List<String> _settingsOrder(Preferences p) {
  final order = hubOrder(p).where(activeSports.contains).toList();
  final saved = List<String>.from(p.options['hubOrder46'] ?? []);
  order.insert(saved.indexOf('audio').clamp(0, order.length), 'audio');
  return order;
}

class HubSettings extends StatelessWidget {
  final Session s;
  final VoidCallback open;
  const HubSettings(this.s, this.open, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.preferences;
    return Scaffold(
      appBar: AppBar(title: const Text('mancHub')),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SceneBackground(p),
          ListenableBuilder(
            listenable: p,
            builder: (c, _) => ListView(
              padding: const EdgeInsets.all(12),
              children: [
                const HubHeading('Allgemeine Einstellungen'),
                Glass(
                  Column(
                    children: [
                      ListTile(
                        title: const Text('mancHub öffnen'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.pop(c);
                          open();
                        },
                      ),
                      SwitchListTile(
                        title: const Text('In der Hauptnavigation'),
                        value: p.options['hubVisible'] != false,
                        onChanged: (v) => p.set('hubVisible', v),
                      ),
                      if (p.options['hubVisible'] != false)
                        ListTile(
                          title: const Text('Position'),
                          trailing: DropdownButton<int>(
                            value: p.options['hubPosition'] ?? 0,
                            items: [
                              for (var i = 0; i < 4; i++)
                                DropdownMenuItem(
                                  value: i,
                                  child: Text('${i + 1}'),
                                ),
                            ],
                            onChanged: (v) => p.set('hubPosition', v),
                          ),
                        ),
                      SwitchListTile(
                        title: const Text('Schwebender Audio-Player'),
                        value: p.options['hubFloat'] == true,
                        onChanged: (v) => p.set('hubFloat', v),
                      ),
                    ],
                  ),
                ),
                const HubHeading('Meine Bereiche'),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: _settingsOrder(p).length,
                  onReorderItem: (a, b) {
                    final order = _settingsOrder(p);
                    order.insert(b, order.removeAt(a));
                    p.set('hubOrder46', [...order,...hubOrder(p).where((k)=>!activeSports.contains(k))]);
                  },
                  itemBuilder: (ctx, i) {
                    final k = _settingsOrder(p)[i];
                    final label = k == 'audio'
                        ? 'Radio & Podcasts'
                        : areaName(k);
                    final feed = feedFor(k);
                    final configure =
                        p.options['hub/$k'] == true &&
                        (k == 'audio' || sectionsFor(k).isNotEmpty);
                    return Padding(
                      key: ValueKey(k),
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Glass(
                        Column(
                          children: [
                            ListTile(
                              leading: ReorderableDragStartListener(
                                index: i,
                                child: const Icon(Icons.drag_handle),
                              ),
                              title: Text(label, style: hubHeadingStyle(c)),
                              subtitle: feed == null
                                  ? null
                                  : Text(topics[feed]!.$1),
                              trailing: Switch(
                                value: p.options['hub/$k'] == true,
                                onChanged: (v) {
                                  setHubArea(p,k,v);
                                  if (feed != null) visibleTopic(p, feed, v);
                                },
                              ),
                              onTap: configure
                                  ? () => sectionSettings(c, s, k)
                                  : null,
                            ),
                            if (configure) ...[
                              const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                              ListTile(
                                leading: const Icon(Icons.tune),
                                dense: true, title: Text('$label konfigurieren', style: const TextStyle(fontWeight: FontWeight.bold)),
                                trailing: Icon(
                                  Icons.chevron_right,
                                  size: 28,
                                  color: Theme.of(c).colorScheme.primary,
                                ),
                                onTap: () => sectionSettings(c, s, k),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Hub extends StatelessWidget {
  final Session s;
  final VoidCallback saved;
  const Hub(this.s, this.saved, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = s.preferences;
    final enabled = [for(final k in activeSports)if(p.options['hub/$k']==true)MapEntry(k,hubAreas[k]!)];
    void month()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>SportsPage(s,'mancCalendar')));
    Widget audio(bool podcasts)=>Glass(ListTile(
      leading: Icon(podcasts?Icons.podcasts:Icons.radio),
      title: Text(podcasts?'Podcasts':'Radio'),trailing:const Icon(Icons.chevron_right),
      onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>Scaffold(
        appBar: AppBar(title: Text(podcasts?'Podcasts':'Radio')),
        body:Stack(fit:StackFit.expand,children:[SceneBackground(p),ListView(padding:const EdgeInsets.all(10),children:[HubPlayer(s,podcasts:podcasts)])]),
      ))),
    ));
    Widget tile(MapEntry<String, IconData> e) => HubCover(
      e.key, switch(e.key){'mancBox'=>'mancBox · ${tr(context,"Boxen","Boxing")}','mancMMA'=>'mancMMA · MMA','mancBall'=>tr(context,'Fußball','Football'),_=>areaName(e.key)},
      unread: areaUnread(p, e.key),
      open: e.key == 'mancSpace'
                        ? saved
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  feedFor(e.key) != null &&
                                      !sportTabs.containsKey(e.key)
                                  ? HubFeed(s, feedFor(e.key)!)
                                  : e.key == 'mancMMA'
                                  ? MmaPage(s)
                                  : SportsPage(s, e.key),
                            ),
                          ),
                    hold: feedFor(e.key) == null
                        ? null
                        : () => showModalBottomSheet<void>(
                            context: context,
                            builder: (c) => SafeArea(
                              child: ListTile(
                                title: const Text('Alle als gelesen markieren'),
                                onTap: () {
                                  Navigator.pop(c);
                                  markWorldRead(p, feedFor(e.key));
                                },
                              ),
                            ),
                          ),

    );
    return Stack(
      fit: StackFit.expand,
      children: [
        SceneBackground(p),
        ListView(
          key: const PageStorageKey('hub'),
          padding: const EdgeInsets.all(10),
          children: [
            if (p.options['hub/audio'] == true) audio(false),
            if (p.options['hub/audio'] != true &&
                !activeSports.any((key) => p.options['hub/$key'] == true))
              Glass(
                const ListTile(
                  title: Text(
                    'Bereiche unter Einstellungen → mancHub auswählen',
                  ),
                ),
              ),
              if(enabled.isNotEmpty)...[
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SizedBox(height:132,child:HubCover('mancCalendar',tr(context,'Kalender','Calendar'),open:month)),
                ),
                TodaySport(s,month),
              ],
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shrinkWrap: true,
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final e in enabled.where((e) => e.key != 'mancCalendar'))
                    tile(e),
                ],
              ),
            if(p.options['hub/audio']==true)audio(true),
                      ],
        ),
      ],
    );
  }
}
