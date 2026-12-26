import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/news21.dart';
import 'package:mancagram/news_images.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

void main() {
  final disk = <int, String>{};
  Session account(int id, int peer) {
    final s = Session(id)
      ..me = {'id': id}
      ..state = 'Ready'
      ..api = Telegram((_) async => fail('Unexpected network request'))
      ..preferences = Preferences((json) async {
        disk[id] = json;
      }, jsonDecode(disk[id] ?? '{}'));
    s.chats[peer] = {
      'id': peer,
      'type': {'@type': 'chatTypePrivate', 'user_id': peer},
    };
    return s;
  }

  setUp(disk.clear);
  test(
    'Opposite sides of one private chat keep their own palettes across reload',
    () async {
      final a = account(1, 2), b = account(2, 1);
      a.preferences
        ..selectSkin(standardSkins.first)
        ..set('privateSkin-2', standardSkins.last.name)
        ..set('roomOverrides-2', {
          'wallpaper': null,
          'skin': 'obsolete',
          'sent': 123,
          'edge': true,
          'sentOpacity': 60,
        });
      b.preferences
        ..selectSkin(standardSkins.last)
        ..setPrivateDesign(1, standardSkins[1].name);
      b.preferences.forChat(1)
        ..set('wallpaper', 'solid')
        ..set('sent', 321)
        ..set('edge', false)
        ..set('sentOpacity', 40);
      await Future.wait([a.preferences.pending, b.preferences.pending]);
      final x = account(1, 2), y = account(2, 1);
      expect(assigned(x, 2), isNull);
      expect(x.preferences.forChat(2).skin, standardSkins.first);
      expect(assigned(y, 1), standardSkins[1]);
      expect(x.preferences.overridesFor(2), {
        'wallpaper': null,
        'sent': 123,
        'edge': true,
        'sentOpacity': 60,
      });
      expect(y.preferences.overridesFor(1), {
        'wallpaper': 'solid',
        'sent': 321,
        'edge': false,
        'sentOpacity': 40,
      });
      x.preferences.setPrivateDesign(2, standardSkins[2].name);
      expect(assigned(x, 2), standardSkins[2]);
      expect(assigned(y, 1), standardSkins[1]);
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Only Save commits the exclusive chat choices on $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(390, 1320);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final s = account(1, 2);
      s.preferences.options.addAll({
        'sent': 123,
        'privateSkin-2': standardSkins.last.name,
        'roomOverrides-2': {
          'wallpaper': 'solid',
          'wallpaperTint': 322,
          'bubble': 'Standard',
        },
      });
      final before = cloneOptions(s.preferences.options);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.light)
              .copyWith(platform: platform),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => designEdit(
                c,
                s,
                (d) => PaperPicker(d, PaperArea.chat, chatId: 2),
                room: 2,
              ),
              child: const Text('edit'),
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Finder choice(int i) => find.byKey(ValueKey('bubble-choice-$i'));
      void check(int i) {
        expect(
          find.descendant(
            of: choice(i),
            matching: find.byIcon(Icons.radio_button_checked),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(2));
      }

      await tap(find.text('edit'));
      final draft = t.state<DesignEditor>(find.byType(DesignStage)).s;
      check(0);
      await tap(choice(1));
      check(1);
      expect(draft.preferences.forChat(2).options['sent'], isNull);
      await tap(choice(2));
      expect(find.byType(BubbleSettings), findsOneWidget);
      await t.ensureVisible(find.byKey(const ValueKey('Transparenz')));
      await t.pumpAndSettle();
      await t.drag(
        find.byKey(const ValueKey('Transparenz')),
        const Offset(85, 0),
      );
      await t.pumpAndSettle();
      await tap(find.byIcon(Icons.check).last);
      check(2);
      expect(draft.preferences.forChat(2).options['sentRadius'], isNotNull);
      await tap(choice(0));
      check(0);
      expect(draft.preferences.overridesFor(2), before['roomOverrides-2']);
      await tap(
        find.textContaining(
          RegExp('Use current design|Automatisch vom Design'),
        ),
      );
      expect(assigned(draft, 2), standardSkins.last);
      expect(s.preferences.options, before);
      await tap(find.textContaining(RegExp('^Save\$|^Speichern\$')));
      final restored = account(1, 2);
      expect(assigned(restored, 2), standardSkins.last);
      expect(restored.preferences.overridesFor(2), {
        'wallpaper': 'solid',
        'wallpaperTint': 322,
        'wallpaperAuto': true,
        'bubble': 'Standard',
      });
      expect(restored.preferences.forChat(2).options['sent'], 123);
    });
  }
  test('RSS media, embedded photos, trusted CDN and bounded page fallback', () async {
    const page = 'https://www.bbc.com/sport/article',
        image = 'https://ichef.bbci.co.uk/photo.jpg';
    for (final tag in [
      '<media:thumbnail url="$image"/>',
      '<enclosure type="image/jpeg" url="$image"/>',
      '<content:encoded><![CDATA[<img src="$image">]]></content:encoded>',
    ]) {
      final rows = press(
        'BBC Sport',
        '<rss xmlns:media="a" xmlns:content="b"><item><title>A</title><link>$page</link><pubDate>Tue, 01 Jan 2019 00:00:00 GMT</pubDate>$tag</item></rss>',
        false,
      );
      expect(rows.single['image'], image);
    }
    for (final url in [
      'http://ichef.bbci.co.uk/x',
      'https://ichef.bbci.co.uk.invalid/test',
      'https://127.0.0.1/x',
      'https://www.bbc.com/default.jpg',
      'https://www.bbc.com:81/image',
    ]) {
      expect(previewUrl(Uri.parse(page), url), isNull);
    }
    int requests = 0;
    final cache = PreviewCache(
      (_) async => '<meta property="og:image" content="$image">',
      download: (u) async {
        requests++;
        if (u != image) throw const FormatException();
        return [255, 216, ...List.filled(10, 0)];
      },
    );
    final photos = await Future.wait(
      List.generate(3, (_) => cache.get(page, '/broken.jpg')),
    );
    expect(photos.every((v) => v != null), isTrue);
    await cache.get(page, '/broken.jpg');
    expect(requests, 2);
  });
  testWidgets('No source photo shows neutral topic art', (t) async {
    final cache = PreviewCache((_) async => '');
    await t.pumpWidget(
      MaterialApp(
        home: MagazinePhoto(
          'https://www.gov.uk/a',
          null,
          cache,
          lead: true,
          crime: true,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.fingerprint), findsOneWidget);
  });
}
