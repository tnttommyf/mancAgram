import 'layers.dart' show SchemeEditor;
import 'glass_sheet.dart';
import 'catalog.dart';
import 'design_draft.dart';

import 'dart:ui' show ImageFilter;

import 'papers.dart';
import 'popover.dart';
import 'own.dart' show managed;
import 'group_design.dart' show assign;
import 'group.dart' show choose;
import 'home_button.dart';
import 'glass.dart';
import 'finish.dart';

import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'appearance.dart';
import 'main.dart' show ask, confirm;
import 'preferences.dart';
import 'skins.dart';
import 'telegram.dart';

// Persist relative names because iOS can move the app sandbox on update.
Directory? artRoot;
Future<void> initArt() async {
  artRoot = await getApplicationSupportDirectory();
}

File? localArt(Object? key) {
  if (key is! String ||
      artRoot == null ||
      !RegExp(r'^design-[0-5]-[0-9]+-[a-z]+\.jpg$').hasMatch(key)) {
    return null;
  }
  return File('${artRoot!.path}/$key');
}

Future<String> storeArt(Uint8List bytes, int slot, String part) async {
  await initArt();
  final key = 'design-$slot-${DateTime.now().microsecondsSinceEpoch}-$part.jpg';
  final file = localArt(key)!;
  if (Platform.isIOS) {
    await const MethodChannel('com.mancagram.app/local')
        .invokeMethod<void>('prepare', key);
  }
  await file.writeAsBytes(bytes, flush: true);
  return key;
}

Uint8List raster((Uint8List, double, double) args) {
  final (bytes, from, to) = args;
  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (info == null || info.width * info.height > 32000000) {
    throw const FormatException();
  }
  final decoded = decoder!.decodeFrame(0)!;
  final original = img.bakeOrientation(decoded);
  final cut = img.copyCrop(
    original,
    x: 0,
    y: (original.height * from).floor(),
    width: original.width,
    height: math.max(1, (original.height * (to - from)).floor()),
  );
  final factor = math.min(1.0, math.min(1440 / cut.width, 2200 / cut.height));
  final scaled = img.copyResize(
    cut,
    width: math.max(1, (cut.width * factor).round()),
    height: math.max(1, (cut.height * factor).round()),
  );
  final clean = img.Image(width: scaled.width, height: scaled.height);
  img.compositeImage(clean, scaled);
  return img.encodeJpg(clean, quality: 91);
}

Future<Uint8List?> chooseArt() async {
  final file = await openFile(
    acceptedTypeGroups: [
      const XTypeGroup(
        label: 'JPEG, PNG, WebP',
        extensions: ['jpg', 'jpeg', 'png', 'webp'],
        uniformTypeIdentifiers: [
          'public.jpeg',
          'public.png',
          'org.webmproject.webp',
        ],
        mimeTypes: ['image/jpeg', 'image/png', 'image/webp'],
      ),
    ],
  );
  if (file == null) {
    return null;
  }
  if (await file.length() > 24 * 1024 * 1024) {
    throw const FormatException();
  }
  return file.readAsBytes();
}

Future<void> importArt(
  BuildContext c,
  Preferences prefs,
  int slot,
  String key,
) async {
  if (key == 'lisa') {
    throw StateError('Private import locked');
  }
  try {
    final bytes = await chooseArt();
    if (bytes == null || !c.mounted) {
      return;
    }
    if (key == 'lisa') {
      final cuts = await showDialog<(double, double, double)>(
        context: c,
        builder: (_) => CutDialog(bytes),
      );
      if (cuts == null) {
        return;
      }
      final top = await compute(raster, (bytes, 0.0, cuts.$1));
      final base = await compute(raster, (bytes, cuts.$2, cuts.$3));
      final previous = [
        for (final k in ['privateTop', 'privateBase'])
          localArt(prefs.options[k]),
      ];
      final first = await storeArt(top, slot, 'top');
      final last = await storeArt(base, slot, 'base');
      prefs.options.addAll({
        'privateTop': first,
        'privateBase': last,
        'specialHeader': true,
      });
      prefs.selectSkin(specialSkins[4]);
      await prefs.pending;
      if (!prefs.failed) {
        for (final file in previous) {
          if (file != null && await file.exists()) {
            await FileImage(file).evict();
            await file.delete();
          }
        }
      }
    } else {
      prefs.set(
        key,
        await storeArt(await compute(raster, (bytes, 0.0, 1.0)), slot, 'image'),
      );
      if (key == 'banner') {
        prefs.set('specialHeader', false);
        await prefs.derive();
      }
    }
  } catch (_) {
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              c,
              'Bild konnte nicht lokal importiert werden. JPEG oder PNG verwenden.',
              'Unable to import locally. Use JPEG or PNG.',
            ),
          ),
        ),
      );
    }
  }
}

