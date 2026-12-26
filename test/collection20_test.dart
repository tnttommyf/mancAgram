import 'package:mancagram/motif.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  final covers = specialSkins.where((s) => s.motifHeight != null);
  test(
    'Seven distinct full covers preserve local overrides and existing wolf',
    () {
      expect(covers.length, 7);
      expect(covers.map((s) => s.art).toSet().length, 7);
      expect(
        specialSkins.where((s) => s.name.startsWith('Mystic Wol')).length,
        2,
      );
      for (final skin in covers) {
        final p = Preferences((_) async {}, {});
        p.options.addAll({
          'sent': 0xff886655,
          'received': 0xff334466,
          'wallpaper': 'Ruby_Roses',
          'wallpaperShade': 37,
          'wallpaperStrength': 64,
          'rimColor': 0xff345678,
          'glassTransparency': 22,
        });
        final saved = {...p.options};
        p.selectSkin(skin);
        expect(p.options, {...saved, 'skin': skin.name});
        for (final mode in Brightness.values) {
          final theme = p.theme(mode);
          expect(
            theme.extension<CoverLight>()?.highlight,
            Motif.of(skin, mode == Brightness.dark)!.accent,
          );
          expect(
            theme.colorScheme.outline,
            Motif.of(skin, mode == Brightness.dark)!.accent,
          );
          expect(trimOf(p).color, const Color(0xff345678));
          expect(theme.badgeTheme.backgroundColor, theme.colorScheme.primary);
        }
      }
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final soft in [true, false]) {
      testWidgets(
        '$platform matte=$soft five new luxury papers and independent controls',
        (t) async {
          final p = Preferences((_) async {}, {});
          p.selectSkin(covers.first);
          p.set('soft', soft);
          p.set('sent', 0xff334455);
          for (final key in [
            'Ruby_Roses',
            'Royal_Peacock',
            'Frozen_Diamonds',
            'Golden_Lion',
            'Lavender_Luxury',
          ]) {
            expect(luxuryPapers, contains(key));
            p.set('wallpaper', key);
            for (final pair in [(0, 100), (70, 55), (100, 0)]) {
              p.set('wallpaperShade', pair.$1);
              p.set('wallpaperStrength', pair.$2);
              await t.pumpWidget(
                MaterialApp(
                  theme: p.theme(Brightness.dark).copyWith(platform: platform),
                  home: Finish.from(
                    p,
                    BackdropScene(p, p.skin, area: PaperArea.chat),
                  ),
                ),
              );
              await t.pump();
              final shade = t.widget<ColoredBox>(
                find.byKey(const ValueKey('room-shade')),
              );
              expect(shade.color.a, closeTo(pair.$1 / 100, .001));
              final scene = find.byType(BackdropScene);
              expect(
                t
                    .widget<Opacity>(
                      find
                          .descendant(of: scene, matching: find.byType(Opacity))
                          .first,
                    )
                    .opacity,
                pair.$2 / 100,
              );
              expect(
                bubbleColor(t.element(scene), p, true),
                const Color(0xff334455),
              );
              expect(
                (paper(p, 'wallpaper') as AssetImage).assetName,
                paperFile(key),
              );
              expect(p.skin, covers.first);
            }
          }
        },
      );
    }
  }
}
