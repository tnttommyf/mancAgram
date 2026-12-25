import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/opus.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/skins.dart';
import 'package:mancagram/style_picker.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/welcome.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Clock, umlauts and dictionary keywords', () {
    expect(suggestions('UHR').take(3), ['⌚', '⏰', '🕐']);
    expect(suggestions('clock').first, '⏰');
    expect(suggestions('GlÜcklich'), contains('😊'));
    expect(suggestions('apfel'), contains('🍎'));
    expect(suggestions('penguin'), contains('🐧'));
  });
  test('Emoji sequences count as graphemes', () {
    double? size(String t) => emojiSize({
      '@type': 'messageText',
      'text': {'text': t},
    });
    expect(size('👨‍👩‍👧‍👦'), 64);
    expect(size('🇩🇪👋🏽'), 48);
    expect(size('👀 👁️ ⌚ 1️⃣'), 40);
    expect(size('1'), isNull);
    expect(size('text 🔥'), isNull);
    expect(emojiSize({'@type': 'messageAnimatedEmoji', 'emoji': '🔥'}), 64);
  });
  test('Durations for SILK, hybrid, CELT and multiple frame Opus packets', () {
    for (final (toc, n) in [
      (0, 480),
      (8, 960),
      (16, 1920),
      (24, 2880),
      (96, 480),
      (104, 960),
      (128, 120),
      (152, 960),
      (153, 1920),
      (155, 2880),
    ]) {
      expect(packetSamples(Uint8List.fromList([toc, 3])), n);
    }
    expect(
      () => packetSamples(Uint8List.fromList([155, 0])),
      throwsFormatException,
    );
  });
  test(
    'Private, saved and boxing move across custom folders and pins persist',
    () async {
      var raw = '';
      final p = Preferences((json) async {
        raw = json;
      }, {});
      final item = p.add('Music')..pins.add(5);
      p.moveStrip(6, 1);
      p.moveStrip(4, 2);
      p.moveStrip(3, 4);
      await p.pending;
      final restored = Preferences((_) async {}, jsonDecode(raw));
      expect(restored.strip, [
        'all',
        item.key,
        'boxing',
        'saved',
        'private',
        'football',
        'crime',
        'new',
        'archive',
      ]);
      expect(restored.folders[2].pins, [5]);
      expect(restored.folders.first.key, 'all');
      expect(restored.folders.last.key, 'archive');
    },
  );
  testWidgets(
    'Both finishes apply to every group theme without changing the general skin',
    (t) async {
      final s = TestSession();
      expect(groupSkins(s).length, 103);
      final p = s.preferences;
      p.options['skin'] = 'Lisa';
      expect(p.skin.local, false);
      p.selectSkin(standardSkins.first);
      for (final skin in groupSkins(s)) {
        p.options['groupSkin--8'] = skin.name;
        for (final soft in [false, true]) {
          p.options['soft'] = soft;
          await t.pumpWidget(
            MaterialApp(
              home: Finish.from(
                p,
                GroupSurface(s, -8, const Glass(Text('Check'))),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(Finish.matte(t.element(find.text('Check'))), soft);
          expect(Finish.orbs(t.element(find.text('Check'))), true);
          expect(assigned(s, -8), skin);
          expect(p.skin, standardSkins.first);
          expect(t.takeException(), isNull);
        }
      }
    },
  );
  testWidgets('Style preview, avatar preference and motif stay independent', (
    t,
  ) async {
    final s = TestSession()..me = {'id': 1, 'first_name': 'Test'};
    s.preferences.selectSkin(
      specialSkins.firstWhere((s) => s.name == 'Deep Rose Luxury'),
    );
    await t.pumpWidget(MaterialApp(home: StylePicker(s)));
    await t.pumpAndSettle();
    await t.tap(find.text('Soft Glass – Clean Style'));
    await t.pump();
    expect(s.preferences.options['soft'], true);
    await t.tap(find.text('Glass Bubble Avatars'));
    await t.pumpAndSettle();
    expect(s.preferences.options['orbs'], false);
    expect(s.preferences.skin.name, 'Deep Rose Luxury');
  });
  testWidgets('Welcome runs once for new authentication only', (t) async {
    final s = TestSession()
      ..state = 'Ready'
      ..me = {'id': 1};
    Widget tree() => MaterialApp(home: WelcomeGate(s, const Text('ready')));
    await t.pumpWidget(tree());
    expect(find.byType(Welcome), findsNothing);
    s.welcome = true;
    s.update({
      '@type': 'updateChatOnlineMemberCount',
      'chat_id': 1,
      'online_member_count': 1,
    });
    await t.pump();
    await t.pump(const Duration(seconds: 5));
    expect(find.text('Your Style.'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.byType(Welcome), findsNothing);
    expect(s.welcome, false);
  });
  testWidgets('One keyword sends directly but a longer draft remains', (
    t,
  ) async {
    final input = TextEditingController();
    addTearDown(input.dispose);
    final sent = <Json>[];
    final s = TestSession()
      ..api = Telegram((r) async {
        sent.add(r);
        return {'id': 9};
      });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Composer(s, {'id': 2}, input, () {}, false, null, (_) {}),
        ),
      ),
    );
    for (final text in ['Augen', 'Deine Augen']) {
      await t.enterText(find.byType(TextField), text);
      await t.pump();
      if (text == 'Augen') {
        await t.tap(find.text('👀'));
      } else {
        expect(find.text('👀'), findsNothing);
      }
      await t.pump();
      expect(sent.length, 1);
      expect(sent.single['input_message_content']['text']['text'], '👀');
      expect(input.text, text == 'Augen' ? '' : 'Deine Augen');
    }
  });
  testWidgets(
    'History fills viewport, confirms the repeated boundary once then stops, no manual button',
    (t) async {
      final calls = <(int, int, bool)>[];
      final s = TestSession()..me = {'id': 1};
      final chat = <String, dynamic>{
        'id': 7,
        'title': 'T',
        'type': {'@type': 'chatTypePrivate', 'user_id': 7},
        'unread_count': 0,
      };
      s.api = Telegram((r) async {
        if (r['@type'] == 'getChatHistory') {
          final cursor = r['from_message_id'] as int;
          calls.add((cursor, r['limit'] as int, r['only_local'] as bool));
          final id = cursor == 0 ? 4 : 3;
          return {
            'messages': [
              {
                'id': id,
                'chat_id': 7,
                'sender_id': user(7),
                'date': 1700000000,
                'content': {
                  '@type': 'messageText',
                  'text': {'text': 'page $id'},
                },
              },
            ],
          };
        }
        if (r['@type'] == 'getChatPinnedMessage') {
          throw StateError('None');
        }
        return {};
      });
      await t.pumpWidget(MaterialApp(home: app.Room(s, chat)));
      await t.pumpAndSettle();
      expect(calls, [
        (0, 50, false),
        (4, 50, false),
        (3, 50, false),
        (3, 100, false),
      ]);
      expect(find.text('page 3'), findsOneWidget);
      expect(find.text('Older messages'), findsNothing);
    },
  );
}
