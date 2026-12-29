import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'effects.dart' show palette37;
import 'glass.dart';
import 'pinned_cards.dart';
import 'preferences.dart';

class DmBannerSettings extends StatelessWidget {
  final Preferences prefs;
  const DmBannerSettings(this.prefs, {super.key});

  static const _colors = [
    ('Rot', 'Red', 0xffff0000),
    ('Blau', 'Blue', 0xff1976ff),
    ('Grün', 'Green', 0xff0dc757),
    ('Pink', 'Pink', 0xffff3399),
    ('Lila', 'Purple', 0xffa855f7),
    ('Orange', 'Orange', 0xffff7900),
    ('Gold', 'Gold', 0xffffc928),
    ('Türkis', 'Turquoise', 0xff00c8ba),
  ];
  static const _neon = [
    ('Neongrün', 'Neon green', 0xff39ff14),
    ('Neonpink', 'Neon pink', 0xffff00c8),
    ('Neonblau', 'Neon blue', 0xff00edff),
    ('Neongelb', 'Neon yellow', 0xffedff00),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: prefs,
    builder: (c, _) {
      final current = dmBannerColor(prefs);
      void select(Color color) {
        if (color.toARGB32() != current.toARGB32()) {
          prefs.set('dmBannerColor', color.toARGB32());
        }
      }

      Widget choices(List<(String, String, int)> items) => Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final (de, en, value) in items)
            ChoiceChip(
              label: Text(tr(c, de, en)),
              avatar: CircleAvatar(backgroundColor: Color(value)),
              selected: current.toARGB32() == value,
              showCheckmark: false,
              onSelected: (_) => select(Color(value)),
            ),
        ],
      );
      return Scaffold(
        appBar: AppBar(title: const Text('DM-Banner')),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: dmBannerFrame(
                  prefs,
                  Glass(
                    ListTile(
                      leading: const Icon(Icons.mark_chat_unread_outlined),
                      title: Text(
                        tr(c, 'Privatnachricht', 'Private message'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        tr(c, 'Live-Vorschau', 'Live preview'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Badge(label: Text('1')),
                    ),
                    chatCard: prefs,
                    radius: 19,
                    blur: 0,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  children: [
                    Glass(
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(c, 'Signalfarbe', 'Highlight color'),
                              style: Theme.of(c).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            choices(_colors),
                            const SizedBox(height: 12),
                            Text(
                              tr(c, 'Neonfarben', 'Neon colors'),
                              style: Theme.of(c).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            choices(_neon),
                            const SizedBox(height: 12),
                            palette37(
                              tr(c, 'Individuelle Farbe', 'Custom color'),
                              current,
                              select,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
