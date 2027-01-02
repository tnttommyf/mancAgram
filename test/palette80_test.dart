import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  test(
    'All 24 styles reset inherited palette and keep separate records',
    () async {
      const stale = 0xff35f517;
      const protected = {
        'roomOverrides-4': {'sent': stale},
        'publicLook39': {'accent': stale},
        'mySchemes': {
          'saved': {'cardColor': stale},
        },
        'personalColors75': {
          'local': {'surface': stale},
        },
      };
      const channels = [
        'accent',
        'derived',
        'sent',
        'received',
        'surfaceColor',
        'font',
        'cardColor',
        'cardInk',
        'rimColor',
        'sentRim',
        'headTone',
      ];
      String saved = '';
      final prefs = Preferences((json) async {
        saved = json;
      }, {});
      prefs.options.addAll(protected);
      final palettes = <int>{};
      for (final style in AppStyle.choices) {
        prefs.options.addAll({for (final k in channels) k: stale});
        style.apply(prefs);
        await prefs.pending;
        final stored = Preferences((_) async {}, jsonDecode(saved));
        final fresh = Preferences((_) async {}, {});
        style.apply(fresh);
        for (final p in [prefs, stored]) {
          expect(AppStyle.selected(p), style);
          for (final k in channels) {
            expect(p.options[k], isNull, reason: '${style.name} $k');
          }
          for (final k in protected.keys) {
            expect(p.options[k], protected[k]);
          }
          final theme = p.theme(Brightness.dark);
          expect(
            theme.colorScheme,
            fresh.theme(Brightness.dark).colorScheme,
            reason: style.name,
          );
          palettes.add(
            theme.scaffoldBackgroundColor.toARGB32() ^
                theme.colorScheme.primary.toARGB32() ^
                theme.chipTheme.backgroundColor!.toARGB32(),
          );
        }
      }
      expect(palettes, hasLength(24));
    },
  );
  test('Changing styles with a full cover preserves background, auto mode and controls', () {
    final p = Preferences((_) async {}, {});
    for (final auto in [true, false]) {
      for (final cover in specialSkins.where((s) => s.full).take(4)) {
        p.selectSkin(cover);
        for (final style in AppStyle.choices) {
          p.options.addAll({
            'auto': auto,
            'cardColor': 0xffee2299,
            'sent': 0xffee2299,
            'glassTransparency': 17,
            'rimWidth': 2.0,
          });
          style.apply(p);
          expect(p.skin.key, cover.key);
          expect(p.options['auto'], auto);
          expect(p.options['cardColor'], isNull);
          expect(p.options['sent'], isNull);
          expect(p.options['rimWidth'], 2);
          expect(p.options['glassTransparency'], 17);
        }
      }
    }
  });
}
