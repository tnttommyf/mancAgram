import 'hsv.dart';
import 'glass_sheet.dart';
import 'catalog.dart';
import 'design_draft.dart';
import 'lang21.dart';
import 'material_settings.dart';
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
    final design = previewSkin ?? skin;
    if (design.pale && options['mode'] != 'dark') {
      brightness = Brightness.light;
    }
    final dark = brightness == Brightness.dark;
    final base = design.tone(design.background, brightness, base: true);
    final neutral = design.tone(design.surface, brightness, base: true);
    final custom =
        (options['auto'] != false &&
                (design.art == null || options['specialHeader'] == false)
            ? color('derived')
            : null) ??
        color('accent');
    final accent = design.tone(design.accent, brightness);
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
    final primary = readable(neutral, seed) == seed ? seed : scheme.primary;
    final stroke = Color(design.border);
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
    final highlight = design.motifHeight != null && custom == null
        ? Color(design.accent)
        : primary;
    final effects = options['effects37'] == true
        ? SurfaceValues.of(this)
        : null;
    final font = effects == null ? null : color('font');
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
    final action = ButtonStyle(
      iconSize: effects == null ? null : WidgetStatePropertyAll(icon),
      animationDuration: Duration.zero,
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(pill),
      backgroundColor: WidgetStatePropertyAll(
        neutral.withValues(alpha: alpha(soft ? .67 : .85)),
      ),
      foregroundColor: WidgetStatePropertyAll(primary),
    );
    final theme = ThemeData(
      extensions: [CoverLight(highlight), ?effects],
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
      fontFamily: 'Roboto',
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          animationDuration: Duration.zero,
          shape: WidgetStatePropertyAll(pill),
          backgroundColor: WidgetStatePropertyAll(
            neutral.withValues(alpha: alpha(soft ? 0.43 : .74)),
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
          backgroundColor: controls == null
              ? null
              : primary.withValues(alpha: alpha(1)),
          foregroundColor: controls != null && controls > 50
              ? scheme.onSurface
              : null,
          elevation: soft ? 0 : 3,
        ),
      ),
      iconTheme: IconThemeData(
        size: icon,
        color: preset == null
            ? primary
            : readable(neutral, color("icon") ?? toneOf(preset, "icon")),
        shadows: const [],
      ),
      scaffoldBackgroundColor: base,
      chipTheme: ChipThemeData(
        side: line,
        shape: pill,
        backgroundColor: neutral.withValues(alpha: alpha(.77)),
        selectedColor: Color.alphaBlend(
          primary.withValues(alpha: .31),
          neutral,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 5),
        labelStyle: TextStyle(
          fontFamily: 'Roboto',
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
          neutral.withValues(alpha: alpha(.82)),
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
          fontFamily: 'Roboto',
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
        border: OpticalInput(stroke, soft, trim, highlight),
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
          title: Text(tr(c, 'Schrift und Farben', 'Text and colors')),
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
              Text(
                tr(c, 'Farben und Sprechblasen', 'Colors & Chat Bubble Colors'),
                style: Theme.of(c).textTheme.titleMedium,
              ),
              for (final entry in {
                'accent': tr(c, 'Akzent', 'Accent'),
                'list': tr(c, 'Chatübersicht', 'Chat list'),
                'room': tr(c, 'Grundfarbe im Chat', 'Chat base color'),
                'sent': tr(c, 'Gesendet', 'Sent'),
                'received': tr(c, 'Empfangen', 'Received'),
                'font': tr(c, 'Schriftfarbe', 'Text color'),
              }.entries)
                ListTile(
                  title: Text(entry.value),
                  trailing: CircleAvatar(
                    backgroundColor: prefs.color(entry.key),
                    child: prefs.color(entry.key) == null
                        ? const Icon(Icons.auto_awesome)
                        : null,
                  ),
                  onTap: () async {
                    final value = await showDialog<String>(
                      context: c,
                      builder: (ctx) => GlassChoices(
                        title: Text(entry.value),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Builder(
                              builder: (_) {
                                var selected =
                                    prefs.color(entry.key) ??
                                    Theme.of(c).colorScheme.primary;
                                return Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Spectrum(
                                      pickerColor: selected,
                                      onColorChanged: (v) => selected = v,
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, ''),
                                      child: const Text('Zurücksetzen'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(
                                        ctx,
                                        selected.toARGB32().toRadixString(16),
                                      ),
                                      child: const Text('Speichern'),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                    if (value != null) {
                      prefs.set(entry.key, int.tryParse(value, radix: 16));
                      if (entry.key == 'accent') prefs.set('auto', false);
                    }
                  },
                ),
              ListTile(
                title: Text(tr(c, 'Schriftgröße', 'Font size')),
                trailing: Text('${o['size'] ?? 16}'),
              ),
              MaterialSample(prefs),
              Slider(
                min: 12,
                max: 28,
                divisions: 16,
                value: o['size'] is num
                    ? (o['size'] as num).clamp(12, 28).toDouble()
                    : 16,
                onChanged: (v) => prefs.set('size', v.round()),
              ),
            ],
          ),
        ),
      );
    },
  );
}