class CutDialog extends StatefulWidget {
  final Uint8List bytes;
  const CutDialog(this.bytes, {super.key});
  @override
  State<CutDialog> createState() => _Cut();
}

class _Cut extends State<CutDialog> {
  double top = .16;
  RangeValues base = const RangeValues(.65, .86);
  @override
  Widget build(BuildContext c) => GlassAlert(
    title: const Text('Lisa · 05_Lisa.jpg'),
    content: SizedBox(
      width: 330,
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(
            tr(
              c,
              'Nur die beiden hellen Bildbereiche werden lokal übernommen. Beispielchats und Navigation auslassen.',
              'Only the two bright areas are imported locally. Exclude chats and controls.',
            ),
          ),
          SizedBox(
            height: 285,
            child: Center(
              child: Stack(
                children: [
                  Image.memory(
                    widget.bytes,
                    cacheWidth: 520,
                    height: 285,
                    fit: BoxFit.fill,
                  ),
                  for (final range in [(top, base.start), (base.end, 1.0)])
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 285 * range.$1,
                      height: 285 * (range.$2 - range.$1),
                      child: const ColoredBox(color: Colors.black87),
                    ),
                ],
              ),
            ),
          ),
          Text(tr(c, 'Oberes Motiv', 'Header')),
          Slider(
            value: top,
            min: .05,
            max: .36,
            onChanged: (v) => setState(() => top = v),
          ),
          Text(tr(c, 'Unteres Motiv', 'Lower artwork')),
          RangeSlider(
            values: base,
            min: .4,
            max: 1,
            onChanged: (v) {
              if (v.end - v.start > .04) {
                setState(() => base = v);
              }
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(c),
        child: Text(tr(c, 'Abbrechen', 'Cancel')),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(c, (top, base.start, base.end)),
        child: Text(tr(c, 'Lokal importieren', 'Import locally')),
      ),
    ],
  );
}

const savedKeys = [
  'scheme',
  'skin',
  'banner',
  'listArt',
  'specialHeader',
  'auto',
  'derived',
  'accent',
  'list',
  'font',
  'mode',
];

extension Personal on Preferences {
  void restoreCrystal() {
    const visual = {
      ...savedKeys,
      'customDesign',
      'privateDefaultSkin',
      'groupDefaultSkin',
      'soft',
      'orbs',
      'displayScale',
      ...directionalFields,
      'effects37',
      'surfaceColor',
      'surfaceGloss',
      'surfaceRadius',
      'surfaceFrost',
      'symbolSize',
      'orbColor',
      'orbStrength',
      'orbGloss',
      'headTone',
      'profileBase38',
      'profileSurface38',
      'profileAccent38',
      'glassTransparency',
      'header',
      'sent',
      'received',
      'sentOpacity',
      'receivedOpacity',
      'rimEnabled',
      'rimWidth',
      'rimLight',
      'rimColor',
      'rimSecond',
      'rimMulti',
      'opacity',
      'edge',
      'blur',
      'bubble',
      'profilePalette',
      'size',
      'listArtShade',
      'listArtTint',
      'listArtStrength',
      'listArtBrightness',
      'room',
      'wallpaper',
      'wallpaperShade',
      'wallpaperTint',
      'wallpaperStrength',
      'wallpaperBrightness',
    };
    options.removeWhere(
      (k, v) =>
          k.startsWith('manualColors41-') ||
          visual.contains(k) ||
          k.startsWith('roomOverrides-') ||
          RegExp(r'^(private|group|channel|bot)Skin-').hasMatch(k),
    );
    options['skin'] = 'Manchester Luxury';
    changed();
  }

