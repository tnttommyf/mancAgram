import 'package:mancagram/votes.dart';
import 'package:mancagram/images.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/appearance.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/gif_preview.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Only a Muvy card qualifies for the larger photo bounds', () {
    final s = TestSession();
    final Json m = {
      'content': {
        '@type': 'messagePhoto',
        'caption': {'text': 'IMDb 8.0'},
      },
      'sender_id': user(88),
    };
    expect(muvyCard(s, m), false);
    s.users[88] = {
      'first_name': 'Muvy',
      'type': {'@type': 'userTypeBot'},
    };
    expect(muvyCard(s, m), true);
    m['content']['caption']['text'] = 'Willkommen';
    expect(muvyCard(s, m), false);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform scrolling through 1000 saved GIFs limits downloads and releases tiles',
      (t) async {
        final s = TestSession()..me = {'id': 8};
        final work = Completer<Json>();
        int calls = 0;
        s.api = Telegram((r) async {
          if (r['@type'] == 'downloadFile') {
            calls++;
            return work.future;
          }
          if (r['@type'] == 'getSavedAnimations') {
            return {
              'animations': [
                for (int i = 1; i <= 1000; i++)
                  <String, dynamic>{
                    'animation': {
                      'id': i,
                      'remote': {'id': 'gif$i'},
                    },
                  },
              ],
            };
          }
          return {};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Scaffold(
              body: Picker(
                s,
                4,
                true,
                (_) {},
                (_) {},
                () {},
                false,
                search: (_) {},
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('GIFs'));
        await t.pumpAndSettle();
        await t.pump(const Duration(milliseconds: 150));
        expect(calls, inInclusiveRange(1, 3));
        final first = find.byType(GifPreview).first.evaluate().first.widget;
        for (int i = 0; i < 8; i++) {
          await t.drag(
            find.byType(CustomScrollView).last,
            const Offset(0, -370),
            warnIfMissed: false,
          );
          await t.pump(const Duration(milliseconds: 120));
          expect(find.byType(GifPreview).evaluate().length, lessThan(45));
        }
        expect(find.byWidget(first), findsNothing);
        expect(calls, lessThanOrEqualTo(3));
        await t.pumpWidget(const SizedBox());
        work.complete({});
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
    testWidgets(
      '$platform Telegram bot profile keeps its name, description and scoped commands',
      (t) async {
        final s = TestSession()..me = {'id': 1};
        final Json bot = {
          'id': 2,
          'first_name': 'Alex Bot',
          'type': {'@type': 'userTypeBot'},
          'usernames': {
            'active_usernames': ['ExampleBot'],
          },
        };
        s.users[2] = bot;
        s.api = Telegram(
          (r) async => switch (r['@type']) {
            'getUser' => bot,
            'getUserFullInfo' => {
              'bot_info': {
                'description': 'Beschreibung von Telegram',
                'commands': <Json>[
                  {'command': 'help', 'description': 'Hilfe'},
                  {'command': 'start', 'description': 'Start'},
                ],
              },
            },
            'getUserProfilePhotos' => {'photos': []},
            'getGroupsInCommon' => {'chat_ids': []},
            'searchChatMessages' => {'messages': []},
            _ => {},
          },
        );
        t.view.physicalSize = const Size(390, 1200);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Profile(s, 2),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Alex Bot'), findsWidgets);
        expect(find.text('Bot'), findsWidgets);
        expect(
          find.text('Beschreibung von Telegram', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Bio'), findsNothing);
        expect(find.text('Start bot'), findsOneWidget);
        await t.tap(find.text('Bot commands'));
        await t.pumpAndSettle();
        expect(find.text('/help'), findsOneWidget);
        expect(find.text('/start'), findsNothing);
        await t.pumpWidget(const SizedBox());
      },
    );
    testWidgets('$platform inline photo, caption and keyboard share edges', (
      t,
    ) async {
      final s = TestSession()..me = {'id': 1};
      s.users[2] = {
        'id': 2,
        'first_name': 'Cinema Bot',
        'type': {'@type': 'userTypeBot'},
      };
      s.api = Telegram((r) async => {});
      Json option(String name) => {
        'text': name,
        'type': {'@type': 'inlineKeyboardButtonTypeCallback', 'data': 'YQ=='},
      };
      final Json m = {
        'id': 7,
        'chat_id': -42,
        'sender_id': user(2),
        'date': 100,
        'content': {
          '@type': 'messagePhoto',
          'caption': {'text': 'Film', 'entities': []},
          'photo': {
            'sizes': [
              <String, dynamic>{
                'width': 500,
                'height': 750,
                'photo': {
                  'id': 42,
                  'local': {'is_downloading_completed': false},
                },
              },
            ],
          },
        },
        'reply_markup': {
          '@type': 'replyMarkupInlineKeyboard',
          'rows': [
            [option('Ja'), option('Nein')],
            [option('Mehr')],
          ],
        },
      };
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: Scaffold(body: MessageRow(s, m, const Text('Film'))),
        ),
      );
      await t.pumpAndSettle();
      final photo = t.getRect(find.byType(ChatPhotoView));
      for (final type in <Type>[CaptionSurface, MessageActions]) {
        final row = t.getRect(find.byType(type));
        expect(row.left, closeTo(photo.left, .01));
        expect(row.right, closeTo(photo.right, .01));
      }
      final buttons = find.descendant(
        of: find.byType(MessageActions),
        matching: find.byType(TextButton),
      );
      expect(buttons, findsNWidgets(3));
      expect(t.getSize(buttons.at(0)), t.getSize(buttons.at(1)));
      expect(t.getSize(buttons.at(0)).height, t.getSize(buttons.at(2)).height);
      expect(t.takeException(), isNull);
    });
  }
}
