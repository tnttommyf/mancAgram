import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/chat_row.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/own.dart';

void main() {
  testWidgets(
    'Compact rows show group authors only, respect updates and preserve actions',
    (t) async {
      t.view.physicalSize = const Size(320, 600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)..api = Telegram((r) async => {'stickers': []});
      s.users[2] = {'first_name': 'Author'};
      const title = 'A long chat title that must stay on one line';
      s.chats[8] = {
        'id': 8,
        'title': title,
        'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
        'unread_count': 1000,
        'notification_settings': {'use_default_mute_for': true},
        'last_read_outbox_message_id': 4,
        'last_message': {
          'id': 4,
          'date': 1700000000,
          'is_outgoing': true,
          'sender_id': user(2),
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Message'},
          },
        },
      };
      var taps = 0, holds = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: s,
              builder: (_, _) => ChatRow(
                s,
                s.chats[8]!,
                Colors.black,
                true,
                () => taps++,
                () => holds++,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(find.text(title)).dy,
        lessThan(t.getTopLeft(find.text('Author')).dy),
      );
      expect(
        t.getTopLeft(find.text('Author')).dy,
        lessThan(t.getTopLeft(find.text('Message')).dy),
      );
      final name = t.widget<Text>(find.text(title)).style!,
          preview = t.widget<Text>(find.text('Message')).style!;
      expect(name.fontSize!, greaterThan(preview.fontSize!));
      expect(name.fontWeight, FontWeight.w700);
      expect(preview.color!.a, lessThan(name.color!.a));
      expect(find.byIcon(Icons.done_all), findsOneWidget);
      expect(find.text('999+'), findsOneWidget);
      s.update({
        '@type': 'updateScopeNotificationSettings',
        'scope': {'@type': 'notificationSettingsScopeGroupChats'},
        'notification_settings': {'mute_for': 500},
      });
      s.update({
        '@type': 'updateChatUnreadMentionCount',
        'chat_id': 8,
        'unread_mention_count': 1,
      });
      s.update({
        '@type': 'updateChatEmojiStatus',
        'chat_id': 8,
        'emoji_status': {
          'type': {
            '@type': 'emojiStatusTypeCustomEmoji',
            'custom_emoji_id': '123',
          },
        },
      });
      await t.pumpAndSettle();
      expect(find.byType(StatusSticker), findsOneWidget);
      expect(find.byIcon(Icons.alternate_email_rounded), findsOneWidget);
      expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
      await t.tap(find.text(title));
      await t.longPress(find.text('Message'));
      expect((taps, holds), (1, 1));
      for (final type in [
        'chatTypeBasicGroup',
        'chatTypePrivate',
        'chatTypeSupergroup',
      ]) {
        s.chats[8]!['type'] = {
          '@type': type,
          'is_channel': type == 'chatTypeSupergroup',
        };
        s.update({
          '@type': 'updateMessageMentionRead',
          'chat_id': 8,
          'unread_mention_count': 0,
        });
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.alternate_email_rounded), findsNothing);
        expect(
          find.text('Author'),
          type == 'chatTypeBasicGroup' ? findsOneWidget : findsNothing,
        );
      }
    },
  );
}
