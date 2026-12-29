import 'message_contour.dart';
import 'motif.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'profile_share.dart' show endpoint;
import 'telegram.dart';
import 'skins.dart';
import 'preferences.dart';

const categories = {
  'standard': 'Standard Designs',
  'special': 'Special Designs',
  'paper': 'Chat-Hintergründe',
  'bubble': 'Sprechblasen',
};
const effectKinds = {'orb': '3D-Seifenblasen', 'animation': 'Animationen'};

ImageProvider? installedEffect(Object? key, String kind) {
  if (key is! String || catalog.root == null || catalog.saved[key]?['kind'] != kind) return null;
  return FileImage(catalog.file(key));
}

const tones = {
  'background': 'Hintergrund',
  'gradient': 'Verlauf',
  'surface': 'Glasflächen',
  'button': 'Buttons',
  'border': 'Umrandungen',
  'metal': 'Metallic-Linien',
  'icon': 'Symbole',
  'font': 'Schrift',
  'incoming': 'Eingehend',
  'incomingEnd': 'Verlauf eingehend',
  'outgoing': 'Ausgehend',
  'outgoingEnd': 'Verlauf ausgehend',
};
Color toneOf(Json style, String key) => Color(0xff000000 | (style[key] as int));
String catalogKey(Json item) => 'collection-${item['id']}-${item['rev']}';
bool validItem(Json x) {
  for (final k in ['id', 'rev']) {
    if (x[k] is! String || !RegExp(r'^[a-f0-9]{32}$').hasMatch(x[k])) {
      return false;
    }
  }
  if (x['kind']=='contour') {
    return x['name'] is String && x['name'].trim().isNotEmpty && x['name'].length<=64 &&
      x['style']==null && MessageContour.valid(x['contour']);
  }
  if (effectKinds.containsKey(x['kind'])) {
    return x['name'] is String && x['name'].trim().isNotEmpty &&
        x['name'].length <= 64 && x['style'] == null &&
        (x['category'] == null || (x['category'] is String && x['category'].length <= 64));
  }
  if (!categories.containsKey(x['kind']) ||
      x['name'] is! String ||
      x['name'].length > 64) {
    return false;
  }
  final v = x['style'];
  if (x['kind'] == 'paper') return v == null;
  if (v is! Json) return false;
  for (final k in tones.keys) {
    if (v[k] is! int || v[k] < 0 || v[k] > 0xffffff) return false;
  }
  return v['radius'] is int &&
      v['radius'] >= 0 &&
      v['radius'] <= 36 &&
      v['transparency'] is int &&
      v['transparency'] >= 0 &&
      v['transparency'] <= 100 &&
      ['round', 'tail', 'square'].contains(v['shape']) &&
      ['automatic', 'rim', 'shadow', 'glass'].every((k) => v[k] is bool);
}

Json bundledEntry(Skin skin, Json meta) {
  final palette = <String, dynamic>{
    for (final name in tones.keys)
      name:
          (switch (name) {
            'background' || 'gradient' => skin.background,
            'surface' || 'incoming' || 'incomingEnd' => skin.surface,
            'border' || 'metal' => skin.border,
            'font' => skin.muted,
            _ => skin.accent,
          }) &
          0xffffff,
    'radius': 16,
    'shape': 'round',
    'transparency': 8,
    'glass': true,
    'automatic': false,
    'rim': true,
    'shadow': true,
  };
  return {
    'id': 'builtin-${skin.art}',
    'art': skin.art,
    'name': skin.name,
    'rev': '',
    'kind': 'special',
    'state': 'live',
    'bytes': 0,
    'style': palette,
    ...meta,
  };
}

class _BundledStyle extends Skin {
  final Skin original;
  final Json style;
  _BundledStyle(this.original, this.style)
    : super(
        original.name,
        toneOf(style, 'background').toARGB32(),
        toneOf(style, 'surface').toARGB32(),
        toneOf(style, 'button').toARGB32(),
        toneOf(style, 'border').toARGB32(),
        toneOf(style, 'font').toARGB32(),
        original.art,
      );
  @override
  Json get preset => style;
}

class PublishedSkin extends Skin {
  final String ref;
  final Json values;
  final File? file;
  PublishedSkin(String name, this.ref, this.values, this.file)
    : super(
        name,
        toneOf(values, 'background').toARGB32(),
        toneOf(values, 'surface').toARGB32(),
        toneOf(values, 'button').toARGB32(),
        toneOf(values, 'border').toARGB32(),
        toneOf(values, 'font').toARGB32(),
        file == null ? null : ref,
      );
  @override
  String get key => ref;
  @override
  bool get portrait => file != null;
  @override
  bool get pale => Color(background).computeLuminance() > .5;
  @override
  bool get cover20 => file != null;
  @override
  double get headerRatio => .44;
  @override
  Json get preset => values;
}

// Selection keys include the revision. Catalog refresh never mutates a user's
// chosen copy, even when the owner edits, moves or withdraws its source.
final catalog = DesignCatalog();

