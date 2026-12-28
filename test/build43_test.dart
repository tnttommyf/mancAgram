import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/motif.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'Switch from actual special gallery, then apply only selected parts $platform',
      (t) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        t.view.physicalSize = const Size(375, 780);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        String stored = '';
        final s = Session(0)
          ..me = {'id': 8}
          ..preferences = Preferences((json) async {
            stored = json;
          }, {});
        final p = s.preferences, o = p.options;
        const purple = 0xff9944dd;
        o.addAll({
          'skin': 'Galaxy Moon',
          'list': purple,
          'rimColor': purple,
          'cardRimColor': purple,
          'cardColor': purple,
          'cardInk': purple,
          'orbColor': purple,
          'linkColor': purple,
          'sent': purple,
          'received': purple,
          'rimWidth': 2.0,
          'scheme': {
            for (final k in [
              'background',
              'surface',
              'accent',
              'border',
              'muted',
            ])
              k: purple,
          },
          'roomOverrides-2': {
            'sent': purple,
            'receivedRim': purple,
            'sentRadius': 23,
            'wallpaper': 'solid',
          },
          'groupSkin--8': 'Galaxy Moon',
          'privateSkin-2': 'Galaxy Moon',
          'roomOverrides--8': {'sent': purple},
          'blitzLayers--8': {
            'layers': {
              'bubble': {
                'locked': true,
                'value': {'sent': purple},
              },
              'special': {
                'locked': true,
                'value': {'key': 'Galaxy Moon'},
              },
            },
          },
        });
        await t.pumpWidget(
          ListenableBuilder(
            listenable: p,
            builder: (c, _) => MaterialApp(
              theme: p.theme(Brightness.dark),
              themeAnimationDuration: Duration.zero,
              home: DesignMenu(s, sectionId: 1),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Special Designs'));
        await t.pumpAndSettle();
        await t.tap(find.text('Sunflower').first);
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('gallery.apply')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('gallery.apply')));
        await t.pumpAndSettle();
        expect(o['skin'], 'Galaxy Moon');
        await t.tap(find.text('Komplettes Design übernehmen'));
        await t.pumpAndSettle();
        // Another save can finish while the animation dialog is visible.
        p.set('publicLook39', <String,dynamic>{'skin':'Boxing'});
        await t.tap(find.text('Nein, ohne Animationen übernehmen'));
        await t.pumpAndSettle();
        expect(find.text('Zuordnung'), findsNothing);
        expect(p.skin.name, 'Sunflower');
        expect(o['publicLook39'], {'skin':'Boxing'});
        expect(p.skin, isNot(isA<SchemeSkin>()));
        expect(trimOf(p).color, Motif.of(p.skin, true)!.accent);
        expect(o['rimWidth'], 2);
        expect(o['privateSkin-2'], isNull);
        expect(o['groupSkin--8'], 'Galaxy Moon');
        expect(p.forChat(-8).options['sent'], purple);
        expect(p.forChat(2).options['sentRadius'], 23);
        expect(p.forChat(2).options['wallpaperAuto'], true);
        for (final k in [
          'list',
          'sent',
          'received',
          'receivedRim',
          'linkColor',
          'orbColor',
          'cardColor',
          'cardRimColor',
          'cardInk',
          'rimColor',
        ]) {
          expect(p.forChat(2).options[k], isNull, reason: k);
        }
        final restored = Preferences((_) async {}, jsonDecode(stored));
        expect(restored.skin.key, p.skin.key);
        expect(trimOf(restored), trimOf(p));
        o.addAll({
          'cardColor': purple,
          'rimColor': purple,
          'sent': purple,
          'linkColor': purple,
        });
        final future = pickAssignment(
          t.element(find.byType(DesignMenu)),
          s,
          'special',
          value: {'key': 'Pink Neon Love'},
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Individuell übernehmen'));
        await t.pumpAndSettle();
        await t.tap(find.text('Chatkarten'));
        await t.tap(find.text('Sprechblasen & 3D-Seifenblasen'));
        await t.pumpAndSettle();
        await t.tap(find.text('Übernehmen'));
        await t.pumpAndSettle();
        await t.tap(find.text('Nein, ohne Animationen übernehmen'));
        await t.pumpAndSettle();
        expect(await future, isTrue);
        expect(p.skin.name, 'Pink Neon Love');
        expect(o['sent'], purple);
        expect(o['cardColor'], purple);
        expect(o['rimColor'], isNull);
        expect(o['linkColor'], isNull);
        expect(t.takeException(), isNull);
      },
    );
  }
}
