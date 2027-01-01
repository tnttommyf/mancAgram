part of 'designs.dart';

const galleryGrid = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 3,
  mainAxisSpacing: 8,
  crossAxisSpacing: 8,
  childAspectRatio: .52,
);

/// A single lazy grid for local artwork and versioned catalogue entries.
Widget gallerySliver(int count, IndexedWidgetBuilder item) => SliverPadding(
  padding: const EdgeInsets.all(10),
  sliver: SliverGrid.builder(
    gridDelegate: galleryGrid,
    itemCount: count,
    itemBuilder: item,
  ),
);

class GalleryTile extends StatelessWidget {
  final String name;
  final bool selected, marking, locked;
  final Widget Function(bool large) art;
  final VoidCallback apply;
  final VoidCallback? hold;
  final Widget? actions;
  const GalleryTile(
    this.name,
    this.selected,
    this.art,
    this.apply, {
    this.hold,
    this.actions,
    this.marking = false,
    this.locked = false,
    super.key,
  });
  Future<void> open(BuildContext c, VoidCallback action) async {
    if (marking || locked) {
      action();
      return;
    }
    final accept = await Navigator.push<bool>(
      c,
      MaterialPageRoute(
        builder: (d) => Scaffold(
          appBar: AppBar(title: Text(name)),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: SizedBox.expand(child: art(true)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Glass(
                    TextButton(
                      key: const ValueKey('gallery.apply'),
                      onPressed: () => Navigator.pop(d, true),
                      child: Text(tr(d, 'Design übernehmen', 'Apply design')),
                    ),
                    metal: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (accept == true && c.mounted) action();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Glass(
      InkWell(
        onTap: () => open(context, apply),
        onLongPress: hold == null ? null : () => open(context, hold!),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    art(false),
                    if (selected)
                      const Align(
                        alignment: Alignment.topRight,
                        child: CircleAvatar(
                          radius: 11,
                          child: Icon(Icons.check, size: 16),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 29,
                child: Center(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      height: 1.15,
                    ),
                  ),
                ),
              ),
              ?actions,
            ],
          ),
        ),
      ),
      metal: true,
      radius: 14,
      blur: 0,
    ),
  );
}

Widget gallerySkin(Skin skin, Preferences p, bool large) {
  if (skin.local) return const Center(child: Icon(Icons.lock));
  return ColoredBox(
    color: Color(skin.background),
    child: skin.art == null && skin is! PublishedSkin
        ? CoverSample(skin, p)
        : SceneArt(skin, p, preview: true, galleryWidth: large ? 1200 : 280),
  );
}

class GalleryRemote extends StatefulWidget {
  final Json row;
  final bool large;
  GalleryRemote(this.row, this.large)
    : super(key: ValueKey((catalogKey(row), large)));
  @override
  State<GalleryRemote> createState() => _GalleryRemote();
}

class _GalleryRemote extends State<GalleryRemote> {
  late final image = catalog.image(widget.row, thumb: !widget.large);
  @override
  Widget build(BuildContext c) => FutureBuilder<File>(
    future: image,
    builder: (_, s) => s.hasData
        ? Image.file(
            s.requireData,
            fit: BoxFit.contain,
            cacheWidth: widget.large ? 1200 : 280,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
          )
        : Icon(s.hasError ? Icons.cloud_off : Icons.image),
  );
}

Widget coverGrid(
  Preferences p,
  String? selected,
  ValueChanged<Skin> pick, {
  ValueChanged<Skin>? hold,
  bool local = false,
  bool standards = false,
  Preferences? favorites,
  bool onlyFavorites = false,
}) {
  final rows = catalog.live('special');
  final skins = [
    if (standards) ...standardSkins,
    for (final s in specialSkins)
      if ((local || !s.local) && catalog.offered(s)) catalog.resolve(s),
  ];
  Widget tile(BuildContext c,int i) {
    if (i < rows.length) {
      final row = rows[i], key = catalogKey(row);
      Future<void> use(ValueChanged<Skin> callback) async {
        try {
          await catalog.install(row);
          if (!c.mounted ||
              !catalog.live('special').any((r) => catalogKey(r) == key)) {
            return;
          }
          callback(catalog.skins[key]!);
        } catch (_) {
          if (c.mounted) {
            ScaffoldMessenger.of(c).showSnackBar(
              const SnackBar(
                content: Text('Design konnte nicht geladen werden.'),
              ),
            );
          }
        }
      }

      return GalleryTile(
        row['name'],
        selected == key,
        (big) => GalleryRemote(row, big),
        () => use(pick),
        hold: hold == null ? null : () => use(hold),
        key: ValueKey(key),
      );
    }
    final skin = skins[i - rows.length];
    return GalleryTile(
      skin.local ? 'Lisa · ${tr(c, "lokal", "local")}' : catalog.label(skin),
      skin.key == selected && !skin.local,
      (big) => gallerySkin(skin, p, big),
      () {
        if (skin.local) {
          ScaffoldMessenger.of(c).showSnackBar(
            SnackBar(
              content: Text(
                tr(c, 'Privates Design gesperrt', 'Private design locked'),
              ),
            ),
          );
          return;
        }
        if (catalog.offered(skin)) pick(skin);
      },
      locked: skin.local,
      hold: skin.local || hold == null ? null : () => hold(skin),
      key: ValueKey(skin.key),
    );
  }
  return favorites==null?gallerySliver(rows.length+skins.length,tile):
      SpecialGrid(favorites,specialEntries(rows,skins),tile, onlyFavorites: onlyFavorites);
}
