import 'dart:io';

import 'package:mancagram/skins.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/catalog.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/cover_motion.dart';
import 'package:mancagram/effect_library.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/world.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Archived chat releases only the stale main pin', () async {
    final s = TestSession();
    addTearDown(s.events.close);
    final f = s.preferences.folders.firstWhere((v) => v.key == 'all');
    f.pins.addAll([1, 2, 3]);
    s.api = Telegram((r) async {
      expect(r['@type'], 'getChat');
      return {
        'id': 2,
        'positions': [
          {
            'list': {'@type': 'chatListArchive'},
            'is_pinned': true,
          },
        ],
      };
    });
    await s.chatFolders.unpin(f, 2);
    expect(f.pins, [1, 3]);
  });
  test('Use only the article’s approved HTTPS fallback', () {
    Widget? child(bool allowed) => (articlePreview({
      'image': ' ',
      'fullTextAllowed': allowed,
      'articleImages': ['http://example.org/a', 'https://example.org/b'],
    }) as ConstrainedBox).child;
    expect(child(true), isA<Image>());
    expect(child(false), isNot(isA<Image>()));
  });
  test('Published effects survive reloading the offline catalogue', () async {
    final folder = await Directory.systemTemp.createTemp('effects54');
    addTearDown(() => folder.delete(recursive: true));
    final db = DesignCatalog()..root = folder;
    for (final kind in effectKinds.keys) {
      final Json row = {
        'id': kind == 'orb' ? 'a' * 32 : 'b' * 32,
        'rev': 'c' * 32,
        'name': 'Ice',
        'category': 'Glass',
        'kind': kind,
        'state': 'live',
      };
      final key = catalogKey(row);
      expect(validItem(row), isTrue);
      await File('assets/motion/46.webp').copy(db.file(key).path);
      await db.install(row);
      final restored = DesignCatalog();
      await restored.start(folder);
      expect(restored.saved[key], row);
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Owner previews and published categories on $platform', (
      t,
    ) async {
      final s = TestSession();
      addTearDown(s.events.close);
      final old = catalog.items;
      addTearDown(() => catalog.items = old);
      catalog.items = [
        for (final kind in effectKinds.keys)
          {
            'id': kind == 'orb' ? 'a' * 32 : 'b' * 32,
            'rev': 'c' * 32,
            'name': 'Ice',
            'kind': kind,
            'category': 'Frost',
            'state': 'live',
          },
        {
          'name': 'Hidden',
          'kind': 'orb',
          'category': 'Draft',
          'state': 'draft',
        },
      ];
      final image = MemoryImage(
        File('assets/motion/46.webp').readAsBytesSync(),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: ListView(
              children: [
                for (final kind in effectKinds.keys)
                  EffectSample(s.preferences, kind, image),
                LibraryEffects(s.preferences),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(CoverMotion), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await t.tap(find.text('3D-Seifenblasen & Animationen'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('3D-Seifenblasen · Frost'), findsOneWidget);
      expect(find.text('Animationen · Frost'), findsNothing);
      expect(find.text('Ice'), findsOneWidget);
      expect(find.textContaining('Draft'), findsNothing);
      expect(t.takeException(), isNull);
    });
    testWidgets('Hide only the empty composer mic on $platform', (t) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..api = Telegram((r) async => {});
      addTearDown(s.events.close);
      final input = TextEditingController();
      addTearDown(input.dispose);
      int sent = 0;
      Future<void> render() => t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: Composer(
              s,
              {
                'id': 2,
                'type': {'@type': 'chatTypePrivate', 'user_id': 2},
                'permissions': {'can_send_voice_notes': true},
              },
              input,
              () => sent++,
              false,
              null,
              (_) {},
            ),
          ),
        ),
      );
      await render();
      expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
      final w = t.getSize(find.byType(EditableText)).width;
      s.preferences.options['showVoiceButton'] = false;
      await render();
      expect(find.byIcon(Icons.mic_rounded), findsNothing);
      expect(t.getSize(find.byType(EditableText)).width, greaterThan(w));
      input.text = 'Hallo';
      await t.pump();
      await t.tap(find.byIcon(Icons.send_rounded));
      expect(sent, 1);
    });
    testWidgets(
      'Profile palette and app bubble overrides remain separate on $platform',
      (t) async {
        final s = TestSession();
        addTearDown(s.events.close);
        final p = s.preferences;
        p.options.addAll({'sent': 0xff112233, 'received': 0xffaabbcc});
        final style = profileStyle(p, Brightness.dark)..['skin'] = 'demo54';
        final Json tones = bundledEntry(p.skin, {})['style'];
        tones.addAll({'incoming': 0x123456, 'outgoing': 0xabcdef});
        catalog.skins['demo54'] = PublishedSkin('Demo', 'demo54', tones, null);
        addTearDown(() => catalog.skins.remove('demo54'));
        List<int> colors(BuildContext c) => [
          for (final own in [true, false]) bubbleColor(c, p, own).toARGB32(),
        ];
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: Builder(
              builder: (c) {
                expect(colors(c), [0xff112233, 0xffaabbcc]);
                return styledProfile(
                  style,
                  Builder(
                    builder: (sc) {
                      expect(colors(sc), [0xffabcdef, 0xff123456]);
                      return const SizedBox();
                    },
                  ),
                );
              },
            ),
          ),
        );
        expect(p.options['received'], 0xffaabbcc);
      },
    );
    testWidgets('One motion active after replacing an upload on $platform', (
      t,
    ) async {
      final s = TestSession();
      addTearDown(s.events.close);
      final p = s.preferences;
      final cfg = uploadedMotion({
        'ids': [1, 2],
        'tuning': {
          '1': {'count': 15},
        },
      }, 'demo');
      expect(activeMotion(cfg, p.skin, Colors.blue), [uploadedMotionId]);
      p.options['coverMotion'] = cfg;
      t.view.physicalSize = const Size(460, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: MotionSettings(p),
        ),
      );
      await t.tap(find.byType(ExpansionTile));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(ExpansionTile), findsOneWidget);
      final first = find.byType(Checkbox).first;
      final checkbox = t.widget<Checkbox>(first);
      checkbox.onChanged!(true);
      await t.pump();
      t.widget<Checkbox>(find.byType(Checkbox).at(1)).onChanged!(true);
      await t.pump();
      expect(t.widget<Checkbox>(first).value, false);
      expect(t.widget<Checkbox>(find.byType(Checkbox).at(1)).value, true);
    });
  }
}
