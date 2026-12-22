import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/search.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final soft in [false, true]) {
      testWidgets(
        '$platform matte=$soft inline unread mentions, older page, counters and back',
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
            'is_outgoing': false,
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
          int queries = 0;
          s.api = Telegram((r) async {
            switch (r['@type']) {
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
                    'searchMessagesFilterUnreadMention') {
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
          final at = find.byIcon(Icons.alternate_email_rounded);
          expect(
            t.getCenter(at).dx,
            greaterThan(t.getCenter(find.text('12')).dx),
          );
          await t.tap(at);
          await t.pumpAndSettle();
          for (final mid in [58, 8]) {
            if (mid == 8) {
              await t.tap(find.byKey(const ValueKey('room-mention')));
              await t.pumpAndSettle();
            }
            expect(find.byType(Search), findsNothing);
            expect(find.byType(app.Room), findsOneWidget);
            expect(find.text('Message $mid').hitTestable(), findsOneWidget);
            expect(viewed, contains(mid));
            if (mid == 58) expect(viewed, isNot(contains(8)));
            s.update({
              '@type': 'updateMessageMentionRead',
              'chat_id': 7,
              'message_id': mid,
              'unread_mention_count': mid == 58 ? 1 : 0,
            });
            await t.pumpAndSettle();
          }
          expect(queries, 2);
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
