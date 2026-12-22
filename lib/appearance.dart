import 'glass.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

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
      ? options['banner']
      : banners.keys.where((v) => banners[v] == 'Metallic Blue').firstOrNull;
  ImageProvider? image(Object? path) {
    if (path is! String || path.contains("\x00")) return null;
    if (banners.containsKey(path)) return AssetImage(path);
    if (path.startsWith('/') && File(path).existsSync()) {
      return FileImage(File(path));
    }
    return null;
  }

  ThemeData theme(Brightness brightness) {
    final seed =
        (options['auto'] != false ? color('derived') : null) ??
        color('accent') ??
        const Color(0xff0869b5);
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final dark = brightness == Brightness.dark;
    final neutral = dark ? const Color(0xff191c23) : const Color(0xfffdfdff);
    return ThemeData(
      scaffoldBackgroundColor: dark
          ? const Color(0xff0e1117)
          : const Color(0xffeef2f7),
      chipTheme: ChipThemeData(
        side: BorderSide.none,
        shape: const StadiumBorder(),
        backgroundColor: neutral.withValues(alpha: .77),
        selectedColor: scheme.primary.withValues(alpha: .19),
        padding: const EdgeInsets.symmetric(horizontal: 3),
      ),
      searchBarTheme: SearchBarThemeData(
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
        indicatorColor: scheme.primary.withValues(alpha: .14),
        elevation: 0,
      ),
      listTileTheme: const ListTileThemeData(
        minVerticalPadding: 5,
        horizontalTitleGap: 12,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: neutral.withValues(alpha: .96),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: neutral.withValues(alpha: .97),
      ),
      colorScheme: scheme.copyWith(
        surface: neutral,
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
    final dir = await getApplicationSupportDirectory();
    final file = File(
      '${dir.path}/design-$slot-$key-${DateTime.now().microsecondsSinceEpoch}',
    );
    await selected.saveTo(file.path);
    final old = prefs.options[key];
    prefs.set(key, file.path);
    if (key == 'banner') await prefs.derive();
    if (old is String &&
        old.startsWith('${dir.path}/design-$slot-') &&
        await File(old).exists()) {
      await File(old).delete();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: prefs,
    builder: (c, _) {
      final o = prefs.options;
      return Scaffold(
        appBar: AppBar(title: Text(tr(c, 'Darstellung', 'Appearance'))),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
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
            for (final entry in banners.entries)
              ListTile(
                leading: Image.asset(entry.key, width: 90),
                title: Text(entry.value),
                selected: prefs.banner == entry.key,
                onTap: () {
                  prefs.set('banner', entry.key);
                  prefs.derive();
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo),
              title: Text(tr(c, 'Eigenes Banner', 'Custom banner')),
              onTap: () => pick('banner'),
            ),
            ListTile(
              leading: const Icon(Icons.hide_image),
              title: Text(tr(c, 'Banner ausblenden', 'Hide banner')),
              onTap: () {
                prefs.set('banner', null);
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
              value: (o['size'] ?? 16).toDouble(),
              onChanged: (v) => prefs.set('size', v.round()),
            ),
            ListTile(
              title: Text(tr(c, 'Chat-Hintergrundbild', 'Chat wallpaper')),
              leading: const Icon(Icons.wallpaper),
              onTap: () => pick('wallpaper'),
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
