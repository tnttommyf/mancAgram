import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/gallery.dart';
import 'package:mancagram/chat_options.dart';
import 'package:mancagram/gif_search.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/sounds.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Only retired assignments are removed', () async {
    final p = Preferences((_) async {}, {
      'options': <String, dynamic>{
        'skin': 'Crystal Glass',
        'privateSkin-5': 'Liquid Silver',
        'groupSkin--8': 'Mystic Wolves',
        'soft': true,
        'savedDesigns': [
          <String, dynamic>{'name': 'Test', 'skin': 'White Rose'},
        ],
      },
    });
    await p.pending;
    expect(p.skin.name, 'Manchester Luxury');
    expect(p.options.containsKey('privateSkin-5'), false);
    expect(p.options['groupSkin--8'], 'Mystic Wolves');
    expect(p.options['soft'], true);
    expect(p.options['savedDesigns'][0]['name'], 'Test');
    expect(specialSkins.where((x) => x.luxuryArt).length, 3);
    expect(specialSkins.map((e) => e.name).toSet().length, specialSkins.length);
  });
  test('Short WAVs are available on both platforms', () {
    for (final name in toneNames.skip(1)) {
      final bytes = File('assets/tones/$name.wav').readAsBytesSync();
      expect(
        bytes,
        File('android/app/src/main/res/raw/$name.wav').readAsBytesSync(),
      );
      expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
    }
  });
  testWidgets('Tone preview toggle, timeout and disposal', (t) async {
    final methods = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(bridge, (r) async {
      methods.add(r.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
    await t.pumpWidget(const MaterialApp(home: SoundScope(SizedBox())));
    await previewSound('pearl');
    await previewSound('pearl');
    expect(methods, ['tone', 'stopTone']);
    await previewSound('ring');
    await t.pump(const Duration(seconds: 2));
    expect(playingTone.value, null);
    await previewSound('echo');
    await t.pumpWidget(const SizedBox());
    expect(methods.last, 'stopTone');
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    Future<void> size(WidgetTester t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
    }

    testWidgets('$platform dropdown stays above chat and closes', (t) async {
      await size(t);
      final s = TestSession();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: Builder(
              builder: (c) => IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () => chatDropdown(c, s, {
                  'id': 2,
                  'title': 'Test',
                  'type': {'@type': 'chatTypePrivate'},
                }, false),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.byIcon(Icons.more_vert));
      await t.pumpAndSettle();
      expect(find.text('Change background'), findsOneWidget);
      expect(find.byIcon(Icons.more_vert), findsOneWidget);
      await t.tapAt(const Offset(340, 690));
      await t.pumpAndSettle();
      expect(find.text('Change background'), findsNothing);
    });
    testWidgets(
      '$platform viewer expands, retains full area after toggle and dismisses downward',
      (t) async {
        await size(t);
        final s = TestSession();
        s.api = Telegram(
          (r) async => {
            'local': {
              'is_downloading_completed': true,
              'path': 'assets/scenes/f33-full.jpg',
            },
          },
        );
        expect(
          best({
            'sizes': [
              <String, dynamic>{
                'width': 1500,
                'height': 1000,
                'photo': <String, dynamic>{'id': 5},
              },
              <String, dynamic>{
                'width': 50,
                'height': 30,
                'photo': <String, dynamic>{'id': 1},
              },
            ],
          })?['id'],
          5,
        );
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () => gallery(c, s, [
                    {
                      'big': {'id': 5},
                      'small': {'id': 1},
                    },
                    {
                      'big': {'id': 9},
                    },
                  ]),
                  child: const Text('Photo'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Photo'));
        await t.pumpAndSettle();
        expect(t.getSize(find.byType(PageView)), const Size(375, 812));
        expect(t.getCenter(find.byType(Image)), const Offset(187.5, 406));
        expect(t.getSize(find.byType(Image)), const Size(375, 812));
        expect(t.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
        await t.dragFrom(const Offset(321, 340), const Offset(-290, 0));
        await t.pumpAndSettle();
        expect(t.widget<PageView>(find.byType(PageView)).controller!.page, 1);
        await t.tapAt(const Offset(120, 390));
        await t.pump(const Duration(milliseconds: 500));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.close), findsNothing);
        expect(t.getSize(find.byType(PageView)), const Size(375, 812));
        await t.dragFrom(const Offset(124, 330), const Offset(0, 170));
        await t.pumpAndSettle();
        expect(find.text('Photo'), findsOneWidget);
      },
    );
    testWidgets(
      '$platform Notiert requests Telegram bot, sends once and closes panel',
      (t) async {
        await size(t);
        final calls = <Json>[];
        final s = TestSession();
        s.api = Telegram((r) async {
          calls.add(r);
          return switch (r['@type']) {
            'getOption' => {'value': 'gif'},
            'getSavedAnimations' => {'animations': <Json>[]},
            'searchPublicChat' => {
              'type': {'user_id': 7},
            },
            'getInlineQueryResults' => {
              'inline_query_id': '123',
              'next_offset': '',
              'results': [
                {
                  'id': 'result',
                  'animation': {
                    'animation': {'id': 3},
                    'mime_type': 'image/gif',
                    'width': 10,
                    'height': 20,
                  },
                },
              ],
            },
            'sendInlineQueryResultMessage' => {'id': 5},
            _ => {},
          };
        });
        final input = TextEditingController();
        addTearDown(input.dispose);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: Composer(
                s,
                {
                  'id': 33,
                  'permissions': {'can_send_other_messages': true},
                },
                input,
                () {},
                false,
                null,
                (_) {},
              ),
            ),
          ),
        );
        Future<void> tap(Finder f) async {
          await t.tap(f);
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
          await t.pump();
        }

        await tap(find.byIcon(Icons.sentiment_satisfied_alt));
        await tap(find.text('GIFs'));
        await tap(find.byIcon(Icons.search));
        expect(find.byType(GifSearch), findsOneWidget);
        await t.enterText(find.byType(TextField).last, 'Notiert');
        await t.pump(const Duration(milliseconds: 450));
        await t.pump();
        await tap(find.byKey(const ValueKey('result')));
        await t.pumpAndSettle();
        expect(
          calls.singleWhere(
            (r) => r['@type'] == 'getInlineQueryResults',
          )['query'],
          'Notiert',
        );
        expect(
          calls.singleWhere(
            (r) => r['@type'] == 'sendInlineQueryResultMessage',
          )['query_id'],
          '123',
        );
        expect(find.byType(GifSearch), findsNothing);
        expect(find.byType(Picker), findsNothing);
      },
    );
  }
}
