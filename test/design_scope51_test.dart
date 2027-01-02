import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/layers.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    String saved = '';
    Session setup(WidgetTester t) {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      return Session(0)
        ..me = {'id': 1}
        ..state = 'Ready'
        ..preferences = Preferences(
          (json) async {
            saved = json;
          },
          {
            'options': <String, dynamic>{
              'skin': 'Galaxy Moon',
              'groupSkin--8': 'Sunflower',
              'privateSkin-3': 'Boxing',
              'publicLook39': <String, dynamic>{'skin': 'Boxing'},
              'roomOverrides--9': <String, dynamic>{'sentWidth': 2},
            },
          },
        );
    }

    Preferences restore() => Preferences((_) async {}, jsonDecode(saved));
    void isolated(Preferences p) {
      expect(p.options['groupSkin--8'], 'Sunflower');
      expect(p.options['privateSkin-3'], 'Boxing');
      expect(p.options['publicLook39'], {'skin': 'Boxing'});
      expect(p.options['roomOverrides--9'], {'sentWidth': 2});
    }

    testWidgets('Confirm standard from special and restore $platform', (
      t,
    ) async {
      final s = setup(t), p = s.preferences;
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: DesignMenu(s, sectionId: 1),
        ),
      );
      await t.tap(find.text('Set standard designs'));
      await t.pumpAndSettle();
      final tile = find.byWidgetPredicate(
        (w) => w is GalleryTile && w.name == standardSkins.first.name,
      );
      await t.scrollUntilVisible(
        tile,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      // Center the item after both scroll positions have settled.
      await Scrollable.ensureVisible(t.element(tile), alignment: .5);
      await t.pumpAndSettle();
      expect(tile.hitTestable(), findsOneWidget);
      final key = t.widget<GalleryTile>(tile).name;
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.text('Design übernehmen und speichern?'), findsOneWidget);
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(p.skin.key, 'Galaxy Moon');
      await t.tap(tile);
      await t.pumpAndSettle();
      await t.tap(find.text('Ja'));
      await t.pumpAndSettle();
      expect(p.skin.key, key);
      expect(restore().skin.key, key);
      isolated(restore());
    });
    testWidgets('Explicit Graphite reset preserves assignments $platform', (
      t,
    ) async {
      final s = setup(t), p = s.preferences;
      p.options['scheme'] = schemeFor(standardSkins.first);
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: DesignMenu(s, sectionId: 1),
        ),
      );
      await t.tap(find.text('Reset to default design'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(p.rawSkin.key, 'Galaxy Moon');
      await t.tap(find.text('Reset to default design'));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(p.skin.key, 'Graphite');
      expect(restore().skin.key, 'Graphite');
      isolated(restore());
    });

    testWidgets('Custom standard palette from special $platform', (t) async {
      final s = setup(t), p = s.preferences;
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: const Scaffold(),
        ),
      );
      final colors = schemeFor(standardSkins.first)..['accent'] = 0xffabcdef;
      await assignLayer(
        t.element(find.byType(Scaffold)),
        s,
        'colors',
        colors,
        null,
      );
      await p.pending;
      expect(restore().skin.art, isNull);
      expect(restore().skin.accent, 0xffabcdef);
      isolated(restore());
    });
    testWidgets(
      'Group automatic colors survive inherited manual setting $platform',
      (t) async {
        final s = setup(t), p = s.preferences;
        p.options.addAll({'received': 0xff888888, 'sent': 0xffaaaaaa});
        final room = p.forChat(-8);
        await t.pumpWidget(
          MaterialApp(
            theme: p
                .theme(Brightness.dark, previewSkin: assigned(s, -8))
                .copyWith(platform: platform),
            home: BubbleSettings(room, skin: assigned(s, -8)),
          ),
        );
        await t.tap(find.text('Empfangen'));
        await t.pumpAndSettle();
        await t.tap(find.text('Dem Design anpassen'));
        await t.pumpAndSettle();
        expect(room.options['received'], isNull);
        await p.pending;
        expect(restore().forChat(-8).options['received'], isNull);
        expect(restore().forChat(-9).options['received'], 0xff888888);
        expect(restore().forChat(-8).options['sent'], 0xffaaaaaa);
        isolated(restore());
      },
    );

    testWidgets('Assigned group bubble live, save, reopen $platform', (
      t,
    ) async {
      final s = setup(t), p = s.preferences;
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: const Scaffold(),
        ),
      );
      designEdit(
        t.element(find.byType(Scaffold)),
        s,
        (d) => BubbleSettings(d.preferences.forChat(-8), skin: assigned(d, -8)),
        room: -8,
      );
      await t.pumpAndSettle();
      for (final key in ['Transparenz', 'bubbleTextScale']) {
        final slider = find.byKey(ValueKey(key));
        t.widget<Slider>(slider).onChanged!(key == 'Transparenz' ? 42 : 126);
        await t.pumpAndSettle();
      }
      final preview = t.widget<Bubble>(find.byType(Bubble).last);
      expect(preview.prefs.options['sentOpacity'], closeTo(.58, .001));
      expect(chatTextScale(preview.prefs), 126);
      expect(p.options['roomOverrides--8'], isNull);
      await t.scrollUntilVisible(
        find.text('Save'),
        190,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      final restored = restore();
      isolated(restored);
      expect(restored.forChat(-8).options['sentOpacity'], closeTo(.58, .001));
      expect(chatTextScale(restored.forChat(-8)), 126);
      expect(chatTextScale(restored), 100);
      expect(chatTextScale(restored.forChat(-9)), 100);
    });
  }
}
