import 'typefaces.dart';
import 'motif.dart';
import 'effects.dart';
import 'catalog.dart';
import 'design_draft.dart';
import 'lang21.dart';
import 'home_button.dart';
import 'finish.dart';

import 'package:flutter/foundation.dart' show compute;

import 'designs.dart';
import 'skins.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'preferences.dart';

String tr(BuildContext c, String de, String en) => localized(c, de, en);
final banners = <String, String>{};
Future<void> loadBanners() async {
  final files = (await AssetManifest.loadFromAssetBundle(rootBundle))
      .listAssets();
  final names = jsonDecode(
    await rootBundle.loadString('assets/originals/manifest.json'),
  );
  for (final key in names.keys) {
    for (final file in files) {
      if (file.startsWith('assets/originals/$key.') &&
          RegExp(
            r'\.(jpg|jpeg|png|webp)$',
            caseSensitive: false,
          ).hasMatch(file)) {
        banners[file] = names[key];
      }
    }
  }
}

// Median body samples from the approved, unmodified surfaces. The image
// itself supplies the full range of colours, reflections and ornaments.
const _materialColors = <String,(int,int)>{
  'frosted':(0xffeaf4ff,0xffd4edfa),
  'soft':(0xff344762,0xff83c7f5),
  'hearts':(0xfff0a8cb,0xffec609e),
  'roses':(0xffecb8be,0xffca3a5c),
  'neon-ink-3d':(0xff08050a,0xffff009d),
  'chrome':(0xff929397,0xfffcffff),
  'neumorphic':(0xffbdcce0,0xffdfebfc),
  'inset':(0xff405164,0xff90a5ba),
  'pillow':(0xff8197b1,0xffdfedff),
  'crystal':(0xff0f2136,0xffc7efff),
  'bubbleGlass':(0xff183452,0xff86d3ff),
  'sculpted':(0xff2e303b,0xff565662),
  'ceramic':(0xff99a3b6,0xfff8fbff),
  'cloud':(0xffb9b2dd,0xfff7f3ff),
  'plush':(0xffdabed6,0xffffedf8),
  'shaggy':(0xffb8d4f7,0xfff7faff),
  'knit':(0xffc4aac9,0xffffdaf9),
  'puffer':(0xffb6c2d9,0xffeff8ff),
  'snowPuff':(0xffd4d8e4,0xffffffff),
  'jelly':(0xfff39f9a,0xffffe793),
  'velvet':(0xff2f010c,0xffb42142),
  'silk':(0xffa06168,0xffffdcce),
  'blood':(0xfff8fafc,0xff92001b),
};

extension Design on Preferences {
  Color? color(String key) => options[key] is int ? Color(options[key]) : null;
  String? get banner => options.containsKey('banner')
      ? (options['banner'] is String ? options['banner'] : null)
      : banners.keys.where((v) => banners[v] == 'Metallic Blue').firstOrNull;
  ImageProvider? image(Object? path) {
    if (path is! String || path.contains("\x00")) return null;
    final local = localArt(path);
    if (local != null && local.existsSync()) {
      return FileImage(local);
    }
    if (banners.containsKey(path)) return AssetImage(path);
    if (path.startsWith('/') && File(path).existsSync()) {
      return FileImage(File(path));
    }
    return null;
  }

