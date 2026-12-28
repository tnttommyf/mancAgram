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
  final index = _approvedStyles[id];
  return index == null ? null : designThemes[index];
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

// Reviewed catalog, keyed by stable design IDs rather than titles or list order.
const _approvedStyles = <String, int>{
  'builtin-01': 2,
  'builtin-02': 2,
  'builtin-03': 2,
  'builtin-04': 2,
  'builtin-06': 2,
  'builtin-07': 2,
  'builtin-08': 2,
  'builtin-09': 2,
  'builtin-10': 2,
  'builtin-f01': 2,
  'builtin-f02': 2,
  'builtin-f03': 2,
  'builtin-f04': 2,
  'builtin-f05': 2,
  'builtin-f06': 2,
  'builtin-f07': 2,
  'builtin-f08': 2,
  'builtin-f09': 2,
  'builtin-f10': 2,
  'builtin-f12': 1,
  'builtin-f17': 1,
  'builtin-f18': 1,
  'builtin-f19': 1,
  'builtin-f20': 1,
  'builtin-f21': 1,
  'builtin-f22': 1,
  'builtin-f23': 1,
  'builtin-f24': 1,
  'builtin-f25': 1,
  'builtin-f26': 1,
  'builtin-f27': 1,
  'builtin-f28': 1,
  'builtin-f29': 1,
  'builtin-f30': 1,
  'builtin-f31': 1,
  'builtin-f32': 0,
  'builtin-f33': 0,
  'builtin-f34': 0,
  'builtin-f35': 0,
  'builtin-f36': 0,
  'builtin-f37': 0,
  'builtin-f38': 1,
  'builtin-f39': 0,
  'builtin-f40': 0,
  'builtin-f41': 0,
  'builtin-f42': 0,
  'builtin-f43': 1,
  'builtin-f44': 1,
  'builtin-f45': 1,
  'builtin-f46': 0,
  'builtin-f47': 0,
  'builtin-f48': 0,
  'builtin-f49': 0,
  'builtin-f50': 0,
  'builtin-f51': 0,
  'builtin-f52': 0,
  'builtin-f53': 0,
  'builtin-f54': 0,
  'builtin-f55': 0,
  'builtin-f56': 0,
  'builtin-f57': 0,
  'builtin-f58': 0,
  'builtin-f59': 0,
  'builtin-f60': 0,
  'builtin-f61': 0,
  'builtin-f62': 0,
  'builtin-f63': 0,
  'builtin-f64': 0,
  'builtin-f65': 0,
  'builtin-f66': 0,
  'builtin-f67': 0,
  'builtin-f68': 0,
  'builtin-f69': 0,
  'builtin-f70': 0,
  'builtin-f71': 0,
  'builtin-f72': 0,
  'builtin-f73': 0,
  'builtin-f74': 0,
  'builtin-f75': 0,
  'builtin-f76': 0,
  'builtin-f77': 0,
  'builtin-f78': 0,
  'builtin-f79': 0,
  'builtin-f80': 0,
  'builtin-f81': 0,
  'builtin-f82': 0,
  'builtin-f83': 0,
  'builtin-f84': 0,
  'builtin-f85': 0,
  'builtin-f86': 0,
  'builtin-f87': 0,
  'builtin-f88': 0,
  'builtin-f89': 0,
  '1b60fff00d3b5843396740c9b35476df': 2,
  '7c0c39d908c92946a477ca1b7801d5cf': 2,
  '8ea277a5e8a61c92464427309e6acddb': 2,
  '159ba150399d598b05cad8ca9a763330': 2,
  '378d58b6b36f34730c8410d5e3cfe17f': 2,
  '8f50572fe0e023206f07e06f36d532bf': 2,
  '428644b82b67237df150bb7776835329': 2,
  '0158a5d67599efc268c305e4a8c12514': 2,
  '0ce3561ed410ba6d42efe0e9588c96f9': 0,
  'f22fee608b1e986c051a91242fbe1c09': 0,
  'd0ea03cd3e6119f723429e41e12e0454': 0,
  'e7225f6005e9c75196251f7dc57bbe35': 0,
  '2902ff8a808ba9d78c13a10d2d58e9d9': 0,
  'b88e981306a975908c66e7f7b258daca': 0,
  '24e318fa38e3e5020e544a0f382a5d56': 0,
  '636b8faf8f453621012bf68fa70ba7c8': 0,
  'cfcd9c488677e9d6b4ff2997a50d3ef1': 0,
  '25508cbaffd201e8f3df51be98343535': 0,
  'e0070ed7a97ec73099fa7c0b8a8f2611': 0,
  '02345bb771fcc24be87c92c184bcc5a7': 0,
  '74d7d64ae35c017f4a8451c62e15a189': 0,
  'e0cabd92f1fd5a303d7822b5ecda1f83': 0,
  '830d15440940b929ec6ff4560902c974': 0,
  'f37d3c947b51f5b3e6a6f10beffc3204': 0,
  '8da59f97319418e2c5ed5762357d1d09': 0,
  '6712c3ee2b3ee90564994ab4bbc64728': 0,
  'afd164cd2ad2bcff1eb6b45435d78772': 0,
  'f4919c4ad741580423ccfbcdac2880a5': 0,
  'a6fccc25a930a3050421924a32a9ab22': 0,
  'c2b156a11c2d49f08b21b129554d906c': 0,
  'b303247940f1d275385ff6f9ff7cb8aa': 0,
  'dd1c3877db017777ee1ddc7f51ddf3cd': 0,
  '3b8ec19ac86ef52fb9a7e73ad739169e': 0,
  '711ec8a7fadde331aa967d8492ce4d25': 0,
  '23057acca43ca4fb585f04d94a9543fb': 0,
  'c32bf3c7c5cd94f6e6bb34ef2a4ebee8': 0,
  'd73baa3fc0899b388cf04b6ae773c2db': 0,
  '5e90ea604c2bc014706964fbf5d8ea9e': 0,
  '52747c92d2dbf7c165dd5f14999e7738': 0,
  '0a6dcdbad1eb9dd5b1c80758140b8d33': 0,
  '532c44ed96b7c1221d5ac3effdef3b8f': 0,
  'f7edd62684ad6ec52e484da560552a41': 0,
  '49fca02046e30f9650b4c43181be47dc': 0,
  '4ddbaa8f8092b505d44aa1cc3edf2343': 0,
  '4aa364d3861f00c0dccf3fcd3b5cc548': 0,
  'e3cfd94dc2cae2700eac5a02b2086f32': 0,
  '24b37b0b9785b2c4726cfde752ae8231': 0,
  'bc1e4cdfbab83943c008cbdff759b7ab': 0,
  '507decac93a27ecaf0e24914d7c52bdc': 0,
  '42236697ab97c61b0b377cd6a445aa3e': 0,
  'e634c7cb1e571fa07b7ff4f58a9b05e8': 0,
  'd6d660e4e0c7cbcfbad131007842a186': 0,
  'd62015474005995eb15140144fb3ef3a': 0,
  '7ec296f33a0fccd6fb86d22e59ecf748': 0,
  '7456dcb05a47df15cbd76ae2848e9d9f': 0,
  'a2089400e5f741b3c1944db965a420b8': 0,
  'ff9d7cc11987554aaad1478fedca558d': 0,
  '2b8288afab20b70f6b7acf8f72951ebc': 0,
  '920eb51c261f4c831c91017fe6dff6fa': 0,
  '6456ef59632f909490f45fb115932077': 0,
  '96e30012e6808da40ad27084f7f9b85d': 0,
  '9eafb924f9aee58dc1a0d61428e8f949': 0,
  'ed9061677d173d180475ca7f760f3dff': 0,
  'c5d1d14b6f09e392a8055369a76f2f80': 0,
  '477cb607770d8b28921171092c5cca77': 0,
  'f792370086137e019564a48c5a28c555': 0,
  'd4928fdf3b31ea7527be8c69e6460eb0': 0,
  '7cda7c96c581b05486adcb045359d665': 0,
  '062aea08942ddd787d5e95bac9fd52ba': 0,
  '9083361fe551fbd064cd1fa07e9a2eec': 0,
  'bc71512f8aa92172a5603313cf762dce': 0,
  'a4c43ad1ae2dd1c11a9657720c644270': 0,
  '25b535d7dbeab33dc0d09041ed0223b9': 0,
  '4a2f8d06228f453c04a10743ec92b6a2': 0,
  '89762694a1a59b8b9e4b25ecf973525e': 0,
  '15e70a3f2db7453e43e26813a623606e': 0,
  '1461f3391a5d5cc25a2622b5cf483205': 0,
  '882c25c349259514657c688f61cd379c': 0,
  '56dd393e4d280a45dd08f694d7c0d2ff': 0,
  '9208352b492fb39df963f6011aa50de5': 0,
  'a047cb2563c63e7f3ccc00edcaf3dba5': 0,
  '302e953c764dcb8810bcfbd52aafe16c': 0,
  '5e876cd0b07776481d23995580107bc9': 0,
  '7697cde3b2344e0730eb84676a086e77': 0,
  '4be2fc2252e45d4581efe709bdd349ee': 0,
  'e607f1190414530441b2cab267d08e76': 0,
  '9d13c59d7cfbfc3559cacc7b0769179b': 0,
  'aebb41d3692b36c1ebdda426d8359475': 0,
  'ec7b4d38df5fbd66d0b58b47d39b7423': 0,
  '4eda616e591dc0f1e225c236de6c1309': 0,
  '9c0e9584aa77578af3c4c21b1a095943': 0,
  'e122f6adc0b433a59359b691a8656310': 0,
  '384a86e6fa65f23cbb2f3967f65848a2': 0,
  '10d9d6f418407c7fecaa38730d5ba5ae': 0,
  '2083c5282d71765f3149bebe3720cf21': 0,
  'f696a427bb83b4fac8815a259ae2c60f': 0,
  'b89ce56d6a4f3be79cb26112a00160c0': 0,
  '4b9edfe2fb7350efb02accee5aca3bcb': 0,
  '5e89263265eb12410090195e1e71e0a7': 0,
  '5489132e0fe9e10d0ea22880963eade9': 0,
  'f019e79af12b70fe02d660721b12a469': 0,
  'cb695b64dbef54fa7ccd29e629f7355c': 0,
  '22cbeda322f7bc0b12d0a2ccf42c8ccc': 0,
  '9b88144b368b12192e4f5621b13fdfee': 0,
  'b17ca68aff3eeb740ab57459a58e02b9': 0,
  '2ffd7ed99e7ed05191130a19937337ac': 0,
  'e660586b82e024091b351b9f8a2136c7': 0,
  '27d46127cf6f4a349f79e4e3d65eba3b': 0,
  '75b96bc71e9630b6f92196e670ff9263': 0,
  '99f6300a3e318d30f54b006cacc8a9af': 0,
  'c10d1acf1b3eb0a112ade745fdea9c11': 0,
  'a6f3bdd15ef59e14beb966b0b634021e': 0,
  'bc3de579bc4618c61e6f92498bb73b73': 0,
  'd1d10698f8d3889962c97a9f57eb0d52': 0,
  '0cd6c13e16a8b9e78e718494d955fe16': 0,
  '126cd6a41f8eebfa3167ba1f5fe0e985': 0,
  'a5852fc8561b968c2cb84cb3dfa1168d': 0,
  '60d2c3e4c15704b2f51d27a3d607a6c9': 0,
  '05be7600f2ba585f59b4e652c4cc2e15': 0,
  'bea13cf56ec17465c41135307874dc54': 0,
  '6aebc6bd2c72fdc375ba9554178482a1': 0,
};
