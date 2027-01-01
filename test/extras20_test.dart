import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/boxing.dart' show details;
import 'package:mancagram/sounds.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Message digests and reminders do not request launcher counts', () {
    for (final config in [
      details,
      digestDetails({}, 'join'),
      digestDetails({}, 'stories'),
    ]) {
      expect(config.android!.channelShowBadge, isFalse);
      expect(config.iOS!.presentBadge, isFalse);
      expect(config.iOS!.badgeNumber, 0);
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform composer, local name, Telegram phone and username lookup',
      (t) async {
        final s = TestSession()
          ..me = {'id': 1, 'first_name': 'Test'}
          ..state = 'Ready';
        app.accounts.sessions[0] = s;
        addTearDown(app.accounts.sessions.clear);
        final log = <Json>[];
        s.api = Telegram((r) async {
          log.add(r);
          return switch (r['@type']) {
            'getContacts' => {
              'user_ids': [7],
            },
            'getUser' => {
              'id': r['user_id'],
              'first_name': r['user_id'] == 7 ? 'Example' : 'Found',
            },
            'searchPublicChat' => {
              'type': {'user_id': 8},
            },
            'searchUserByPhoneNumber' => {'id': 9, 'first_name': 'Number'},
            'createNewSecretChat' => {
              'id': 8,
              'title': 'Direct',
              'type': {'@type': 'chatTypeSecret', 'user_id': 8},
              'permissions': {'can_send_basic_messages': true},
            },
            'getChatHistory' => {'messages': []},
            _ => {'@type': 'ok'},
          };
        });
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: const app.Home(),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('new-chat')));await t.pumpAndSettle();await t.tap(find.text('New secret chat'));
        await t.pumpAndSettle();
        expect(find.text('Example'), findsOneWidget);
        await t.enterText(find.byType(TextField), 'Examp');
        await t.pumpAndSettle();
        expect(find.text('Example'), findsOneWidget);
        await t.enterText(find.byType(TextField), '+123456789');
        await t.tap(find.byIcon(Icons.search));
        await t.pumpAndSettle();
        expect(find.text('Number'), findsOneWidget);
        await t.enterText(find.byType(TextField), '@example');
        await t.tap(find.byIcon(Icons.search));
        await t.pumpAndSettle();
        expect(find.text('Found'), findsOneWidget);
        await t.tap(find.text('Found'));
        await t.pumpAndSettle();
        expect(find.byType(app.Room), findsOneWidget);
        expect(
          log.singleWhere((r) => r['@type'] == 'createNewSecretChat')['user_id'],
          8,
        );
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump(const Duration(seconds: 2));
      },
    );
    for (final own in [false, true]) {
      testWidgets('$platform story pages and correct access scope own=$own', (
        t,
      ) async {
        final s = TestSession()
          ..me = {'id': 1, 'first_name': 'Test'}
          ..state = 'Ready';
        final log = <Json>[];
        final poster = own ? 1 : 2;
        s.api = Telegram((r) async {
          log.add(r);
          if (r['@type'] == 'getChatActiveStories') return {'stories': []};
          final cursor = r['from_story_id'];
          return {
            'stories': [
              if (cursor != 1)
                {
                  'id': cursor == 0 ? 2 : 1,
                  'poster_chat_id': poster,
                  'is_posted_to_chat_page': true,
                  'date': 1700000010,
                },
            ],
          };
        });
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Stories(s, false, poster: poster),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Archive'), findsNothing);
        await t.tap(find.text('On profile'));
        await t.pumpAndSettle();
        for (var i=0; i<2; i++) {
          await t.tap(find.text('Show more'));
          await t.pumpAndSettle();
        }
        expect(log.skip(1).map((r) => r['from_story_id']), [0, 2, 1]);
        expect(
          log
              .skip(1)
              .every(
                (r) =>
                    r['@type'] ==
                    'getChatPostedToChatPageStories',
              ),
          true,
        );
        expect(find.byIcon(Icons.chevron_right), findsNWidgets(2));
      });
    }
  }
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final soft in [false, true]) {
      testWidgets(
        '$platform matte=$soft reaction jump, independent mention, long press',
        (t) async {
          t.view.physicalSize = const Size(750, 1430);
          t.view.devicePixelRatio = 2;
          addTearDown(t.view.reset);
          final s = TestSession()
            ..me = {'id': 1, 'first_name': 'Test'}
            ..state = 'Ready';
          s.preferences.options['soft'] = soft;
          app.accounts.sessions[0] = s;
          addTearDown(app.accounts.sessions.clear);
          s.users[2] = {'id': 2, 'first_name': 'Member'};
          Json msg(int i) => {
            'id': i,
            'chat_id': 7,
            'date': 1700000000 + i,
            'sender_id': user(2),
            'is_outgoing': i == 8 || i == 58,
            'unread_reactions': [
              if (i == 8 || i == 58) {'sender_id': user(2)},
            ],
            'contains_unread_mention': i == 8 || i == 58,
            'content': {
              '@type': 'messageText',
              'text': {'text': 'Message $i', 'entities': []},
            },
          };
          s.chats[7] = {
            'id': 7,
            'title': 'Group',
            'unread_count': 12,
            'unread_mention_count': 2,
            'unread_reaction_count': 3,
            'positions': [
              {
                'list': {'@type': 'chatListMain'},
                'order': '10',
              },
            ],
            'type': {
              '@type': 'chatTypeSupergroup',
              'supergroup_id': 8,
              'is_channel': false,
            },
            'permissions': {'can_send_basic_messages': true},
            'last_message': msg(100),
          };
          final viewed = <int>{};
          int queries = 0, cleared = 0;
          s.api = Telegram((r) async {
            switch (r['@type']) {
              case 'readAllChatReactions':
                cleared++;
                return {'@type': 'ok'};
              case 'getChatHistory':
                final int end = r['from_message_id'] == 0
                    ? 100
                    : r['from_message_id'] - 1;
                return {
                  'messages': [
                    for (int i = end; i > end - 50 && i > 0; i--) msg(i),
                  ],
                };
              case 'searchChatMessages':
                if (r['filter']?['@type'] ==
                    'searchMessagesFilterUnreadReaction') {
                  queries++;
                  return {
                    'next_from_message_id': 0,
                    'messages': [msg(58), msg(8)],
                  };
                }
                return {'messages': <Json>[]};
              case 'viewMessages':
                viewed.addAll((r['message_ids'] as List).cast<int>());
              case 'getChatMember':
                return {
                  'status': {'@type': 'chatMemberStatusMember'},
                };
              case 'getChatAdministrators':
                return {'administrators': []};
            }
            return {'@type': 'ok'};
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              builder: (_, child) => Finish.from(s.preferences, child!),
              home: const app.Home(),
            ),
          );
          await t.pumpAndSettle();
          final at = find.byKey(const ValueKey('heart-7'));
          expect(
            t.getCenter(at).dx,
            greaterThan(t.getCenter(find.text('12')).dx),
          );
          await t.tap(at);
          await t.pumpAndSettle();
          for (final mid in [58, 8]) {
            if (mid == 8) {
              await t.tap(find.byKey(const ValueKey('room-heart')));
              await t.pumpAndSettle();
            }

            expect(find.byType(app.Room), findsOneWidget);
            expect(find.text('Message $mid').hitTestable(), findsOneWidget);
            expect(viewed, contains(mid));
            if (mid == 58) expect(viewed, isNot(contains(8)));
            s.update({
              '@type': 'updateMessageUnreadReactions',
              'chat_id': 7,
              'message_id': mid,
              'unread_reactions': [],
              'unread_reaction_count': mid == 58 ? 2 : 1,
            });
            await t.pumpAndSettle();
          }
          expect(queries, 2);
          await t.longPress(find.byKey(const ValueKey('room-heart')));
          await t.pumpAndSettle();
          expect(cleared, 1);
          s.update({
            '@type': 'updateChatUnreadReactionCount',
            'chat_id': 7,
            'unread_reaction_count': 0,
          });
          await t.pumpAndSettle();
          expect(find.byKey(const ValueKey('room-heart')), findsNothing);
          expect(find.byKey(const ValueKey('room-mention')), findsOneWidget);
          expect(s.chats[7]!['unread_mention_count'], 2);
          expect(at, findsNothing);
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
          expect(find.text('Group'), findsOneWidget);
          expect(at, findsNothing);
        },
      );
    }
  }
}