class DesignCatalog extends ChangeNotifier {
  Directory? root;
  final skins = <String, PublishedSkin>{};
  final saved = <String, Json>{};
  List<Json> items = [];
  Json bundled = {};
  final _overrides = <String, Skin>{};
  Skin resolve(Skin skin) => _overrides[skin.key] ?? skin;
  void _loadBundled(Json data) {
    bundled = data;
    _overrides.clear();
    for (final original in specialSkins.where((skin) => !skin.local)) {
      final meta = bundled[original.art];
      if (meta is! Json || meta['state'] != 'live' || meta['style'] is! Json) {
        continue;
      }
      final initial = bundledEntry(original, {})['style'] as Json;
      final style = meta['style'] as Json;
      if (initial.keys.any((k) => initial[k] != style[k]) &&
          validItem({...meta, 'id': '0' * 32})) {
        _overrides[original.key] = _BundledStyle(original, style);
      }
    }
  }

  bool offered(Skin skin) =>
      bundled[skin.art] == null || bundled[skin.art]['state'] == 'live';
  String label(Skin skin) =>
      offered(skin) ? (bundled[skin.art]?['name'] ?? skin.name) : skin.name;
  String? bundledLabel(String? key) {
    final skin = specialSkins.where((s) => s.key == key).firstOrNull;
    return skin == null ? null : label(skin);
  }

  Iterable<Skin> get available =>
      specialSkins.where((skin) => !skin.local && offered(skin));
  Timer? _timer;
  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (_timer != null || root == null) return;
    unawaited(refresh());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused) {
        unawaited(refresh());
      }
    });
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<Json> live(String kind) =>
      items.where((x) => x['kind'] == kind && x['state'] == 'live').toList();
  Future<void> afterPublish() async {
    await pending;
    await refresh();
  }

  Future<void>? pending;
  final work = <String, Future<File>>{};
  File file(String key) => File('${root!.path}/$key.jpg');
  Future<void> start([Directory? folder]) async {
    try {
      root =
          folder ??
          Directory(
            '${(await getApplicationSupportDirectory()).path}/collection28',
          );
      await root!.create(recursive: true);
      await for (final f in root!.list()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        try {
          final data = jsonDecode(await f.readAsString());
          if (data is List) {
            items = data.whereType<Json>().where(validItem).toList();
          } else if (data is Json &&
              data['bundled'] is Json &&
              f.path.endsWith('/index.json')) {
            _loadBundled(data['bundled']);
            items = (data['items'] as List)
                .whereType<Json>()
                .where(validItem)
                .toList();
          } else if (data is Json && validItem(data)) {
            if (data['kind'] == 'special') {
              await sampleUpload(catalogKey(data), file(catalogKey(data)));
            }
            register(data);
          }
        } catch (_) {}
      }
      notifyListeners();
    } catch (_) {}
  }

  void register(Json row) {
    final key = catalogKey(row);
    final image = row['kind'] == 'special' || row['kind'] == 'paper' || effectKinds.containsKey(row['kind']);
    if (image && !file(key).existsSync()) return;
    saved[key] = row;
    if (['standard', 'special'].contains(row['kind'])) {
      skins[key] = PublishedSkin(
        row['name'],
        key,
        row['style'],
        image ? file(key) : null,
      );
    }
  }

  Future<void> write(String key, Object data) async {
    final path = '${root!.path}/$key.json';
    await (await File(
      '$path.tmp',
    ).writeAsString(jsonEncode(data), flush: true)).rename(path);
  }

  Future<Uint8List> read(String suffix, int limit) async {
    final uri = Uri.parse('$endpoint/v1/catalog$suffix');
    if (uri.scheme != 'https' || uri.origin != endpoint) {
      throw StateError('origin');
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      final res = await request.close().timeout(const Duration(seconds: 16));
      if (res.statusCode != 200) throw StateError('catalog');
      final out = BytesBuilder(copy: false);
      await for (final b in res.timeout(const Duration(seconds: 12))) {
        if (out.length + b.length > limit) throw StateError('size');
        out.add(b);
      }
      return out.takeBytes();
    } finally {
      client.close(force: true);
    }
  }

  Future<void> refresh() =>
      pending ??= _refresh().whenComplete(() => pending = null);
  Future<void> _refresh() async {
    if (root == null) return;
    try {
      final payload = jsonDecode(utf8.decode(await read('', 2000000))) as Json;
      final rows = payload['items'] as List;
      final originals = payload['bundled'] as Json? ?? bundled;
      final index = <String, Json>{};
      for (final x in rows.whereType<Json>()) {
        if (validItem(x) && x['state'] == 'live') index[x['id']] = x;
      }
      final next = index.values.toList();
      if (jsonEncode(next) == jsonEncode(items) &&
          jsonEncode(originals) == jsonEncode(bundled)) {
        return;
      }
      _loadBundled(originals);
      items = next;
      for (final row in items) {
        if (saved.containsKey(catalogKey(row))) register(row);
      }
      try {
        await write('index', {'items': items, 'bundled': bundled});
      } on FileSystemException {
        /* use live data */
      }
      notifyListeners();
    } catch (_) {
      /* Keep last usable catalog offline. */
    }
  }

  Future<File> image(Json row, {bool thumb = false}) {
    final key = catalogKey(row) + (thumb ? '-thumb' : '');
    return work[key] ??= _image(row, key, thumb).whenComplete(() {
      work.remove(key);
    });
  }

  Future<File> _image(Json row, String key, bool thumb) async {
    if (!validItem(row)) throw StateError('format');
    final dest = file(key);
    if (await dest.exists()) return dest;
    final bytes = await read(
      '/${row['id']}/${row['rev']}/${thumb ? 'thumb' : 'full'}',
      thumb ? 400000 : 12000000,
    );
    if (effectKinds.containsKey(row['kind'])) {
      if (bytes.length < 12 || String.fromCharCodes(bytes.take(4)) != 'RIFF' ||
          String.fromCharCodes(bytes.sublist(8,12)) != 'WEBP') {
        throw StateError('webp');
      }
    } else if (bytes.length < 4 || bytes.first != 255 || bytes[1] != 216) {
      throw StateError('jpeg');
    }
    return (await File(
      '${dest.path}.tmp',
    ).writeAsBytes(bytes, flush: true)).rename(dest.path);
  }

  Future<void> install(Json row) async {
    if (!validItem(row)) throw StateError('format');
    final key = catalogKey(row);
    if (saved.containsKey(key)) return;
    if (['paper', 'special', ...effectKinds.keys].contains(row['kind'])) await image(row);
    if (row['kind'] == 'special') await sampleUpload(key, file(key));
    if (!saved.containsKey(key)) {
      register(row);
      await write(key, row);
      notifyListeners();
    }
  }
}

