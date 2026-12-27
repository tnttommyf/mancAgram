import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/designs.dart';
import 'package:image/image.dart' as img;

void main() {
  test('Only public decorations, valid images and no bundled personal theme', () {
    final files = Directory('assets/scenes').listSync().whereType<File>();
    expect(files.length, 112);
    for (final skin in specialSkins) {
      if (skin.portrait) {
        final art = img.decodeImage(
          File(
            'assets/scenes/${skin.art}-full.${skin.cover20 && skin.originalHeight == null ? 'webp' : 'jpg'}',
          ).readAsBytesSync(),
        )!;
        expect(
          art.width,
          greaterThanOrEqualTo(skin.originalHeight != null ? 832 : 941),
        );
        expect(art.height, greaterThanOrEqualTo(1536));
        continue;
      }
      for (final part
          in skin.full
              ? ["full.webp"]
              : skin.art!.startsWith('f')
              ? ['top.webp', 'base.webp']
              : ['top.png', 'base.jpg']) {
        final file = File('assets/scenes/${skin.art}-$part');
        if (skin.local) {
          expect(file.existsSync(), false);
          continue;
        }
        final image = img.decodeImage(file.readAsBytesSync())!;
        expect(
          image.width,
          skin.full
              ? (skin.art == 'f16' ? 800 : 799)
              : part.endsWith('webp')
              ? (part.startsWith('top') ? 490 : 795)
              : 941,
        );
        expect(image.height, skin.full ? 1420 : lessThan(500));
      }
    }
  });
  test('Local theme combination survives restart, leaves folders and bubbles alone', () async {
    String saved = '';
    final p = Preferences((json) async {
      saved = json;
    }, {});
    expect(p.skin.name, 'Royal Glass');
    expect(standardSkins.length, 10);
    expect(specialSkins.length, 94);
    p.add('Custom')
      ..toggleMember(8)
      ..pins.add(8);
    p.set('banner', 'custom');
    p.set('accent', 0xff212332);
    p.set('bubble', 'Classic');
    p.selectSkin(specialSkins.first);
    p.saveDesign('My first');
    p.set('bubble', 'Metallic 3D');
    p.set('accent', 0xff99ff11);
    p.selectSkin(standardSkins.last);
    p.restoreDesign(p.savedDesigns.single);
    await p.pending;
    final restored = Preferences((_) async {}, jsonDecode(saved));
    expect(restored.skin.name, 'Boxing');
    expect(restored.options['accent'], 0xff212332);
    expect(restored.options['bubble'], 'Metallic 3D');
    expect(restored.banner, 'custom');
    expect(restored.folders[2].pins, [8]);
    restored.saveDesign('Second', old: 'My first');
    expect(restored.savedDesigns.single['name'], 'Second');
    restored.removeDesign('Second');
    expect(restored.savedDesigns, isEmpty);
    expect(Preferences((_) async {}, {}).savedDesigns, isEmpty);
  });
  test('Private import extracts local bands, no metadata or centre rows', () {
    final source = img.Image(width: 20, height: 100);
    source.setPixelRgb(3, 49, 255, 255, 255);
    final bytes = img.encodePng(source);
    for (final band in [(0.0, .2), (.7, .9)]) {
      final part = img.decodeImage(raster((bytes, band.$1, band.$2)))!;
      expect(part.height, 20);
      expect(part.getPixel(3, 10).r, 0);
    }
  });
  testWidgets(
    'Real home renders all themes without changing chats or creating folders',
    (t) async {
      final s = Session(0)
        ..me = {'id': 5, 'first_name': 'Test'}
        ..state = 'Ready';
      s.chats[13] = {
        'id': 13,
        'title': 'Entry',
        'unread_count': 0,
        'positions': [
          {
            'list': {'@type': 'chatListMain'},
            'order': '10',
          },
        ],
      };
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      t.view.physicalSize = const Size(320, 670);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final skin in [...standardSkins, ...specialSkins]) {
        if (skin.local) {
          expect(s.preferences.hasPrivate, false);
          continue;
        }
        s.preferences.selectSkin(skin);
        for (final brightness in Brightness.values) {
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences.theme(brightness),
              home: const app.Home(),
            ),
          );
          await t.pumpAndSettle();
          expect(find.text('Entry'), findsOneWidget);
          expect(find.byType(NavigationDestination), findsNWidgets(4));
          expect(s.preferences.folders.length, 3);
          expect(t.takeException(), isNull);
        }
      }
    },
  );
  testWidgets(
    'Special design requires preview confirmation and private import is gated',
    (t) async {
      final s = Session(0);
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(home: DesignPicker(s.preferences, 0, start: 1)),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('Lisa · local'), findsOneWidget);
      await t.ensureVisible(find.text('TNT Fury'));
      await t.pumpAndSettle();
      await t.tap(find.text('TNT Fury'));
      await t.pumpAndSettle();
      expect(s.preferences.skin.name, isNot('TNT Fury'));
      await t.pageBack();
      await t.pumpAndSettle();
      expect(s.preferences.skin.name, isNot('TNT Fury'));
      await t.tap(find.text('TNT Fury'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('gallery.apply')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('gallery.apply')));
      await t.pumpAndSettle();
      expect(s.preferences.skin.name, 'TNT Fury');
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