  List<Json> get savedDesigns =>
      (options['savedDesigns'] as List? ?? []).whereType<Json>().toList();
  void saveDesign(String name, {String? old}) {
    final data = <String, dynamic>{
      'name': name,
      for (final k in savedKeys)
        if (options.containsKey(k)) k: options[k],
    };
    options['savedDesigns'] = [
      for (final entry in savedDesigns)
        if (entry['name'] != old && entry['name'] != name) entry,
      data,
    ];
    options['customDesign'] = name;
    changed();
  }

  void restoreDesign(Json entry) {
    for (final k in savedKeys) {
      if (entry.containsKey(k)) {
        options[k] = entry[k];
      } else {
        options.remove(k);
      }
    }
    options['customDesign'] = entry['name'];
    changed();
  }

  void removeDesign(String name) {
    if (options['customDesign'] == name) {
      options.remove('customDesign');
    }
    set('savedDesigns', savedDesigns.where((e) => e['name'] != name).toList());
  }

  bool get hasPrivate =>
      localArt(options['privateTop'])?.existsSync() == true &&
      localArt(options['privateBase'])?.existsSync() == true;
}

class SceneArt extends StatelessWidget {
  final Skin skin;
  final Preferences prefs;
  final bool top, preview;
  const SceneArt(
    this.skin,
    this.prefs, {
    super.key,
    this.top = false,
    this.preview = false,
  });
  @override
  Widget build(BuildContext c) {
    final active = skin is SchemeSkin ? (skin as SchemeSkin).original : skin;
    if (active is PublishedSkin && active.file != null) {
      return Image.file(
        active.file!,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        cacheWidth: preview ? 400 : 1200,
        errorBuilder: (_, _, _) => ColoredBox(color: Color(active.background)),
      );
    }
    final id = skin.art;
    if (id == null) {
      return const SizedBox.shrink();
    }
    if (preview && skin.full) {
      final ext =
          skin.originalHeight != null || skin.portrait || !id.startsWith('f')
          ? 'jpg'
          : 'webp';
      return Image.asset(
        'assets/scenes/$id-full.$ext',
        fit: BoxFit.cover,
        cacheWidth: 520,
        errorBuilder: (_, _, _) => SceneArt(skin, prefs),
      );
    }
    if (skin.cover20) {
      return LayoutBuilder(
        builder: (c, b) {
          final w = b.maxWidth, h = b.maxHeight;
          final natural = skin.originalHeight?.toDouble() ?? 1672.0;
          final width = skin.originalWidth;
          final mark = width * skin.headerRatio;
          final base =
              skin.openField?.$2 ??
              (skin.originalHeight == null ? 1012.0 : natural * .59);
          final path =
              'assets/scenes/$id-full.${skin.originalHeight == null ? 'webp' : 'jpg'}';
          // Keep both illustrations at one uniform scale. Only the open field
          // between them adapts to taller viewports. Wide views show all pixels.
          final scale = math.min(w / width, h / natural);
          final top = scale * mark;
          final bottom = scale * (natural - base);
          Widget strip(double y, double height, double a, double z) {
            final full = height * natural / (z - a);
            return Positioned(
              top: y,
              left: 0,
              right: 0,
              height: height,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: full,
                  maxHeight: full,
                  child: Transform.translate(
                    offset: Offset(0, -a * full / natural),
                    child: Image.asset(
                      path,
                      fit: BoxFit.fill,
                      width: width * scale,
                      height: full,
                      cacheWidth: preview ? 400 : null,
                    ),
                  ),
                ),
              ),
            );
          }

          if (w / width >= h / natural) {
            if (skin.originalHeight != null && width > 832) {
              return Image.asset(
                path,
                fit: BoxFit.contain,
                cacheWidth: preview ? 400 : null,
              );
            }
            if (skin.originalHeight != null) {
              // Only extend the outer margins. Keep the centre at its native aspect.
              final full = width * scale;
              final pad = (w - full) / 2;
              const edge = .055;
              Widget piece(
                double left,
                double right,
                double begin,
                double end,
              ) {
                final scaleX = (right - left) / (end - begin);
                return Positioned(
                  left: left,
                  top: 0,
                  bottom: 0,
                  width: right - left,
                  child: ClipRect(
                    child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: scaleX,
                      maxWidth: scaleX,
                      child: Transform.translate(
                        offset: Offset(-begin * scaleX, 0),
                        child: Image.asset(
                          path,
                          width: scaleX,
                          height: h,
                          fit: BoxFit.fill,
                          cacheWidth: preview ? 400 : null,
                        ),
                      ),
                    ),
                  ),
                );
              }

              final margin = pad + full * edge;
              return Stack(
                children: [
                  piece(0, margin + .5, 0, edge),
                  piece(w - margin - .5, w, 1 - edge, 1),
                  piece(margin, w - margin, edge, 1 - edge),
                ],
              );
            }
            return Image.asset(
              path,
              fit: BoxFit.contain,
              alignment: Alignment.topCenter,
              cacheWidth: preview ? 400 : null,
            );
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              strip(top - .5, h - top - bottom + 1, mark, base),
              strip(0, top, 0, mark),
              strip(h - bottom, bottom, base, natural),
            ],
          );
        },
      );
    }
    if (skin.luxuryArt) {
      return LayoutBuilder(
        builder: (c, b) {
          final w = b.maxWidth, h = b.maxHeight;
          final natural = id == 'f34' ? 1671.0 : 1672.0;
          final scaled = w * natural / 941;
          final path = 'assets/scenes/$id-full.jpg';
          if (scaled >= h) {
            return Image.asset(
              path,
              fit: BoxFit.contain,
              alignment: Alignment.topCenter,
            );
          }
          // Use one decoded texture with the same scale on both illustrated ends.
          // Extend only the uninterrupted negative space between the decorations.
          final top = w * 795 / 941, bottom = w * (natural - 1135) / 941;
          Widget strip(double y, double height, double a, double z) {
            final full = height * natural / (z - a);
            return Positioned(
              left: 0,
              right: 0,
              top: y,
              height: height,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minHeight: full,
                  maxHeight: full,
                  child: Transform.translate(
                    offset: Offset(0, -full * a / natural),
                    child: Image.asset(
                      path,
                      fit: BoxFit.fill,
                      width: w,
                      height: full,
                    ),
                  ),
                ),
              ),
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              strip(top - 0.5, h - top - bottom + 1, 795, 1135),
              strip(0, top, 0, 795),
              strip(h - bottom, bottom, 1135, natural),
            ],
          );
        },
      );
    }
    if (skin.portrait) {
      return Image.asset(
        'assets/scenes/$id-full.jpg',
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        cacheWidth: preview ? 180 : null,
      );
    }
    final path = skin.full
        ? 'full'
        : top
        ? 'top'
        : 'base';

    if (skin.local) {
      return const Center(child: Icon(Icons.lock_outline));
    }
    final ImageProvider src = id.startsWith('f')
        ? AssetImage('assets/scenes/$id-$path.webp')
        : AssetImage('assets/scenes/$id-$path.${top ? "png" : "jpg"}');
    Widget layer(
      ImageProvider image,
      BoxFit fit,
      Alignment align, {
      bool blur = false,
    }) {
      final child = Image(
        image: ResizeImage.resizeIfNeeded(
          blur
              ? 192
              : preview
              ? 360
              : null,
          null,
          image,
        ),
        fit: fit,
        alignment: align,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
      return blur
          ? ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: child,
            )
          : child;
    }

    if (top) return layer(src, BoxFit.fitWidth, Alignment.topCenter);
    final split = id.startsWith('f') && !skin.full;
    final topSrc = AssetImage('assets/scenes/$id-top.webp');
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          layer(
            split ? topSrc : src,
            BoxFit.cover,
            Alignment.center,
            blur: true,
          ),
          if (split) ...[
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, .14, .26],
              ).createShader(r),
              child: layer(topSrc, BoxFit.fitWidth, Alignment.topCenter),
            ),
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.white],
                stops: [.52, .94],
              ).createShader(r),
              child: layer(src, BoxFit.cover, Alignment.center, blur: true),
            ),
          ],
          layer(
            src,
            skin.full ? BoxFit.contain : BoxFit.fitWidth,
            skin.full ? Alignment.topCenter : Alignment.bottomCenter,
          ),
        ],
      ),
    );
  }
}

