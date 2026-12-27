import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final basic in [true, false]) {
      testWidgets(
        'Hide only membership rows across pages and live updates $platform basic=$basic',
        (t) async {
          final s = TestSession()
            ..me = {'id': 1}
            ..state = 'Ready';
          app.accounts.sessions[0] = s;
          addTearDown(app.accounts.sessions.clear);
          addTearDown(s.events.close);
          s.users[2] = {
            'id': 2,
            'first_name': 'Helper',
            'type': {'@type': 'userTypeBot'},
          };
          final Json chat = {
            'id': -10,
            'title': 'Entry',
            'type': basic
                ? {'@type': 'chatTypeBasicGroup', 'basic_group_id': 1}
                : {
                    '@type': 'chatTypeSupergroup',
                    'supergroup_id': 1,
                    'is_channel': false,
                  },
            'permissions': {'can_send_basic_messages': true},
          };
          s.chats[-10] = chat;
          Json row(int id, String type, [String? text]) => {
            '@type': 'message',
            'id': id,
            'date': 1700000000 + id,
            'chat_id': -10,
            'is_outgoing': false,
            'sender_id': user(2),
            'content': {
              '@type': type,
              if (text != null) 'text': {'text': text, 'entities': []},
            },
          };
          final entries = [
            'messageChatAddMembers',
            'messageChatJoinByLink',
            'messageChatJoinByRequest',
            'messageChatJoinFromCommunity',
            'messageChatDeleteMember',
          ];
          final cursors = <int>[];
          s.api = Telegram((r) async {
            if (r['@type'] == 'getChatHistory') {
              final int cursor = r['from_message_id'];
              cursors.add(cursor);
              return {
                'messages': cursor == 0
                    ? [
                        for (var i = 0; i < entries.length; i++)
                          row(10 - i, entries[i]),
                      ]
                    : cursor == 6
                    ? [
                        row(5, 'messageText', '…'),
                        row(4, 'messageText', '...'),
                        row(3, 'messageText', 'Welcome!'),
                      ]
                    : [],
              };
            }
            return {'@type': 'ok'};
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              home: app.Room(s, chat),
            ),
          );
          await t.pumpAndSettle();
          expect(cursors, contains(6));
          for (final text in ['…', '...', 'Welcome!']) {
            expect(find.text(text, findRichText: true), findsOneWidget);
          }
          final start = t.getTopLeft(find.text('Welcome!', findRichText: true));
          for (var i = 0; i < entries.length; i++) {
            s.events.add({
              '@type': 'updateNewMessage',
              'message': row(11 + i, entries[i]),
            });
          }
          await t.pumpAndSettle();
          expect(find.text('…', findRichText: true), findsOneWidget);
          expect(
            t.getTopLeft(find.text('Welcome!', findRichText: true)),
            start,
          );
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 2));
        },
      );
    }
  }
}
