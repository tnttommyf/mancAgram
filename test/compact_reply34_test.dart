import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' show MessageReactionLabel;
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform compact wrapping, visible sender, media fallback, jump and spoiler privacy',
      (t) async {
        t.view.physicalSize = const Size(320, 680);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        for (final (kind, label, icon) in [
          ('Video', 'Video', Icons.videocam_outlined),
          ('Animation', 'GIF', Icons.gif_box_outlined),
          ('Photo', 'Photo', Icons.photo_outlined),
        ]) {
          for (final hidden in [false, true]) {
            final s = TestSession()
              ..me = {'id': 1}
              ..state = 'Ready';
            addTearDown(s.events.close);
            s.users[7] = {'id': 7, 'first_name': 'Alex'};
            int opened = 0, downloads = 0;
            const file = <String, dynamic>{'id': 51};
            s.api = Telegram((req) async {
              if (req['@type'] == 'downloadFile') {
                downloads++;
                return {};
              }
              return {
                'id': 55,
                'chat_id': -3,
                'sender_id': user(7),
                'content': {
                  '@type': 'message$kind',
                  'has_spoiler': hidden,
                  'caption': {'text': 'Caption'},
                  if (kind == 'Photo')
                    'photo': {
                      'sizes': [
                        <String, dynamic>{'photo': file},
                      ],
                    }
                  else
                    kind.toLowerCase(): {
                      'thumbnail': {'file': file},
                    },
                },
              };
            });
            await t.pumpWidget(
              MaterialApp(
                theme: ThemeData(platform: platform),
                home: Scaffold(
                  body: Center(
                    child: MessageRow(
                      s,
                      {
                        'id': 60,
                        'date': 1700000000,
                        'chat_id': -3,
                        'is_outgoing': true,
                        'content': {
                          '@type': 'messageText',
                          'text': {'text': 'Hello'},
                        },
                        'reply_to': {
                          '@type': 'messageReplyToMessage',
                          'message_id': 55,
                          'chat_id': -3,
                        },
                      },
                      const Text('Hello'),
                      onOriginal: (v) => opened = v,
                      reactions: Wrap(
                        spacing: 5,
                        children: [
                          for (var i = 1; i <= 12; i++)
                            MessageReactionLabel('🔥', i),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
            expect(downloads, hidden ? 0 : 1);
            expect(find.byIcon(icon), findsOneWidget);
            expect(find.text('Alex'), findsOneWidget);
            expect(find.text('$label · Caption'), findsOneWidget);
            expect(
              t.getCenter(find.byIcon(icon)).dx,
              greaterThan(t.getCenter(find.text('Alex')).dx),
            );
            expect(
              t.getCenter(find.text('12')).dy,
              greaterThan(t.getCenter(find.text('1')).dy),
            );
            expect(
              t.getCenter(find.byType(Delivery)).dx,
              greaterThan(t.getCenter(find.text('12')).dx),
            );
            await t.tap(find.byType(Quote));
            await t.pump();
            expect(opened, 55);
            await t.pumpWidget(const SizedBox());
          }
        }
      },
    );
  }
}
