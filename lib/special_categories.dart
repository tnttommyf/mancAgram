part of 'designs.dart';

const designThemes = [
  'Luxury & Elegance',
  '3D Glass & Chrome',
  'Rainbow & Neon',
  'Boxing World',
  'Football World',
  'Motorsport',
  'Cute & Kawaii',
  '3D Animation World',
  'Nature & Animals',
  'Ocean World',
  'Fantasy & Magic',
  'Space & Galaxy',
  'Dark & Horror',
  'Love & Romance',
  'Movies & Cinema',
  'Seasons & Holidays',
  'Abstract & Surreal',
];

String suggestedTheme(String name) {
  final n = name.toLowerCase();
  for (final rule in const {
    3: 'boxing|boxen|muhammad ali|tnt fury|fight night|holo punch|knockout',
    4: 'football|fußball|manchester|soccer|real madrid|bayern|bvb',
    5: 'motorsport|muscle car|formel|moto.?gp|racing',
    14: 'cinema|hollywood|movie|kino|strainger things|lighthouse edition',
    15: 'christmas|halloween|new year|easter|spring|summer|autumn|winter|weihnacht|ostern|herbst',
    11: 'space|galaxy|planet|galaxie|weltraum|universe',
    9: 'ocean|warnemünde|meer|dolphin|pirate|unterwasser|octopus|atlantis|axolotl',
    2: 'rainbow|neon|regenbogen|prism|holographic',
    1: 'glass|chrome|glas|bubble',
    13: 'love|romance|romantic|herz|heart',
    12: 'gothic|horror|dark|forbidden|black rose|nightmare|creepy|demon|twisted toys|spooky|skeleton',
    7: '3d|animation|ghost friends|cartoon|dinosaur|cloud party|monster|bloopers|antenna buddies|cyber fluffies|electric hairball',
    10: 'magic|mystic|fantasy|fairy|unicorn|emerald explorer|egyptian|kingdom|witch|gods|medusa|aphrodite|zeus|leprechaun|steampunk city|worlds between|door to infinit',
    6: 'cute|kawaii|candy|teddy|sweet|donut|piggy|strawberry|penguin|lazy days|funny|panda|chocolate|squishy|knitted|fluffy|bunnies|cuddles|rabbits|babies|oddballs',
    0: 'luxury|elegan|gold|royal|diamant|luxus|diamond|velvet',
    8: 'flower|butterfly|wolf|tiger|rose|cherry|jungle|bushcraft|safari|northern lights|bee|frog|leopard|alpine|wood|nature|tier|wald|elefant|forest|animal|fox|cow|thunderstorm|irland|schottland|finnland|ice world',
  }.entries) {
    if (RegExp(rule.value).hasMatch(n)) return designThemes[rule.key];
  }
  return designThemes.last;
}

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
    'Designkategorien',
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
            (entries[i].category ??
                p.options['specialCategory/${entries[i].id}'] ??
                suggestedTheme(entries[i].name)) !=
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
                  select(designThemes, category, (v) => category = v),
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