void chooseStyle(Preferences p, Json row) {
  final key = catalogKey(row);
  if (row['kind'] == 'paper') {
    p.set('wallpaper', key);
    return;
  }
  if (row['kind'] == 'bubble') {
    final v = row['style'];
    p.options['catalogBubble'] = {...v, 'key': key};
    p.options['edge'] = v['rim'];
    p.options['bubble'] = row['name'];
    for (final own in [true, false]) {
      final k = own ? 'sent' : 'received';
      p.options['${k}Opacity'] = 1 - v['transparency'] / 100;
      if (v['automatic']) {
        p.options.remove(k);
      } else {
        p.options[k] = toneOf(v, own ? 'outgoing' : 'incoming').toARGB32();
      }
    }
    p.changed();
    return;
  }
  p.selectSkin(catalog.skins[key]!);
}

class CatalogTiles extends StatelessWidget {
  final String kind;
  final Preferences p;
  final void Function(Json)? pick;
  final void Function(Json)? hold;
  const CatalogTiles(this.kind, this.p, {this.pick, this.hold, super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: catalog,
    builder: (c, _) {
      final entries = catalog.live(kind);
      if (entries.isEmpty) return const SizedBox.shrink();
      return SizedBox(
        height: 150,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (c, i) {
            final x = entries[i], key = catalogKey(x);
            final selected = kind == 'paper'
                ? p.options['wallpaper'] == key
                : kind == 'bubble'
                ? (p.options['catalogBubble']?['key'] == key)
                : p.options['skin'] == key;
            Future<void> run(bool long) async {
              try {
                await catalog.install(x);
                if (!context.mounted) return;
                if (long) {
                  hold?.call(x);
                } else if (pick != null) {
                  pick!(x);
                } else {
                  chooseStyle(p, x);
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Download fehlgeschlagen. Bitte erneut versuchen.',
                      ),
                    ),
                  );
                }
              }
            }

            return SizedBox(
              width: 132,
              child: InkWell(
                onTap: () => run(false),
                onLongPress: hold == null ? null : () => run(true),
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (kind == 'special' || kind == 'paper')
                              FutureBuilder<File>(
                                future: catalog.image(x, thumb: true),
                                builder: (_, s) => s.hasData
                                    ? Image.file(
                                        s.requireData,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, _, _) =>
                                            const Icon(Icons.broken_image),
                                      )
                                    : Icon(
                                        s.hasError
                                            ? Icons.cloud_off
                                            : Icons.image,
                                      ),
                              )
                            else
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      toneOf(
                                        x['style'],
                                        kind == 'bubble'
                                            ? 'incoming'
                                            : 'background',
                                      ),
                                      toneOf(
                                        x['style'],
                                        kind == 'bubble'
                                            ? 'outgoing'
                                            : 'gradient',
                                      ),
                                    ],
                                  ),
                                ),
                                child: Icon(
                                  kind == 'bubble'
                                      ? Icons.forum
                                      : Icons.palette,
                                  color: toneOf(x['style'], 'icon'),
                                ),
                              ),
                            if (selected || !catalog.saved.containsKey(key))
                              Align(
                                alignment: Alignment.topRight,
                                child: Chip(
                                  label: Text(selected ? '✓' : 'Neu'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      x['name'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    },
  );
}
