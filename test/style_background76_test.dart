import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/standard_banner.dart';

const rose = 0xfffc78ac;
const palette = {
  'background': rose,
  'surface': rose,
  'border': rose,
  'accent': rose,
  'muted': rose,
};
const protected = {
  'publicLook39': {'skin': 'Pastel Rose', 'accent': rose},
  'publicAppStyle76': 'hearts',
  'profileAccent38': rose,
  'profileBase38': rose,
  'profileSurface38': rose,
  'personalColors75': {'private.jpg': palette},
  'localDesign74': 'private.jpg',
  'privateSkin-5': 'Pastel Rose',
  'groupSkin--8': 'Graphite',
  'roomOverrides-4': {'wallpaper': 'solid', 'sent': rose},
  'mode': 'light',
};

Preferences previous(Future<void> Function(String) save) {
  final p = Preferences(save, {});
  p.options.addAll({
    ...protected,
    'skin': 'Pastel Rose',
    'localDesignBase74': 'Pastel Rose',
    'scheme': palette,
    'accent': rose,
    'cardColor': rose,
    'rimColor': rose,
    'sent': rose,
    'received': rose,
    'wallpaperAuto': false,
    'listArtAuto': false,
    'wallpaper': 'solid',
    'listArt': 'solid',
    'styleList75': 'ocean-3d',
    'styleChat75': 'ocean-3d',
  });
  p.personalPalette = palette;
  return p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBanners);
  test(
    'style replaces both global papers immediately and after restart',
    () async {
      expect(AppStyle.choices.length, 24);
      expect(AppStyle.values.length, 45);
      for (final style in AppStyle.values) {
        late String saved;
        final p = previous((data) async {
          saved = data;
        });
        style.apply(p);
        await p.pending;
        for (final current in [
          p,
          Preferences((_) async {}, jsonDecode(saved)),
        ]) {
          expect(AppStyle.selected(current), style);
          expect(AppStyle.paper(current, false), style.background);
          expect(AppStyle.paper(current.forChat(6), true), style.background);
          for (final id in [5, -8, 4]) {
            expect(AppStyle.paper(current.forChat(id), true), isNull);
          }
          for (final entry in protected.entries) {
            expect(current.options[entry.key], entry.value, reason: entry.key);
          }
          if (style == AppStyle.luxury) {
            expect(
              current.skin,
              standardSkins.singleWhere((s) => s.name == 'Black & Champagne'),
            );
            expect(current.banner, 'assets/originals/black-gold.png');
            expect(current.options['wallpaperAuto'], true);
            expect(current.options['listArtAuto'], true);
            for (final k in [
              'sent',
              'received',
              'cardColor',
              'rimColor',
              'accent',
              'scheme',
            ]) {
              expect(current.options[k], isNull);
            }
          }
          current.selectSkin(standardSkins.first);
          expect(AppStyle.selected(current), style);
          expect(AppStyle.paper(current, false), isNull);
          expect(current.skin.key, standardSkins.first.key);
        }
      }
    },
  );

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'style previews use the matching wallpaper without saving $platform',
      (t) async {
        final p = previous((_) async => fail('Preview must not persist'));
        final original = jsonEncode(p.options);
        for (final style in AppStyle.values.skip(1)) {
          await t.pumpWidget(
            MaterialApp(
              key: ValueKey(style),
              theme: p.theme(Brightness.dark),
              home: StylePreview(p, style),
            ),
          );
          await t.pumpAndSettle();
          final papers = t.widgetList<Image>(find.byType(Image))
              .map((image) => image.image)
              .whereType<AssetImage>()
              .map((asset) => asset.assetName)
              .where((name) => name.startsWith('assets/app_styles/'))
              .toSet();
          expect(papers, {if (style.background!=null) style.background}, reason: style.title);
          expect(jsonEncode(p.options), original);
        }
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      'Luxury preview isolates both profiles and uses original banner $platform',
      (t) async {
        final p = previous((_) async {
          fail('Preview must not persist');
        });
        final original = jsonEncode(p.options);
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.light),
            home: StylePreview(p, AppStyle.luxury),
          ),
        );
        await t.pumpAndSettle();
        final banner = t.widget<StandardBanner>(find.byType(StandardBanner));
        expect(StandardBanner.applies(banner.prefs), true);
        expect(banner.prefs.skin.name, 'Black & Champagne');
        expect(banner.prefs.banner, 'assets/originals/black-gold.png');
        expect(
          Theme.of(t.element(find.byType(StandardBanner))).brightness,
          Brightness.dark,
        );
        expect(jsonEncode(p.options), original);
        expect(p.personalPalette, palette);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}