class SceneBackground extends StatelessWidget {
  final Preferences prefs;
  const SceneBackground(this.prefs, {super.key});
  @override
  Widget build(BuildContext c) =>
      BackdropScene(prefs, prefs.skin, area: PaperArea.list);
}

class CoverSample extends StatelessWidget {
  final Skin skin;
  final Preferences p;
  const CoverSample(this.skin, this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final sample = p;
    final theme = p.theme(Theme.of(context).brightness, previewSkin: skin);
    return Theme(
      data: theme,
      child: Finish.from(
        sample,
        FractionallySizedBox(
          widthFactor: .91,
          heightFactor: .9,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 264,
              height: 436,
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  for (final row in [
                    (Icons.forum_rounded, 'Chats'),
                    (Icons.person_rounded, tr(context, 'Kontakte', 'Contacts')),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Glass(
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 12,
                          ),
                          child: Row(
                            children: [
                              Lens(
                                CircleAvatar(
                                  radius: 15,
                                  backgroundColor: theme.colorScheme.primary,
                                  child: Icon(
                                    row.$1,
                                    size: 17,
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  row.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const MetalIcon(Icons.chevron_right, size: 19),
                            ],
                          ),
                        ),
                        radius: 18,
                        blur: 0,
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Bubble(
                      sample,
                      false,
                      Text(tr(context, 'Hallo!', 'Hello!')),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Bubble(
                      sample,
                      true,
                      Text(tr(context, 'Bis gleich!', 'See you!')),
                    ),
                  ),
                  const Spacer(flex: 4),
                  const Glass(
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          MetalIcon(Icons.contacts_outlined),
                          MetalIcon(Icons.forum_rounded),
                          MetalIcon(Icons.settings_outlined),
                          MetalIcon(Icons.person_outline),
                        ],
                      ),
                    ),
                    radius: 22,
                    blur: 0,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DesignPicker extends StatelessWidget {
  final Preferences p;
  final int slot;
  final int start;
  const DesignPicker(this.p, this.slot, {super.key, this.start = 0});
  Future<void> save(BuildContext c, [String? old]) async {
    final name = (await ask(
      c,
      tr(c, 'Aktuelle Kombination speichern', 'Save current combination'),
      old ?? '',
    ))?.trim();
    if (name == null || name.isEmpty || !c.mounted) {
      return;
    }
    if (p.savedDesigns.any((e) => e['name'] == name) &&
        !await confirm(
          c,
          tr(c, 'Gespeichertes Design ersetzen?', 'Replace saved design?'),
        )) {
      return;
    }
    p.saveDesign(name, old: old);
  }

  Future<void> toGroup(BuildContext c, DesignEditor editor, Skin skin) async {
    final s = editor.real;
    if (await popover(c, [
              ('group', Icons.groups, tr(c, 'Gruppe zuweisen', 'Assign group')),
            ]) ==
            null ||
        !c.mounted) {
      return;
    }
    final groups = [...managed(s, true), ...managed(s, false)];
    final chat = await choose<Json>(
      c,
      tr(c, 'Gruppe zuweisen', 'Assign group'),
      {for (final g in groups) g.$1: display(g.$1)},
    );
    if (chat == null ||
        !c.mounted ||
        !await confirm(c, '${display(chat)} · ${skin.name}?')) {
      return;
    }
    await s.guard(() async {
      await assign(s, chat, skin);
      if (c.mounted) {
        ScaffoldMessenger.of(c).showSnackBar(
          SnackBar(content: Text('${display(chat)} · ${skin.name}')),
        );
      }
    });
  }

  Widget tile(BuildContext c, Skin skin) {
    final editor = c.findAncestorStateOfType<DesignEditor>();
    final locked = skin.local;
    final selected = skin == p.skin && !locked;
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        onLongPress: locked || editor == null
            ? null
            : () async {
                await toGroup(c, editor, skin);
              },
        onTap: () async {
          if (locked) {
            ScaffoldMessenger.of(c).showSnackBar(
              SnackBar(
                content: Text(
                  tr(c, 'Privates Design gesperrt', 'Private design locked'),
                ),
              ),
            );
            return;
          }
          c.findAncestorStateOfType<DesignEditor>()?.pickedCover = true;
          p.selectSkin(skin);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (skin.cover20)
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: skin.originalHeight == null
                        ? 941 / 1672
                        : skin.originalWidth / skin.originalHeight!,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(color: Color(skin.background)),
                          SceneArt(skin, p, preview: true),
                          CoverSample(skin, p),
                          if (selected)
                            Positioned(
                              top: 4,
                              right: 4,
                              child: CircleAvatar(
                                radius: 10,
                                backgroundColor: Color(skin.accent),
                                child: const Icon(
                                  Icons.check,
                                  size: 15,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: ColoredBox(
                    color: Color(skin.background),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (skin.art != null && !locked) ...[
                          SceneArt(skin, p, preview: true),
                          if (!skin.full && !skin.art!.startsWith("f"))
                            SceneArt(skin, p, top: true, preview: true),
                        ] else
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(skin.surface),
                                  Color(skin.background),
                                ],
                              ),
                            ),
                          ),
                        if (locked)
                          const Center(
                            child: Icon(
                              Icons.lock,
                              size: 30,
                              color: Colors.white,
                            ),
                          )
                        else
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final icon in [
                                    Icons.search,
                                    Icons.forum_rounded,
                                    Icons.settings_outlined,
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Glass(
                                        SizedBox(
                                          height: 28,
                                          child: Row(
                                            children: [
                                              const SizedBox(width: 8),
                                              Lens(
                                                CircleAvatar(
                                                  radius: 10,
                                                  backgroundColor: Color(
                                                    skin.accent,
                                                  ),
                                                  child: Icon(
                                                    icon,
                                                    size: 13,
                                                    color: Color(
                                                      skin.background,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  icon == Icons.search
                                                      ? tr(c, 'Suche', 'Search')
                                                      : icon ==
                                                            Icons.forum_rounded
                                                      ? 'Chats'
                                                      : tr(
                                                          c,
                                                          'Einstellungen',
                                                          'Settings',
                                                        ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Color(skin.muted),
                                                    fontSize: 10,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        color: Color(skin.surface),
                                        radius: 12,
                                        blur: 0,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        if (selected)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: CircleAvatar(
                              radius: 13,
                              backgroundColor: Color(skin.accent),
                              child: const Icon(
                                Icons.check,
                                size: 18,
                                color: Colors.black,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                locked
                    ? 'Lisa · ${tr(c, "lokal", "local")}'
                    : catalog.label(skin),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: start == 2 ? 1 : 3,
    initialIndex: start == 2 ? 0 : start,
    child: ListenableBuilder(
      listenable: p,
      builder: (c, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Designs'),
          actions: const [HomeButton()],
          bottom: start == 2
              ? null
              : TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    const Tab(text: 'Standard Designs'),
                    const Tab(text: 'Special Designs'),
                    Tab(text: tr(c, 'Meine Designs', 'My Designs')),
                  ],
                ),
        ),
        body: DesignBody(
          SafeArea(
            child: Column(
              children: [
                if (start != 2 &&
                    c.findAncestorStateOfType<DesignEditor>() != null)
                  Text(
                    tr(
                      c,
                      'Lange drücken für Gruppenzuweisung',
                      'Long press to assign a group',
                    ),
                  ),
                Expanded(
                  child: TabBarView(
                    children: [
                      if (start != 2)
                        ListView(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.palette),
                              title: const Text('Farbschema bearbeiten'),
                              onTap: () async {
                                final colors = await Navigator.push<Json>(
                                  c,
                                  MaterialPageRoute(
                                    builder: (_) => SchemeEditor(
                                      p,
                                      current: p.options['scheme'],
                                    ),
                                  ),
                                );
                                if (colors != null && c.mounted) {
                                  p.set('scheme', colors);
                                }
                              },
                            ),
                          ],
                        ),
                      if (start != 2)
                        for (final group in [specialSkins])
                          Column(
                            children: [
                              CatalogTiles(
                                'special',
                                p,
                                pick: (item) {
                                  c
                                          .findAncestorStateOfType<
                                            DesignEditor
                                          >()
                                          ?.pickedCover =
                                      true;
                                  chooseStyle(p, item);
                                },
                                hold: (item) {
                                  final editor = c
                                      .findAncestorStateOfType<DesignEditor>();
                                  if (editor != null) {
                                    toGroup(
                                      c,
                                      editor,
                                      catalog.skins[catalogKey(item)]!,
                                    );
                                  }
                                },
                              ),
                              Expanded(
                                child: ListenableBuilder(
                                  listenable: catalog,
                                  builder: (_, a) => GridView.extent(
                                    maxCrossAxisExtent: 235,
                                    mainAxisExtent: 218,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 6,
                                    padding: const EdgeInsets.all(14),
                                    children: [
                                      for (final s in group)
                                        if (catalog.offered(s)) tile(c, s),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(
                            tr(
                              c,
                              'Wähle ein gespeichertes Design, passe es unter Designs an und speichere die Kombination mit dem Stift.',
                              'Select a design, adjust it in Designs and use the pencil to save the combination.',
                            ),
                          ),
                          ListTile(
                            leading: const Icon(Icons.image_outlined),
                            title: Text(
                              tr(
                                c,
                                'Hintergrund der Chatliste',
                                'Chat list image',
                              ),
                            ),
                            onTap: () => importArt(c, p, slot, 'listArt'),
                            trailing: IconButton(
                              onPressed: () => p.set('listArt', null),
                              icon: const Icon(Icons.clear),
                            ),
                          ),
                          ListTile(
                            leading: const Icon(Icons.panorama),
                            title: Text(
                              tr(c, 'Eigenes Banner', 'Custom banner'),
                            ),
                            onTap: () => importArt(c, p, slot, 'banner'),
                          ),
                          if (p.hasPrivate)
                            ListTile(
                              leading: const Icon(Icons.delete_outline),
                              title: Text(
                                tr(
                                  c,
                                  'Private Motive entfernen',
                                  'Remove private artwork',
                                ),
                              ),
                              onTap: () async {
                                if (!await confirm(
                                  c,
                                  tr(
                                    c,
                                    'Lokale Lisa-Bilder entfernen?',
                                    'Remove local Lisa images?',
                                  ),
                                )) {
                                  return;
                                }
                                for (final k in ['privateTop', 'privateBase']) {
                                  final file = localArt(p.options.remove(k));
                                  if (file != null && await file.exists()) {
                                    await file.delete();
                                  }
                                }
                                p.options['savedDesigns'] = p.savedDesigns
                                    .where((e) => e['skin'] != 'Lisa')
                                    .toList();
                                p.selectSkin(
                                  p.skin.local ? standardSkins.first : p.skin,
                                );
                              },
                            ),
                          FilledButton.icon(
                            onPressed: () => save(c),
                            icon: const Icon(Icons.add),
                            label: Text(
                              tr(
                                c,
                                'Aktuelles Design speichern',
                                'Save current design',
                              ),
                            ),
                          ),
                          for (final entry in p.savedDesigns)
                            ListTile(
                              leading: Icon(
                                p.options['customDesign'] == entry['name']
                                    ? Icons.check_circle
                                    : Icons.palette_outlined,
                              ),
                              title: Text(entry['name']),
                              subtitle: Text(entry['skin'] ?? 'Royal Glass'),
                              onTap: () => p.restoreDesign(entry),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () => save(c, entry['name']),
                                    icon: const Icon(Icons.edit),
                                  ),
                                  IconButton(
                                    onPressed: () async {
                                      if (await confirm(
                                        c,
                                        tr(
                                          c,
                                          'Design löschen?',
                                          'Delete design?',
                                        ),
                                      )) {
                                        p.removeDesign(entry['name']);
                                      }
                                    },
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
