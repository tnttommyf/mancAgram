import 'mma.dart';

import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'session.dart';
import 'glass.dart';
import 'designs.dart';
import 'sports.dart';
import 'world.dart';
import 'hub_audio.dart';

const hubAreas = {
  'mancWorld': Icons.public,
  'mancCalendar': Icons.event,
  'mancBox': Icons.sports_mma,
  'mancMMA': Icons.sports_kabaddi,
  'mancBall': Icons.sports_soccer,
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
List<int> navigationOrder(Preferences p) {
  final order = [1, 2, 3];
  if (p.options['hubVisible'] != false) {
    order.insert((p.options['hubPosition'] as int? ?? 1).clamp(0, 3), 4);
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
                            value: p.options['hubPosition'] ?? 1,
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
                      for (final e in hubAreas.entries) ...[
                        SwitchListTile(
                          secondary: Icon(e.value),
                          title: Text(sportNames[e.key] ?? e.key),
                          value: p.options['hub/${e.key}'] == true,
                          onChanged: (v) => p.set('hub/${e.key}', v),
                        ),
                        if (e.key == 'mancWorld')
                          ListTile(
                            title: const Text('mancWorld-Einstellungen'),
                            trailing: const Icon(Icons.settings),
                            onTap: () => Navigator.push(
                              c,
                              MaterialPageRoute(
                                builder: (_) => World(s, settings: true),
                              ),
                            ),
                          ),
                        if (e.key == 'mancCalendar')
                          ExpansionTile(
                            title: const Text('Kalenderauswahl'),
                            children: [CalendarChoices(s)],
                          ),
                      ],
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
            for (final e in hubAreas.entries)
              if (p.options['hub/${e.key}'] == true)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Glass(
                    ListTile(
                      leading: Icon(e.value),
                      title: Text(sportNames[e.key] ?? e.key),
                      trailing: Badge.count(
                        isLabelVisible:
                            e.key == 'mancWorld' && unreadWorld(p) > 0,
                        count: unreadWorld(p),
                        child: const Icon(Icons.chevron_right),
                      ),
                      onTap: e.key == 'mancSpace'
                          ? saved
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => e.key == 'mancWorld'
                                    ? World(s)
                                    : e.key == 'mancMMA'
                                    ? MmaPage(s)
                                    : SportsPage(s, e.key),
                              ),
                            ),
                      onLongPress: e.key != 'mancWorld'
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
                                    markWorldRead(p);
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
