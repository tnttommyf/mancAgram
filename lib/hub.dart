import 'hub_topics.dart';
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
  'mancCalendar': Icons.event,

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
String areaName(String key) =>
    feedFor(key) != null || key == 'mancMMA' ? key : sportNames[key] ?? key;
List<int> navigationOrder(Preferences p) {
  final order = [1, 2, 3];
  if (p.options['hubVisible'] != false) {
    order.insert((p.options['hubPosition'] as int? ?? 0).clamp(0, 3), 4);
  }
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
                Glass(
                  ListTile(
                    title: const Text('mancHub öffnen'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(c);
                      open();
                    },
                  ),
                ),
                Glass(
                  Column(
                    children: [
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
                Glass(
                  Column(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(Icons.radio),
                        title: const Text('Radio & Podcasts'),
                        value: p.options['hub/audio'] == true,
                        onChanged: (v) => p.set('hub/audio', v),
                      ),
                      ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        itemCount: hubAreas.length,
                        onReorderItem: (a, b) {
                          final order = hubOrder(p);
                          order.insert(b, order.removeAt(a));
                          p.set('hubOrder46', order);
                        },
                        itemBuilder: (ctx, i) {
                          final k = hubOrder(p)[i];
                          final feed = feedFor(k);
                          return Column(
                            key: ValueKey(k),
                            children: [
                              ListTile(
                                leading: ReorderableDragStartListener(
                                  index: i,
                                  child: const Icon(Icons.drag_handle),
                                ),
                                title: Text(
                                  areaName(k),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: feed == null
                                    ? null
                                    : Text(topics[feed]!.$1),
                                trailing: Switch(
                                  value: p.options['hub/$k'] == true,
                                  onChanged: (v) {
                                    p.set('hub/$k', v);
                                    if (feed != null) visibleTopic(p, feed, v);
                                  },
                                ),
                                onTap: sectionsFor(k).isEmpty
                                    ? null
                                    : () => sectionSettings(c, s, k),
                              ),
                              if (k == 'mancCalendar')
                                ExpansionTile(
                                  title: const Text('Kalenderauswahl'),
                                  children: [CalendarChoices(s)],
                                ),
                              if (p.options['hub/$k'] == true &&
                                  sectionsFor(k).isNotEmpty)
                                ListTile(
                                  leading: const Icon(Icons.tune),
                                  title: const Text('Unterkategorien'),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => sectionSettings(c, s, k),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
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
    return Stack(
      fit: StackFit.expand,
      children: [
        SceneBackground(p),
        ListView(
          key: const PageStorageKey('hub'),
          padding: const EdgeInsets.all(10),
          children: [
            if (p.options['hub/audio'] == true) HubPlayer(s),
            if (p.options['hub/audio'] != true &&
                !hubAreas.keys.any((key) => p.options['hub/$key'] == true))
              Glass(
                const ListTile(
                  title: Text(
                    'Bereiche unter Einstellungen → mancHub auswählen',
                  ),
                ),
              ),
            for (final e in hubOrder(p).map((k) => MapEntry(k, hubAreas[k]!)))
              if (p.options['hub/${e.key}'] == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Glass(
                    ListTile(
                      leading: Icon(e.value),
                      title: Text(
                        areaName(e.key),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      trailing: Badge.count(
                        isLabelVisible: areaUnread(p, e.key) > 0,
                        count: areaUnread(p, e.key),
                        child: const Icon(Icons.chevron_right),
                      ),
                      onTap: e.key == 'mancSpace'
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
                      onLongPress: feedFor(e.key) == null
                          ? null
                          : () => showModalBottomSheet<void>(
                              context: context,
                              builder: (c) => SafeArea(
                                child: ListTile(
                                  title: const Text(
                                    'Alle als gelesen markieren',
                                  ),
                                  onTap: () {
                                    Navigator.pop(c);
                                    markWorldRead(p, feedFor(e.key));
                                  },
                                ),
                              ),
                            ),
                    ),
                    metal: true,
                  ),
                ),
          ],
        ),
      ],
    );
  }
}