  ThemeData theme(
    Brightness brightness, {
    bool? previewSoft,
    Skin? previewSkin,
  }) {
    if (classic) {
      final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xff3976a2),
        brightness: brightness,
      );
      return ThemeData(
        colorScheme: scheme,
        brightness: brightness,
        useMaterial3: true,
        scaffoldBackgroundColor: scheme.surfaceContainerLow,
        appBarTheme: AppBarTheme(
          backgroundColor: scheme.surface,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        splashFactory: NoSplash.splashFactory,
      );
    }
    final active = previewSkin ?? skin;
    final palette = previewSkin == null && active.art == null &&
            options['scheme'] == null && personalPalette == null &&
            options['menuStyle74'] == options['styleList75']
        ? _materialColors[options['styleList75']]
        : null;
    final design = palette == null ? active : Skin(
      active.name, active.background, palette.$1, palette.$2, palette.$2, active.muted,
    );
    if (design.pale && options['mode'] != 'dark') {
      brightness = Brightness.light;
    }
    final dark = brightness == Brightness.dark;
    final base = design.tone(design.background, brightness, base: true);
    final motif = Motif.of(design, dark);
    final neutral =
        motif?.glass ?? design.tone(design.surface, brightness, base: true);
    final custom = previewSkin == null && personalPalette != null ? null :
        (options['auto'] != false &&
                (design.art == null || options['specialHeader'] == false)
            ? color('derived')
            : null) ??
        color('accent');
    final accent = motif?.accent ?? design.tone(design.accent, brightness);
    final seed = custom == null
        ? accent
        : Color.lerp(accent, custom, options['auto'] == false ? 1 : .32)!;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      // TonalSpot introduces a cyan tint for achromatic seeds.
      dynamicSchemeVariant: design.art == 'f79' && custom == null
          ? DynamicSchemeVariant.monochrome
          : DynamicSchemeVariant.tonalSpot,
      brightness: brightness,
    );
    final primary = motif != null && custom == null
        ? motifInk(neutral, seed)
        : readable(neutral, seed) == seed
        ? seed
        : scheme.primary;
    final stroke = motif?.accent ?? Color(design.border);
    final soft = previewSoft ?? options['soft'] == true;
    final trim = trimOf(this);
    final preset = design.preset;
    final controls =
        (options['glassTransparency'] ?? preset?['transparency']) as num?;
    double alpha(double fallback) =>
        controls == null ? fallback : 1 - controls.clamp(0, 100) / 100;
    final line = !trim.enabled
        ? BorderSide.none
        : BorderSide(
            color: trim.color ?? stroke.withValues(alpha: soft ? .21 : .62),
            width: trim.width,
          );
    final highlight = custom == null
        ? motif?.accent ??
              (design.motifHeight != null ? Color(design.accent) : primary)
        : primary;
    final effects =
        motif != null ||
            options['effects37'] == true ||
            const [
              'surfaceGloss',
              'surfaceFrost',
              'surfaceRadius',
              'surfaceColor',
              'glassTransparency',
            ].any(options.containsKey)
        ? SurfaceValues.of(this)
        : null;
    final font = color('font');
    final icon = effects == null
        ? 21.0
        : ((options['symbolSize'] as num?) ?? 21).toDouble().clamp(14.0, 34.0);
    final textFactor = effects == null
        ? 1.0
        : ((options['size'] as num?) ?? 16).clamp(12, 28) / 16;
    final shape = PolishedBorder(
      stroke,
      effects?.radius ?? 24,
      soft,
      surface: effects,
      highlight: highlight,
      trim: trim,
      side: line,
    );
    final pill = PolishedBorder(
      stroke,
      effects?.radius ?? 40,
      soft,
      surface: effects,
      highlight: highlight,
      trim: trim,
      side: line,
    );
    final panel = color('surfaceColor') ?? neutral;
    final action = ButtonStyle(
      iconSize: effects == null ? null : WidgetStatePropertyAll(icon),
      animationDuration: Duration.zero,
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(pill),
      backgroundColor: WidgetStatePropertyAll(
        panel.withValues(alpha: alpha(soft ? .67 : .85)),
      ),
      foregroundColor: WidgetStatePropertyAll(color("icon") ?? primary),
    );
    final family = typeface(options['uiTypeface']);
    final theme = ThemeData(
      extensions: [
        CoverLight(
          highlight,
          color('surfaceColor'),
          color('linkColor') ??
              (motif == null
                  ? readable(neutral, accent)
                  : motifInk(neutral, accent)),
          // A cover's second sampled image colour is a decorative detail.
          // Published covers specify the fill. Built-ins use their surface.
          design.full && preset?['incoming'] is int
              ? toneOf(preset!, 'incoming')
              : design.full
              ? design.tone(design.surface, brightness, base: true)
              : motif?.received ??
                    (preset == null
                        ? Color.lerp(neutral, primary, .10)
                        : toneOf(preset, 'incoming')),
          design.full,
        ),
        OrbLook.from(this),
        ?effects,
      ],
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      dividerTheme: DividerThemeData(
        color: stroke.withValues(alpha: .21),
        thickness: .6,
        space: 1,
      ),
      // The visual reference is iPhone, including route transitions and typography.
      platform: TargetPlatform.iOS,
      fontFamily: family,
      fontFamilyFallback: family == 'Roboto' ? null : typeFallback,
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          animationDuration: Duration.zero,
          shape: WidgetStatePropertyAll(pill),
          backgroundColor: WidgetStatePropertyAll(
            panel.withValues(alpha: alpha(soft ? 0.43 : .74)),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: action),
      outlinedButtonTheme: OutlinedButtonThemeData(style: action),
      elevatedButtonTheme: ElevatedButtonThemeData(style: action),
      cardTheme: CardThemeData(
        shape: shape,
        color: neutral.withValues(alpha: .87),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          shape: WidgetStatePropertyAll(shape),
          backgroundColor: WidgetStatePropertyAll(
            neutral.withValues(alpha: .96),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: shape,
        color: neutral.withValues(alpha: .97),
        elevation: soft ? 3 : 10,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: pill,
          backgroundColor:
              color('surfaceColor')?.withValues(alpha: alpha(1)) ??
              (controls == null ? null : primary.withValues(alpha: alpha(1))),
          foregroundColor: color('surfaceColor') != null
              ? readable(panel, font)
              : controls != null && controls > 50
              ? scheme.onSurface
              : null,
          elevation: soft ? 0 : 3,
        ),
      ),
      iconTheme: IconThemeData(
        size: icon,
        color: preset == null || motif != null
            ? color("icon") ?? primary
            : readable(neutral, color("icon") ?? toneOf(preset, "icon")),
        shadows: const [],
      ),
      scaffoldBackgroundColor: base,
      chipTheme: ChipThemeData(
        side: line,
        shape: pill,
        backgroundColor: panel.withValues(alpha: alpha(.77)),
        selectedColor: Color.alphaBlend(
          primary.withValues(alpha: .31),
          neutral,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
        labelStyle: TextStyle(
          fontFamily: family,
          fontFamilyFallback: family == 'Roboto' ? null : typeFallback,
          color: scheme.onSurface,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 3),
      ),
      searchBarTheme: SearchBarThemeData(
        shape: WidgetStatePropertyAll(pill),
        side: WidgetStatePropertyAll(line),
        elevation: const WidgetStatePropertyAll(0),
        constraints: const BoxConstraints(minHeight: 43),
        backgroundColor: WidgetStatePropertyAll(
          panel.withValues(alpha: alpha(.82)),
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: primary,
        textColor: readable(primary, null),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        labelTextStyle: const WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.w500, fontSize: 10),
        ),
        backgroundColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: .17),
        elevation: 0,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        tileColor: neutral.withValues(alpha: alpha(1) * (soft ? .19 : .12)),
        minTileHeight: 48,
        iconColor: primary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        minVerticalPadding: 5,
        horizontalTitleGap: 10,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        shape: shape,
        backgroundColor: neutral.withValues(alpha: .96),
      ),
      dialogTheme: DialogThemeData(
        shape: shape,
        elevation: soft ? 3 : 12,
        backgroundColor: neutral.withValues(alpha: .97),
      ),
      colorScheme: scheme.copyWith(
        onSurface:
            font ??
            (preset == null
                ? null
                : readable(neutral, color('font') ?? toneOf(preset, 'font'))),
        surface: neutral,
        primary: primary,
        onPrimary: readable(primary, null),
        outline: stroke,
        outlineVariant: stroke.withValues(alpha: dark ? .38 : .25),
        onSurfaceVariant: readable(
          neutral,
          design.tone(design.muted, brightness),
        ),
        surfaceTint: Colors.transparent,
      ),
      brightness: brightness,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: family,
          fontFamilyFallback: family == 'Roboto' ? null : typeFallback,
          color: scheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? primary
              : scheme.onSurfaceVariant,
        ),
        trackColor: WidgetStatePropertyAll(neutral),
        trackOutlineColor: WidgetStatePropertyAll(line.color),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: neutral.withValues(alpha: alpha(.73)),
        border: OpticalInput(stroke, soft, trim, highlight, effects),
      ),
    );
    if (effects == null) return theme;
    TextStyle? fontStyle(TextStyle? style, double base) => style?.copyWith(
      fontSize: (style.fontSize ?? base) * textFactor,
      color: font,
    );
    TextTheme scale(TextTheme base) => base.copyWith(
      bodySmall: fontStyle(base.bodySmall, 12),
      bodyMedium: fontStyle(base.bodyMedium, 14),
      bodyLarge: fontStyle(base.bodyLarge, 16),
      labelSmall: fontStyle(base.labelSmall, 11),
      labelMedium: fontStyle(base.labelMedium, 12),
      labelLarge: fontStyle(base.labelLarge, 14),
      titleSmall: fontStyle(base.titleSmall, 14),
      titleMedium: fontStyle(base.titleMedium, 16),
      titleLarge: fontStyle(base.titleLarge, 22),
    );
    return theme.copyWith(
      textTheme: scale(theme.textTheme),
      primaryTextTheme: scale(theme.primaryTextTheme),
      navigationBarTheme: theme.navigationBarTheme.copyWith(
        iconTheme: WidgetStatePropertyAll(IconThemeData(size: icon)),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 10 * textFactor.clamp(.75, 1.3), color: font),
        ),
      ),
      listTileTheme: theme.listTileTheme.copyWith(
        textColor: font,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(effects.radius),
        ),
      ),
    );
  }

  Future<void> derive() async {
    final path = banner;
    final provider = image(path);
    if (provider == null || options['auto'] == false) return;
    final scheme = await ColorScheme.fromImageProvider(provider: provider);
    if (banner == path) set('derived', scheme.primary.toARGB32());
  }
}

