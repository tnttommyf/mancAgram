import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/telegram.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/timeline.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final folder in ['All', 'Private', 'Mine', 'Archived']) {
      testWidgets(
        '$platform $folder · live receipt, reply and edge navigation retain list offset',
        (t) async {
          t.view.physicalSize = const Size(375, 780);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = TestSession()
            ..me = {'id': 1, 'first_name': 'A'}
            ..state = 'Ready';
          app.accounts.sessions[0] = s;
          addTearDown(app.accounts.sessions.clear);
          s.users[2] = {'id': 2, 'first_name': 'Test'};
          final mine = s.preferences.add('Mine');
          final archived = folder == 'Archived';
          final group = folder == 'Private' || folder == 'Mine';
          for (int i = 1; i <= 28; i++) {
            s.preferences.folders[1].toggleMember(i);
            mine.toggleMember(i);
            s.chats[i] = {
              'id': i,
              'title': 'Entry $i',
              'unread_count': 0,
              'positions': [
                {
                  'list': {
                    '@type': archived ? 'chatListArchive' : 'chatListMain',
                  },
                  'order': '$i',
                },
              ],
              'type': group
                  ? {
                      '@type': 'chatTypeSupergroup',
                      'supergroup_id': 8,
                      'is_channel': false,
                    }
                  : {'@type': 'chatTypePrivate', 'user_id': 2},
              'permissions': {
                'can_send_basic_messages': true,
                'can_send_voice_notes': true,
              },
              'last_message': {
                'date': 1700000000 + i,
                'content': {
                  '@type': 'messageText',
                  'text': {'text': 'Message $i'},
                },
              },
            };
          }
          late int chat;
          Json message(int mid, {bool own = false}) => {
            'id': mid,
            'date': 1700000000,
            'chat_id': chat,
            'is_outgoing': own,
            'sender_id': user(2),
            if (group)
              'topic_id': {'@type': 'messageTopicForum', 'forum_topic_id': 9},
            'content': {
              '@type': 'messageText',
              'text': {'text': 'Body $mid', 'entities': []},
            },
          };
          final calls = <Json>[];
          s.api = Telegram((r) async {
            calls.add(r);
            switch (r['@type']) {
              case 'getChatHistory':
                return {
                  'messages': r['from_message_id'] == 0
                      ? [message(11), message(10)]
                      : [],
                };
              case 'getMessageProperties':
                return {'can_be_replied': true};
              case 'getChatMember':
                return {
                  'status': {'@type': 'chatMemberStatusMember'},
                };
              case 'getChatAdministrators':
                return {'administrators': []};
              case 'sendMessage':
                return message(13, own: true);
              default:
                return {'@type': 'ok'};
            }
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
          if (folder == 'Archived' || folder == 'Mine') {
            await t.drag(
              find.byType(ReorderableListView).first,
              const Offset(-600, 0),
            );
            await t.pumpAndSettle();
          }
          await t.ensureVisible(find.text(folder));
          await t.pumpAndSettle();
          await t.tap(find.text(folder));
          await t.pumpAndSettle();
          await t.drag(find.text('Entry 26'), const Offset(0, -328));
          await t.pumpAndSettle();
          final target = find
              .textContaining('Entry ')
              .hitTestable()
              .evaluate()
              .map((e) => (e.widget as Text).data!)
              .toList()[2];
          final y = t.getCenter(find.text(target)).dy;
          chat = int.parse(target.split(' ').last);
          await t.tap(find.text(target));
          await t.pumpAndSettle();
          final viewed = calls.where((r) => r['@type'] == 'viewMessages');
          expect(viewed.single['message_ids'], [10, 11]);
          s.events.add({'@type': 'updateNewMessage', 'message': message(12)});
          await t.pumpAndSettle();
          expect(viewed.last['message_ids'], [12]);
          expect(viewed.last['force_read'], true);
          final row = find.byType(MessageRow).last;
          final center = t.getCenter(row);
          final g = await t.startGesture(Offset(211, center.dy));
          await g.moveBy(const Offset(-24, 0));
          await t.pump();
          await g.moveBy(const Offset(-76, 0));
          await t.pump();
          expect(find.byIcon(Icons.reply_rounded), findsOneWidget);
          await g.up();
          await t.pumpAndSettle();
          expect(find.byTooltip('Cancel reply'), findsOneWidget);
          expect(
            t.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
            true,
          );
          await t.enterText(find.byType(TextField), 'Reply');
          await t.pump();
          await t.tap(find.byIcon(Icons.send_rounded));
          await t.pumpAndSettle();
          final request = calls.singleWhere((r) => r['@type'] == 'sendMessage');
          expect(request['reply_to']['message_id'], 10);
          if (group) {
            expect(request['topic_id']['forum_topic_id'], 9);
          }
          final edge = await t.startGesture(
            Offset(3, t.getCenter(find.byType(MessageRow).last).dy),
          );
          await edge.moveBy(const Offset(35, 0));
          await t.pump();
          await edge.moveBy(const Offset(210, 0));
          await t.pump();
          expect(t.getTopLeft(find.byType(app.Room)).dx, greaterThan(100));
          expect(find.text(target), findsNWidgets(2));
          await edge.up();
          await t.pumpAndSettle();
          expect(find.byType(app.Room), findsNothing);
          expect(t.getCenter(find.text(target)).dy, closeTo(y, 1));
          expect(
            t
                .widget<ChoiceChip>(
                  find.ancestor(
                    of: find.text(folder),
                    matching: find.byType(ChoiceChip),
                  ),
                )
                .selected,
            true,
          );
          expect(
            calls.any((r) => ['leaveChat', 'deleteChat'].contains(r['@type'])),
            false,
          );
          await s.events.close();
        },
      );
    }
  }
}
