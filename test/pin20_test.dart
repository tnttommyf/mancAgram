import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/main.dart' as app;

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final soft in [false, true]) {
      testWidgets(
        '$platform matte=$soft historical pin event has no bubble and jumps to an older page',
        (t) async {
          final s = TestSession()
            ..me = {'id': 1, 'first_name': 'Test'}
            ..state = 'Ready';
          s.preferences.options['soft'] = soft;
          s.users[1] = {
            'id': 1,
            'first_name': 'Test',
            'usernames': {
              'active_usernames': ['Example'],
            },
          };
          s.users[2] = {'id': 2, 'first_name': 'Other'};
          final chat = s.chats[7] = {
            'id': 7,
            'title': 'Chat',
            'type': soft
                ? {'@type': 'chatTypePrivate', 'user_id': 2}
                : {
                    '@type': 'chatTypeSupergroup',
                    'supergroup_id': 5,
                    'is_channel': false,
                  },
            'permissions': {'can_send_basic_messages': true},
          };
          final log = <String>[];
          Json item(int id) => {
            'chat_id': 7,
            'id': id,
            'date': 1700000000 + id,
            'sender_id': user(id == 99 ? 2 : 1),
            'is_outgoing': id != 99,
            'content': id >= 99
                ? {'@type': 'messagePinMessage', 'message_id': 8}
                : {
                    '@type': 'messageText',
                    'text': {'text': 'Message $id'},
                  },
          };
          s.api = Telegram((r) async {
            log.add(r['@type']);
            if (r['@type'] == 'getChatHistory') {
              final int last = r['from_message_id'] == 0
                  ? 100
                  : r['from_message_id'] - 1;
              return {
                'messages': [
                  for (int i = last; i > last - 50 && i > 0; i--) item(i),
                ],
              };
            }
            return switch (r['@type']) {
              'getChatMember' => {
                'status': {'@type': 'chatMemberStatusMember'},
              },
              'getChatAdministrators' => {'administrators': []},
              'searchChatMessages' => {'messages': []},
              _ => {'@type': 'ok'},
            };
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              builder: (_, child) => Finish.from(s.preferences, child!),
              home: app.Room(s, chat),
            ),
          );
          await t.pumpAndSettle();
          final label = find.text('@Example pinned a message.');
          expect(label, findsOneWidget);
          expect(find.text('Other pinned a message.'), findsOneWidget);
          final row = find.ancestor(
            of: label,
            matching: find.byType(MessageRow),
          );
          for (final type in <Type>[Bubble, Glass, Avatar, Icon]) {
            expect(
              find.descendant(of: row, matching: find.byType(type)),
              findsNothing,
            );
          }
          expect(
            find.descendant(of: row, matching: find.byType(Text)),
            findsOneWidget,
          );
          expect(t.widget<Text>(label).style!.color, Colors.white);
          await t.tap(label);
          await t.pumpAndSettle();
          expect(find.text('Message 8').hitTestable(), findsOneWidget);
          expect(log, isNot(contains('sendMessage')));
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump(const Duration(seconds: 2));
        },
      );
    }
  }
}