// Keep the motif hue instead of falling back to plain black or white.
Color motifInk(Color surface, Color ink) {
  final limit = readable(surface, null);
  for (int i = 0; i < 20; i++) {
    final candidate = Color.lerp(ink, limit, i / 20)!;
    if (readable(surface, candidate) == candidate) return candidate;
  }
  return limit;
}

Color readable(Color background, Color? desired) {
  final b = background.computeLuminance();
  final f = desired?.computeLuminance() ?? b;
  if (desired != null &&
      ((b > f ? b : f) + .05) / ((b > f ? f : b) + .05) >= 4.5) {
    return desired;
  }
  return b > .179 ? Colors.black : Colors.white;
}

class Appearance extends StatelessWidget {
  final Preferences prefs;
  final int slot;
  const Appearance(this.prefs, this.slot, {super.key});
  Future<void> pick(String key) async {
    final selected = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (selected == null) return;
    if (await selected.length() > 24 * 1024 * 1024) {
      throw const FormatException();
    }
    final bytes = await compute(raster, (
      await selected.readAsBytes(),
      0.0,
      1.0,
    ));
    prefs.set(key, await storeArt(bytes, slot, 'image'));
    if (key == 'banner') {
      prefs.set('specialHeader', false);
      await prefs.derive();
    }
  }

