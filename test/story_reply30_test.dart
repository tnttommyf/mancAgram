import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/story_reply.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final scenario in ['sent', 'denied', 'failed']) {
      testWidgets('$platform private Telegram story response: $scenario', (
        t,
      ) async {
        final requests = <Json>[], hold = <bool>[];
        final s = TestSession()..me = {'id': 8};
        addTearDown(s.events.close);
        s.api = Telegram((r) async {
          requests.add(r);
          switch (r['@type']) {
            case 'canSendMessageToUser':
              return {
                '@type': scenario == 'denied'
                    ? 'canSendMessageToUserResultUserIsDeleted'
                    : 'canSendMessageToUserResultOk',
              };
            case 'createPrivateChat':
              return {
                'id': 2,
                'type': {'@type': 'chatTypePrivate', 'user_id': 2},
              };
            case 'sendMessage':
              s.events.add({
                '@type': 'updateMessageSendFailed',
                'message': {'chat_id': 3},
                'old_message_id': 42,
              });
              return {
                '@type': 'message',
                'chat_id': 2,
                'id': 42,
                'sending_state': {'@type': 'messageSendingStatePending'},
              };
            default:
              throw StateError('unexpected');
          }
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(body: StoryReply(s, 2, 9, hold.add)),
          ),
        );
        await t.tap(find.byType(TextFormField));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField), 'Hallo 😊');
        await t.tap(find.byIcon(Icons.send));
        await t.pumpAndSettle();
        if (scenario == 'denied') {
          expect(requests, hasLength(1));
        } else {
          final r = requests.last;
          expect(r['chat_id'], 2);
          expect(r['reply_to'], {
            '@type': 'inputMessageReplyToStory',
            'story_poster_chat_id': 2,
            'story_id': 9,
          });
          expect(r['input_message_content']['text']['text'], 'Hallo 😊');
          expect(r['input_message_content']['clear_draft'], false);
          expect(hold, [true, true]);
          s.events.add({
            '@type': scenario == 'failed'
                ? 'updateMessageSendFailed'
                : 'updateMessageSendSucceeded',
            'message': {'chat_id': 2},
            'old_message_id': 42,
          });
          await t.pump();
          await t.pumpAndSettle();
        }
        expect(
          hold,
          scenario == 'sent' ? [true, true, false, false] : [true, true, false],
        );
        expect(find.byType(TextFormField), findsOneWidget);
        expect(
          find.textContaining(
            scenario == 'sent' ? 'Private message sent' : 'Reply failed',
          ),
          findsOneWidget,
        );
        expect(s.events.hasListener, false);
      });
    }
  }
}
