import 'home_button.dart';

import 'package:flutter/foundation.dart' show compute;

import 'designs.dart';
import 'skins.dart';
import 'own.dart' show pickPalette;
import 'main.dart' show accounts;
import 'glass.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'preferences.dart';

String tr(BuildContext c, String de, String en) =>
    Localizations.localeOf(c).languageCode == 'de' ? de : en;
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

  ThemeData theme(Brightness brightness) {
    final design = skin;
    final dark = brightness == Brightness.dark;
    final base = design.tone(design.background, brightness, base: true);
    final neutral = design.tone(design.surface, brightness, base: true);
    final custom =
        (options['auto'] != false &&
                (skin.art == null || options['specialHeader'] == false)
            ? color('derived')
            : null) ??
        color('accent');
    final accent = design.tone(design.accent, brightness);
    final seed = custom == null
        ? accent
        : Color.lerp(accent, custom, options['auto'] == false ? 1 : .32)!;
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final primary = readable(neutral, seed) == seed ? seed : scheme.primary;
    final stroke = Color(design.border);
    final soft = options['soft'] == true;
    final line = BorderSide(
      color: stroke.withValues(alpha: soft ? .21 : .62),
      width: soft ? .6 : 1.1,
    );
    final shape = RoundedRectangleBorder(
      side: line,
      borderRadius: BorderRadius.circular(24),
    );
    return ThemeData(
      // The visual reference is iPhone, including route transitions and typography.
      platform: TargetPlatform.iOS,
      popupMenuTheme: PopupMenuThemeData(
        shape: shape,
        color: neutral.withValues(alpha: .97),
        elevation: soft ? 3 : 10,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          elevation: soft ? 0 : 3,
        ),
      ),
      iconTheme: IconThemeData(
        color: primary,
        shadows: soft
            ? null
            : const [
                Shadow(
                  color: Colors.black26,
                  offset: Offset(0, 1),
                  blurRadius: 2,
                ),
              ],
      ),
      scaffoldBackgroundColor: base,
      chipTheme: ChipThemeData(
        side: line,
        shape: const StadiumBorder(),
        backgroundColor: neutral.withValues(alpha: .77),
        selectedColor: primary.withValues(alpha: .23),
        padding: const EdgeInsets.symmetric(horizontal: 3),
      ),
      searchBarTheme: SearchBarThemeData(
        side: WidgetStatePropertyAll(line),
        elevation: const WidgetStatePropertyAll(0),
        constraints: const BoxConstraints(minHeight: 43),
        backgroundColor: WidgetStatePropertyAll(neutral.withValues(alpha: .82)),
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
      listTileTheme: const ListTileThemeData(
        minVerticalPadding: 5,
        horizontalTitleGap: 12,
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
        surface: neutral,
        primary: primary,
        onPrimary: readable(primary, null),
        outline: stroke,
        outlineVariant: stroke.withValues(alpha: dark ? .92 : .4),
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
          color: scheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: neutral.withValues(alpha: .73),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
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
      final session = accounts.sessions[slot];
      void designs(int start) => Navigator.push(
        c,
        MaterialPageRoute(
          builder: (_) => DesignPicker(prefs, slot, start: start),
        ),
      );
      return Scaffold(
        appBar: AppBar(
          actions: const [HomeButton()],
          title: Text(tr(c, 'Darstellung', 'Appearance')),
        ),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Glass(
              Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.palette_outlined),
                    title: const Text('Designs'),
                    subtitle: Text(o['customDesign'] ?? prefs.skin.name),
                    onTap: () => designs(prefs.skin.art == null ? 0 : 1),
                  ),
                  for (final item in [
                    (0, 'Standard Designs', Icons.water_drop_outlined),
                    (1, 'Special Designs', Icons.auto_awesome),
                    (
                      2,
                      tr(c, 'Meine Designs', 'My Designs'),
                      Icons.collections_outlined,
                    ),
                  ])
                    ListTile(
                      dense: true,
                      leading: Icon(item.$3),
                      title: Text(item.$2),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => designs(item.$1),
                    ),
                ],
              ),
            ),
            if (session != null)
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(tr(c, 'Profilfarben', 'Profile Colors')),
                onTap: () => pickPalette(c, session),
              ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text(tr(c, 'Sprechblasen', 'Chat Bubble Style')),
              subtitle: Text(o['bubble'] ?? 'Standard'),
              onTap: () => Navigator.push(
                c,
                MaterialPageRoute(builder: (_) => BubbleSettings(prefs)),
              ),
            ),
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
            for (final entry in banners.entries)
              ListTile(
                leading: Image.asset(entry.key, width: 90),
                title: Text(entry.value),
                selected:
                    prefs.banner == entry.key &&
                    (prefs.skin.art == null || o['specialHeader'] == false),
                onTap: () {
                  prefs.set('banner', entry.key);
                  prefs.set('specialHeader', false);
                  prefs.derive();
                },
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
            SwitchListTile(
              title: Text(tr(c, 'Farben aus Banner', 'Use banner colors')),
              value: o['auto'] != false,
              onChanged: (v) {
                prefs.set('auto', v);
                if (v) prefs.derive();
              },
            ),
            Text(
              tr(c, 'Farben und Sprechblasen', 'Colors & Chat Bubble Colors'),
              style: Theme.of(c).textTheme.titleMedium,
            ),
            for (final entry in {
              'accent': tr(c, 'Akzent', 'Accent'),
              'list': tr(c, 'Chatübersicht', 'Chat list'),
              'room': tr(c, 'Chat-Hintergrund', 'Chat background'),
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
                    builder: (ctx) => SimpleDialog(
                      title: Text(entry.value),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final color in [
                                ...Colors.primaries,
                                Colors.black,
                                Colors.white,
                              ])
                                InkWell(
                                  onTap: () => Navigator.pop(
                                    ctx,
                                    color.toARGB32().toRadixString(16),
                                  ),
                                  child: CircleAvatar(backgroundColor: color),
                                ),
                              TextField(
                                decoration: const InputDecoration(
                                  labelText: '#RRGGBB',
                                ),
                                maxLength: 6,
                                onSubmitted: (v) {
                                  if (RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(v)) {
                                    Navigator.pop(ctx, 'ff$v');
                                  }
                                },
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, ''),
                                child: Text(tr(ctx, 'Zurücksetzen', 'Reset')),
                              ),
                            ],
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
            Slider(
              min: 12,
              max: 28,
              divisions: 16,
              value: o['size'] is num
                  ? (o['size'] as num).clamp(12, 28).toDouble()
                  : 16,
              onChanged: (v) => prefs.set('size', v.round()),
            ),
            ListTile(
              title: Text(tr(c, 'Chat-Hintergrundbild', 'Chat wallpaper')),
              leading: const Icon(Icons.wallpaper),
              onTap: () => gallery(c, 'wallpaper'),
              trailing: IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => prefs.set('wallpaper', null),
              ),
            ),
          ],
        ),
      );
    },
  );
}
