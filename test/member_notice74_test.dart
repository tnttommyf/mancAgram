import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final basic in [true, false]) {
      for (final de in [true, false]) {
        testWidgets(
          '$platform basic=$basic de=$de confirmed group additions and departures in history and live updates',
          (t) async {
            final s = TestSession()
              ..me = {'id': 1}
              ..state = 'Ready';
            app.accounts.sessions[0] = s;
            addTearDown(app.accounts.sessions.clear);
            addTearDown(s.events.close);
            s.users[3] = {'id': 3, 'first_name': 'Toni'};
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
            Json row(int id, List<int> ids) => {
              '@type': 'message',
              'id': id,
              'date': 1700000000 + id,
              'chat_id': -10,
              'is_outgoing': false,
              'sender_id': user(2),
              'content': {
                '@type': 'messageChatAddMembers',
                'member_user_ids': ids,
              },
            };
            s.api = Telegram((r) async {
              if (r['@type'] == 'getChatHistory') {
                return {
                  'messages': r['from_message_id'] == 0
                      ? [
                          row(10, [3]),
                          row(9, [2]),
                        ]
                      : [],
                };
              }
              if (r['@type'] == 'getUser' && r['user_id'] == 4) {
                return {'@type': 'user', 'id': 4, 'first_name': 'Lisa'};
              }
              return {'@type': 'ok'};
            });
            await t.pumpWidget(
              MaterialApp(
                locale: Locale(de ? 'de' : 'en'),
                supportedLocales: const [Locale('de'), Locale('en')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: s.preferences
                    .theme(Brightness.dark)
                    .copyWith(platform: platform),
                home: app.Room(s, chat),
              ),
            );
            await t.pumpAndSettle();
            final notice = find.text(
              de
                  ? 'Toni wurde der Gruppe hinzugefügt.'
                  : 'Toni was added to the group.',
            );
            expect(notice, findsOneWidget);
            final style = t.widget<Text>(notice).style!;
            expect(style.color, Colors.white);
            expect(style.fontWeight, FontWeight.bold);
            for (final event in [
              row(10, [3]),
              row(11, [4]),
              row(12, [4, 3, 4]),
            ]) {
              s.events.add({'@type': 'updateNewMessage', 'message': event});
            }
            await t.pumpAndSettle();
            expect(notice, findsOneWidget);
            expect(
              find.text(
                de
                    ? 'Lisa wurde der Gruppe hinzugefügt.'
                    : 'Lisa was added to the group.',
              ),
              findsOneWidget,
            );
            expect(
              find.text(
                de
                    ? 'Lisa, Toni wurden der Gruppe hinzugefügt.'
                    : 'Lisa, Toni were added to the group.',
              ),
              findsOneWidget,
            );
            expect(
              find.textContaining(
                de
                    ? 'wurde der Gruppe hinzugefügt.'
                    : 'was added to the group.',
              ),
              findsNWidgets(2),
            );
            for (final actor in [3, 2]) {
              s.events.add({
                '@type': 'updateNewMessage',
                'message': {
                  ...row(20 + actor, []),
                  'sender_id': user(actor),
                  'content': {'@type': 'messageChatDeleteMember', 'user_id': 3},
                },
              });
            }
            await t.pumpAndSettle();
            for (final label in [
              de ? 'Toni hat die Gruppe verlassen.' : 'Toni left the group.',
              de
                  ? 'Toni wurde aus der Gruppe entfernt.'
                  : 'Toni was removed from the group.',
            ]) {
              final departure = find.text(label);
              expect(departure, findsOneWidget);
              final style = t.widget<Text>(departure).style!;
              expect(style.color, Colors.white);
              expect(style.fontWeight, FontWeight.bold);
            }
            await t.pumpWidget(const SizedBox());
            await t.pump(const Duration(seconds: 2));
          },
        );
      }
    }
  }
}