  Future<void> gallery(BuildContext c, String key) async {
    try {
      await pick(key);
    } catch (_) {
      if (c.mounted) {
        ScaffoldMessenger.of(c).showSnackBar(
          SnackBar(
            content: Text(
              tr(c, 'Bild konnte nicht geladen werden', 'Unable to load image'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: prefs,
    builder: (c, _) {
      final o = prefs.options;
      return Scaffold(
        appBar: AppBar(
          actions: const [HomeButton()],
          title: Text(tr(c, 'App-Farben und Modus', 'App colors and mode')),
        ),
        body: DesignBody(
          ListView(
            padding: const EdgeInsets.all(14),
            children: [
              SegmentedButton<String>(
                segments: [
                  for (final m in ThemeMode.values)
                    ButtonSegment(
                      value: m.name,
                      label: Text(switch (m) {
                        ThemeMode.system => 'System',
                        ThemeMode.light => tr(c, 'Hell', 'Light'),
                        ThemeMode.dark => tr(c, 'Dunkel', 'Dark'),
                      }),
                    ),
                ],
                selected: {o['mode'] ?? 'system'},
                onSelectionChanged: (v) => prefs.set('mode', v.first),
              ),
              const SizedBox(height: 16),
              Text(
                tr(c, 'Kopfzeile', 'Header Banner'),
                style: Theme.of(c).textTheme.titleMedium,
              ),
              if (prefs.skin.art != null)
                SwitchListTile(
                  title: Text(tr(c, 'Motiv des Designs', 'Use design artwork')),
                  value: o['specialHeader'] != false,
                  onChanged: (v) => prefs.set('specialHeader', v),
                ),
              ListTile(
                leading: const Icon(Icons.photo),
                title: Text(tr(c, 'Eigenes Banner', 'Custom banner')),
                onTap: () => gallery(c, 'banner'),
              ),
              ListTile(
                leading: const Icon(Icons.hide_image),
                title: Text(tr(c, 'Banner ausblenden', 'Hide banner')),
                onTap: () {
                  prefs.set('banner', null);
                  prefs.set('specialHeader', false);
                  prefs.set('derived', null);
                },
              ),
              for (final entry in {
                'accent': 'Akzent',
                'icon': 'Symbole',
                'list': 'Chatübersicht',
                'room': 'Grundfarbe im Chat',
              }.entries)
                palette37(
                  entry.value,
                  prefs.color(entry.key) ??
                      (entry.key == 'accent'
                          ? Theme.of(c).colorScheme.primary
                          : Theme.of(c).colorScheme.surface),
                  (v) {
                    if (entry.key == 'accent') o['auto'] = false;
                    prefs.set(entry.key, v.toARGB32());
                  },
                ),
              TextButton(
                onPressed: () {
                  for (final key in [
                    'accent',
                    'icon',
                    'list',
                    'room',
                    'auto',
                    'mode',
                  ]) {
                    o.remove(key);
                  }
                  prefs.changed();
                },
                child: const Text('Standard wiederherstellen'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget heading37(BuildContext c, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
  child: Text(
    text,
    style: Theme.of(c).textTheme.bodyLarge?.copyWith(
      fontWeight: FontWeight.bold,
      fontSize: (Theme.of(c).textTheme.bodyLarge?.fontSize ?? 16) * 1.2,
      color: Theme.of(c).colorScheme.primary,
    ),
  ),
);

// Session notifications (messages, presence, counters) don't change the palette.
final _themes = Expando<({String key, ThemeData light, ThemeData dark})>();
({String key, ThemeData light, ThemeData dark}) appThemes(Preferences p) {
  final key = jsonEncode([
    p.classic,
    p.rawSkin.key,
    p.rawSkin.preset,
    // These select the material palette even if the underlying skin is unchanged.
    p.options['menuStyle74'],
    p.options['styleList75'],
    p.personalPalette,
    p.options['uiTypeface'],
    for (final k in const [
      'scheme',
      'mode',
      'auto',
      'derived',
      'specialHeader',
      'accent',
      'soft',
      'rimColor',
      'rimSecond',
      'rimMulti',
      'rimWidth',
      'rimEnabled',
      'rimLight',
      'rimTransparency',
      'effects37',
      'manualColors41-rim',
      'surfaceColor',
      'surfaceRadius',
      'surfaceGloss',
      'surfaceFrost',
      'glassTransparency',
      'orbs',
      'orbColor',
      'orbStrength',
      'orbGloss',
      'size',
      'symbolSize',
      'font',
      'icon',
      'linkColor',
      'cardRadius',
      'cardOpacity',
      'cardGloss',
      'cardColor',
      'cardRimWidth',
      'cardRimColor',
      'cardRimTransparency',
      'cardRimLight',
    ])
      p.options[k],
  ]);
  final saved = _themes[p];
  if (saved != null && saved.key == key) return saved;
  return _themes[p] = (
    key: key,
    light: p.theme(Brightness.light),
    dark: p.theme(Brightness.dark),
  );
}
