import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';

void main() {
  test(
    'All app styles preserve complete independent account snapshots',
    () async {
      for (final style in AppStyle.values) {
        late String disk;
        final p = Preferences((json) async {
          disk = json;
        }, {});
        style.apply(p);
        final values = <String, dynamic>{
          'wallpaper': 'custom.jpg',
          'listArt': 'other.jpg',
          'wallpaperBrightness': 84,
          'bubbleTextScale': 106,
          'cardGap': 12,
          'cardRimColor': 432,
          'headerNameSize': 19,
          'headerTransparency': 45,
          'glassTransparency': 40,
          'uiTypeface': 'Roboto',
          'localDesign74': 'a.jpg',
          'localDesignBase74': p.rawSkin.key,
          'personalColors75': {
            'a.jpg': {'accent': 36},
            'b.jpg': {'accent': 18},
          },
          'coverMotion': {
            'enabled': true,
            'ids': [1, 2],
          },
          'effects37': {'value': 53},
          'scheme': {'accent': 23},
          'rimWidth': 2.0,
          'sent': 29,
          'received': 30,
          'surfaceFrost': 60,
          'displayScale': 110,
          'catalogBubble': 'cloud',
          'manualColors41-sent': {'sent': 34},
        };
        p.options.addAll(values);
        final expected = jsonDecode(jsonEncode(values)) as Map;
        p.saveCombination('First');
        p.options['coverMotion']['ids'].clear();
        p.options['personalColors75']['a.jpg']['accent'] = 77;
        p.options['sent'] = 52;
        p.selectSkin(specialSkins.first);
        p.saveCombination('Second');
        final second = jsonEncode(p.savedDesigns.first);
        p.renameCombination('First', 'Saved');
        await p.pending;
        final q = Preferences((_) async {}, jsonDecode(disk));
        final unrelated = {
          'publicLook39': {'skin': 'Pink'},
          'roomOverrides-1': {'sent': 81},
          'groupSkin--8': 'Graphite',
          'showNames': false,
          'specialFavorites': ['builtin-x'],
          'personalColors75': {
            'b.jpg': {'accent': 18},
          },
        };
        q.options.addAll(unrelated);
        q.options['rimColor'] = 32;
        q.restoreDesign(q.savedDesigns.last);
        expect(q.options.containsKey('rimColor'), false);
        expect(AppStyle.selected(q), style);
        for (final k in expected.keys) {
          expect(q.options[k], expected[k], reason: k);
        }
        for (final k in unrelated.keys.where((v) => v != 'personalColors75')) {
          expect(q.options[k], unrelated[k]);
        }
        q.options['coverMotion']['ids'].clear();
        expect(q.savedDesigns.last['coverMotion']['ids'], [1, 2]);
        expect(jsonEncode(q.savedDesigns.first), second);
        q.restoreDesign(q.savedDesigns.first);
        expect(q.skin.key, specialSkins.first.key);
        q.removeDesign('Saved');
        expect(q.savedDesigns.single['name'], 'Second');
      }
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'star, direct gallery, preview, cancel, apply and rename $platform',
      (t) async {
        final s = Session(0);
        final p = s.preferences;
        p.options['cardGap'] = 7;
        p.options['specialFavorites'] = ['builtin-${specialSkins.first.art}'];
        await t.pumpWidget(MaterialApp(home: DesignMenu(s)));
        await t.pumpAndSettle();
        expect(
          t.getTopLeft(find.text('Save current design')).dy,
          greaterThan(t.getTopLeft(find.text('App designs')).dy),
        );
        await t.tap(find.text('Save current design'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), 'First');
        await t.tap(find.text('OK'));
        await t.pumpAndSettle();
        expect(p.savedDesigns.single['name'], 'First');
        p.set('cardGap', 12);
        await t.tap(find.text('App designs'));
        await t.pumpAndSettle();
        await t.tap(find.text('My Designs'));
        await t.pumpAndSettle();
        expect(find.byType(MySchemes), findsOneWidget);
        expect(find.text('Gespeicherte Kombinationen'), findsNothing);
        expect(
          find.byKey(ValueKey('builtin-${specialSkins.first.art}')),
          findsOneWidget,
        );
        for (final button in ['Cancel', 'Apply']) {
          await t.tap(find.text('First'));
          await t.pumpAndSettle();
          expect(find.byType(StylePreview), findsOneWidget);
          expect(p.options['cardGap'], 12);
          await t.tap(find.byTooltip(button));
          await t.pumpAndSettle();
        }
        expect(p.options['cardGap'], 7);
        await t.tap(find.byTooltip('Rename'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), 'New');
        await t.tap(find.text('OK'));
        await t.pumpAndSettle();
        expect(p.savedDesigns.single['name'], 'New');
        expect(p.savedDesigns.single['cardGap'], 7);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}
