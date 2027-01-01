import 'preview_identity.dart';
import 'effects.dart' show EffectPart;
import 'rotation.dart' show leaveStandardDesign;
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
part 'design_gallery.dart';
part 'special_categories.dart';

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

// Only account-wide visual parameters. Never serialize account data,
// per-chat overrides, public profiles or a nested copy of the library.
final _appearanceKeys = {
  ...savedKeys, ...roomKeys,
  for (final part in EffectPart.values) ...part.keys,
  'menuStyle74','styleList75','styleChat75','classic46','standardWordmark',
  'localDesign74','localDesignBase74','chatFallback42','coverMotion',
  'listArtShade','listArtBrightness','listArtStrength','listArtTint','listArtAuto',
  'headerHeight','headerWidth','headerNameSize','headerStatusSize',
  'headTone','headerTransparency','header','soft','uiTypeface','personalFontPercent',
  'displayScale','dmBannerColor','orbColor','orbStrength','orbGloss','orbOverlay',
  'orbs','density',
};

bool _visual(String key) =>
    _appearanceKeys.contains(key) || key.startsWith('manualColors41-');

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
    useCustomPaper();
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

  void saveCombination(String name) {
    final local = options['localDesign74'];
    final entry = <String,dynamic>{
      'name':name,
      'snapshot76':true,
      for (final pair in options.entries)
        if (_visual(pair.key)) pair.key:pair.value,
      if (local is String && options['localDesignBase74']==rawSkin.key)
        'localPalette76':options['personalColors75']?[local],
    };
    options['customDesign']=name;
    set('savedDesigns',[cloneOptions(entry),...savedDesigns.where((e)=>e['name']!=name)]);
  }

  void renameCombination(String old, String name) {
    if(name.isEmpty || savedDesigns.any((e)=>e['name']==name)) return;
    if(options['customDesign']==old) options['customDesign']=name;
    set('savedDesigns',[
      for(final e in savedDesigns)
        if(e['name']==old) {...e,'name':name} else e,
    ]);
  }

  void loadCombination(Json entry) {
    useCustomPaper();
    leaveStandardDesign(this);
    final copy=cloneOptions(entry);
    if(copy['snapshot76']==true){
      options.removeWhere((k,v)=>_visual(k));
      options.addEntries(copy.entries.where((e)=>_visual(e.key)));
      final local=copy['localDesign74'];
      if(local is String && copy.containsKey('localPalette76')){
        final palettes = <String,dynamic>{...?options['personalColors75'] as Json?};
        if(copy['localPalette76']==null){
          palettes.remove(local);
        }else{
          palettes[local]=copy['localPalette76'];
        }
        options['personalColors75']=palettes;
      }
    }else{
      for(final k in savedKeys){
        if(copy.containsKey(k)){
          options[k]=copy[k];
        }else{
          options.remove(k);
        }
      }
    }
    personalPalette=null;
    options['customDesign']=entry['name'];
  }
  void restoreDesign(Json entry) {
    loadCombination(entry);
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
  final int? galleryWidth;
  const SceneArt(
    this.skin,
    this.prefs, {
    super.key,
    this.galleryWidth,
    this.top = false,
    this.preview = false,
  });
  @override
  Widget build(BuildContext c) {
    final active = skin is SchemeSkin ? (skin as SchemeSkin).original : skin;
    final width = galleryWidth;
    if (width != null) {
      if (active is PublishedSkin && active.file != null) {
        return Image.file(
          active.file!,
          fit: BoxFit.contain,
          cacheWidth: width,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
        );
      }
      final id = active.art;
      if (id == null || active.local) return const SizedBox.shrink();
      Widget part(String path) => Image.asset(
        'assets/scenes/$id-$path',
        cacheWidth: width,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
      );
      if (active.full) {
        final webp = active.cover20 && active.originalHeight == null;
        return part(webp ? 'full.webp' : 'full.jpg');
      }
      final webp = id.startsWith('f');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 2, child: part(webp ? 'top.webp' : 'top.png')),
          Expanded(flex: 3, child: part(webp ? 'base.webp' : 'base.jpg')),
        ],
      );
    }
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
                              if (row.$1 == Icons.forum_rounded)
                                const PreviewAvatar(size: 30)
                              else Lens(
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
                                child: row.$1 == Icons.forum_rounded
                                    ? const PreviewLabel()
                                    : Text(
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
                        ListenableBuilder(
                          listenable: catalog,
                          builder: (_, a) {
                            final editor = c
                                .findAncestorStateOfType<DesignEditor>();
                            return CustomScrollView(
                              slivers: [
                                coverGrid(
                                  p,
                                  p.rawSkin.key,
                                  (skin) {
                                    editor?.pickedCover = true;
                                    p.selectSkin(skin);
                                  },
                                  favorites: editor?.real.preferences ?? p,
                                  local: true,
                                  hold: editor == null
                                      ? null
                                      : (skin) => toGroup(c, editor, skin),
                                ),
                              ],
                            );
                          },
                        ),
                      CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.all(16),
                            sliver: SliverList.list(
                              children: [
                                Text(
                                  tr(
                                    c,
                                    'Wähle ein gespeichertes Design, passe es unter Designs an und speichere die Kombination mit dem Stift.',
                                    'Select a design, adjust it in Designs and use the pencil to save the combination.',
                                  ),
                                ),
                                ...personalArtworkControls(c,p,slot),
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
                              ],
                            ),
                          ),
                          Builder(
                            builder: (_) {
                              final saved = p.savedDesigns;
                              return gallerySliver(saved.length, (_, i) {
                                final entry = saved[i];
                                final draft = Preferences((_) async {}, {
                                  'options': Json.of(entry),
                                });
                                return GalleryTile(
                                  entry['name'],
                                  p.options['customDesign'] == entry['name'],
                                  (big) => gallerySkin(draft.skin, draft, big),
                                  () => p.restoreDesign(entry),
                                  actions: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          onPressed: () =>
                                              save(c, entry['name']),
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
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              });
                            },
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

List<Widget> personalArtworkControls(BuildContext c, Preferences p, int slot) => [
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
        for (final k in [
          'privateTop',
          'privateBase',
        ]) {
          final file = localArt(
            p.options.remove(k),
          );
          if (file != null &&
              await file.exists()) {
            await file.delete();
          }
        }
        p.options['savedDesigns'] = p.savedDesigns
            .where((e) => e['skin'] != 'Lisa')
            .toList();
        p.selectSkin(
          p.skin.local
              ? standardSkins.first
              : p.skin,
        );
      },
    ),
];
