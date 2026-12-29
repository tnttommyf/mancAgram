import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final kind in ['private', 'group', 'supergroup', 'channel']) {
      testWidgets('Latest arrow $platform $kind', (t) async {
        t.view.physicalSize = const Size(390, 830);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        final id = kind == 'private' ? 3 : -12;
        s.users[3] = {'id': 3, 'first_name': 'Lisa'};
        Json msg(int n) => {
          'id': n,
          'chat_id': id,
          'date': 1700000000 + n,
          'is_outgoing': false,
          'sender_id': user(3),
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Message $n${'\nLine' * (n % 4)}', 'entities': []},
          },
        };
        final Json chat = {
          'id': id,
          'title': 'Entry',
          'last_message': msg(501),
          'last_read_inbox_message_id': 481,
          'unread_count': 20,
          'permissions': {
            'can_send_basic_messages': kind != 'channel',
            'can_send_voice_notes': true,
          },
          'type': switch (kind) {
            'private' => {'@type': 'chatTypePrivate', 'user_id': 3},
            'group' => {'@type': 'chatTypeBasicGroup', 'basic_group_id': 12},
            _ => {
              '@type': 'chatTypeSupergroup',
              'supergroup_id': 12,
              'is_channel': kind == 'channel',
            },
          },
        };
        s.chats[id] = chat;
        s.api = Telegram((r) async {
          if (r['@type'] == 'getChatHistory') {
            final int start = r['from_message_id'] == 0
                ? 501
                : r['from_message_id'] - 1;
            return {
              'messages': [
                for (int i = start; i > 0 && i > start - 50; i--) msg(i),
              ],
            };
          }
          return {};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            builder: (_, child) => app.KeyboardDismiss(child: child!),
            home: app.Room(s, chat),
          ),
        );
        await t.pumpAndSettle();
        final view = find.byWidgetPredicate((w) => w is ListView && w.reverse);
        final controller = t.widget<ListView>(view).controller!;
        final arrow = find.byIcon(Icons.arrow_downward);
        if (kind == 'group' || kind == 'supergroup') {
          expect(controller.offset, greaterThan(0));
          expect(find.textContaining('Message 482'), findsOneWidget);
          await t.drag(view, const Offset(0, -2500));
          await t.pumpAndSettle();
        }
        expect(controller.offset, 0);
        expect(arrow, findsNothing);
        final size = t.getSize(view);
        final dismiss = find.byIcon(Icons.keyboard_arrow_down);
        if (kind != 'channel') {
          await t.enterText(find.byType(EditableText).last, 'Hallo');
          await t.pumpAndSettle();
        }
        for (final inset in [46.0, 153.0, 290.0]) {
          t.view.viewInsets = FakeViewPadding(bottom: inset);
          await t.pump(const Duration(milliseconds: 32));
          expect(controller.offset, closeTo(0, .5));
          expect(arrow, findsNothing);
          expect(dismiss, findsNothing);
        }
        if (kind != 'channel') {
          await t.enterText(find.byType(EditableText).last, '');
          await t.pumpAndSettle();
        }
        t.view.resetViewInsets();
        await t.pumpAndSettle();
        expect(arrow, findsNothing);
        expect(dismiss, findsNothing);
        for (final n in [502, 503]) {
          s.events.add({
            '@type': 'updateNewMessage',
            'message': {...msg(n), 'is_outgoing': n == 503},
          });
          await t.pumpAndSettle();
          expect(arrow, findsNothing);
        }
        await t.drag(view, const Offset(0, 420));
        await t.pumpAndSettle();
        expect(arrow.hitTestable(), findsOneWidget);
        final reading = controller.offset;
        for (final n in [504, 505, 506]) {
          if (n == 505) {
            t.view.viewInsets = const FakeViewPadding(bottom: 240);
          } else {
            t.view.resetViewInsets();
          }
          await t.pumpAndSettle();
          expect(controller.offset, closeTo(reading, .5));
          s.events.add({'@type': 'updateNewMessage', 'message': msg(n)});
          await t.pumpAndSettle();
          expect(controller.offset, closeTo(reading, .5));
          expect(dismiss, findsNothing);
          expect(arrow, n == 505 ? findsNothing : findsOneWidget);
        }
        await t.tap(arrow);
        await t.pumpAndSettle();
        expect(controller.offset, 0);
        expect(arrow, findsNothing);
        expect(t.getSize(view), size);
        var seq = 506;
        for (final keyboard in [0.0,290.0,0.0]) {
          t.view.viewInsets=FakeViewPadding(bottom:keyboard);
          await t.pumpAndSettle();
          for(int i=0;i<3;i++){
            s.events.add({'@type':'updateNewMessage','message':msg(++seq)});
            await t.pumpAndSettle();
            expect(controller.offset,closeTo(0,.5));
            expect(arrow,findsNothing);
            expect(dismiss, findsNothing);
          }
        }
        await t.drag(view, const Offset(0, 220));
        await t.pumpAndSettle();
        expect(arrow, findsOneWidget);
        await t.drag(view, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(controller.offset, closeTo(0, .5));
        expect(arrow, findsNothing);
        expect(t.getSize(view), size);
      });
    }
  }
}
