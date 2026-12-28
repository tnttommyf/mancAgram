part of 'designs.dart';

const designThemes = [
  'Classic Edition',
  'Full Cover Edition',
  'Blur Edition',
];

const _styleDescriptions = [
  'Kompakte Motive lassen viel ruhige Fläche für Nachrichten.',
  'Eine detailreiche Motivwelt füllt den gesamten Hintergrund.',
  'Scharfe Motive oben und unten mit stark weichgezeichneter Mitte.',
];

String? specialStyle(String id, Object? synced, Object? local) {
  if (designThemes.contains(synced)) return synced as String;
  if (designThemes.contains(local)) return local as String;
  return null;
}

Widget specialStylePicker(String? selected, ValueChanged<String>? change) =>
    DropdownButton<String>(
      value: selected,
      isExpanded: true,
      itemHeight: null,
      hint: const Text('Designstil auswählen'),
      items: [
        for (var i = 0; i < designThemes.length; i++)
          DropdownMenuItem(
            value: designThemes[i],
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Designstil ${i + 1} – ${designThemes[i]}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(_styleDescriptions[i], style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ),
      ],
      onChanged: change == null ? null : (v) {
        if (v != null) change(v);
      },
    );

typedef SpecialEntry = ({String id, String name, int published, String? category});
List<SpecialEntry> specialEntries(List<Json> rows, List<Skin> skins) => [
  for (final r in rows)
    (
      id: r['id'] as String,
      category: designThemes.contains(r['category']) ? r['category'] as String : null,
      name: r['name'] as String,
      published: (r['published'] as int?) ?? 0,
    ),
  for (final s in skins)
    (
      id: 'builtin-${s.art}',
      name: s.key,
      published: 0,
      category: designThemes.contains(catalog.bundled[s.art]?['category'])
          ? catalog.bundled[s.art]['category'] as String
          : null,
    ),
];

class SpecialGrid extends StatefulWidget {
  final Preferences preferences;
  final List<SpecialEntry> entries;
  final IndexedWidgetBuilder builder;
  const SpecialGrid(this.preferences, this.entries, this.builder, {super.key});
  @override
  State<SpecialGrid> createState() => _SpecialGrid();
}

class _SpecialGrid extends State<SpecialGrid> {
  static const modes = [
    'Alle Designs',
    'Zuletzt hinzugefügt',
    'Meine Favoriten',
    'Designstile',
  ];
  String mode = modes.first, category = designThemes.first;
  @override
  Widget build(BuildContext context) {
    final p = widget.preferences, entries = widget.entries;
    final favorites = List<String>.from(p.options['specialFavorites'] ?? []);
    final indices = [for (int i = 0; i < entries.length; i++) i];
    if (mode == modes[1]) {
      indices.sort((a, b) {
        final d = entries[b].published.compareTo(entries[a].published);
        return d != 0
            ? d
            : entries[a].published == 0
            ? b.compareTo(a)
            : a.compareTo(b);
      });
    } else if (mode == modes[2]) {
      indices.removeWhere((i) => !favorites.contains(entries[i].id));
    } else if (mode == modes[3]) {
      indices.removeWhere(
        (i) =>
            specialStyle(entries[i].id, entries[i].category,
                p.options['specialCategory/${entries[i].id}']) !=
            category,
      );
    }
    Widget select(
      List<String> labels,
      String selected,
      ValueChanged<String> change,
    ) => DropdownButton<String>(
      isExpanded: true,
      value: selected,
      items: [
        for (final name in labels)
          DropdownMenuItem(value: name, child: Text(name)),
      ],
      onChanged: (v) {
        if (v != null) setState(() => change(v));
      },
    );
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              children: [
                select(modes, mode, (v) => mode = v),
                if (mode == modes[3])
                  specialStylePicker(category, (v) => setState(() => category = v)),
              ],
            ),
          ),
        ),
        gallerySliver(indices.length, (c, j) {
          final i = indices[j], id = entries[i].id;
          final active = favorites.contains(id);
          return Stack(
            key: ValueKey(id),
            fit: StackFit.expand,
            children: [
              widget.builder(c, i),
              Positioned(
                top: 0,
                left: 0,
                child: IconButton(
                  tooltip: active
                      ? 'Aus Favoriten entfernen'
                      : 'Zu Favoriten hinzufügen',
                  icon: CircleAvatar(
                    radius: 13,
                    child: Icon(
                      active ? Icons.star : Icons.star_border,
                      size: 19,
                    ),
                  ),
                  onPressed: () => setState(() {
                    if (!favorites.remove(id)) favorites.add(id);
                    p.set('specialFavorites', favorites);
                  }),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}
