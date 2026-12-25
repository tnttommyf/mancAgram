import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final kind in ['private', 'group', 'channel']) {
      testWidgets('$platform $kind loads older days after short cached pages', (
        t,
      ) async {
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        final id = kind == 'private' ? 7 : -123;
        final Json chat = {
          'id': id,
          'unread_count': 0,
          'title': 'Pages',
          'type': id > 0
              ? {'@type': 'chatTypePrivate', 'user_id': 7}
              : {
                  '@type': 'chatTypeSupergroup',
                  'supergroup_id': 123,
                  'is_channel': kind == 'channel',
                },
        };
        s.chats[id] = chat;
        final calls = <int>[];
        Json item(int n) => {
          'id': n,
          'chat_id': id,
          'date': 1700000000 + n * 86400,
          'is_outgoing': false,
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Entry $n', 'entities': []},
          },
        };
        s.api = Telegram((req) async {
          if (req['@type'] == 'getChatHistory') {
            final int from = req['from_message_id'];
            calls.add(from);
            expect(req['only_local'], false);
            final first = calls.where((e) => e == from).length == 1;
            return {
              'messages': switch (from) {
                0 => [item(3)],
                3 => first ? [item(3)] : [item(3), item(2), item(2)],
                2 => first ? [] : [item(2), item(1)],
                _ => [],
              },
            };
          }
          return {};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: app.Room(s, chat),
          ),
        );
        await t.pumpAndSettle();
        expect(calls, [0, 3, 3, 2, 2, 1, 1]);
        Finder match(int n) => find.text('Entry $n', findRichText: true);
        for (final n in [1, 2, 3]) {
          expect(match(n), findsOneWidget);
        }
        expect(t.getCenter(match(1)).dy, lessThan(t.getCenter(match(3)).dy));
        for (final cache in [true, false]) {
          s.events.add({
            '@type': 'updateDeleteMessages',
            'chat_id': id,
            'message_ids': [2],
            'from_cache': cache,
            'is_permanent': !cache,
          });
          await t.pumpAndSettle();
          expect(match(2), cache ? findsOneWidget : findsNothing);
        }
      });
    }
  }
}
