import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Only three smooth pulse peaks and no residual stroke', () {
    double level(int i) =>
        MessageJumpFrame(AlwaysStoppedAnimation(i / 6), Colors.blue).intensity;
    for (var i = 0; i <= 6; i++) {
      expect(level(i), closeTo(i.isOdd ? 1 : 0, .001));
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Frame follows all content types without resizing on $platform',
      (t) async {
        final s = TestSession()..me = {'id': 1, 'first_name': 'Me'};
        s.api = Telegram((r) async => {'@type': 'ok'});
        s.users[2] = {'id': 2, 'first_name': 'Example'};
        addTearDown(s.events.close);
        final theme = s.preferences
            .theme(Brightness.dark)
            .copyWith(platform: platform);
        for (final type in [
          'Text',
          'Photo',
          'Video',
          'Animation',
          'Sticker',
          'VoiceNote',
          'Document',
        ]) {
          final Json file = {
            'id': 5,
            'size': 1024,
            'local': {
              'path': '',
              'is_downloading_completed': false,
              'is_downloading_active': false,
              'downloaded_size': 0,
            },
          };
          final Json m = {
            'id': 2,
            'chat_id': 2,
            'sender_id': user(2),
            'date': 1700000000,
            'content': {
              '@type': 'message$type',
              'text': {'text': 'Message', 'entities': []},
              'photo': {
                'sizes': [
                  {'width': 160, 'height': 100, 'photo': file},
                ],
              },
              'voice_note': {'voice': file, 'duration': 5, 'waveform': ''},
              'document': {
                'document': file,
                'file_name': 'Example.pdf',
                'mime_type': 'application/pdf',
              },
              for (final k in ['animation', 'video', 'sticker'])
                k: {
                  'width': 160,
                  'height': 100,
                  k: file,
                  'duration': 2,
                  'format': {'@type': 'stickerFormatWebp'},
                },
            },
          };
          final key = GlobalKey();
          Future<void> render(Animation<double>? progress) => t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: MessageRow(
                  s,
                  m,
                  const SizedBox(width: 100, height: 64),
                  frameKey: key,
                  showSender: false,
                  jumpProgress: progress,
                ),
              ),
            ),
          );
          await render(null);
          await t.pump(const Duration(milliseconds: 300));
          await t.pump();
          final original = t.getRect(find.byKey(key));
          await render(const AlwaysStoppedAnimation(1 / 6));
          expect(t.getRect(find.byKey(key)), original, reason: type);
          final frame = find.byWidgetPredicate(
            (w) => w is CustomPaint && w.foregroundPainter is MessageJumpFrame,
          );
          final painter =
              t.widget<CustomPaint>(frame).foregroundPainter!
                  as MessageJumpFrame;
          expect(painter.accent, theme.colorScheme.primary);
          expect(t.getRect(frame).contains(original.center), isTrue);
          expect(painter.intensity, 1);
          expect(t.takeException(), isNull);
        }
      },
    );
    testWidgets(
      'Older search hit and reply start only on visible bubble $platform',
      (t) async {
        final s = TestSession()
          ..me = {'id': 1, 'first_name': 'Me'}
          ..state = 'Ready';
        addTearDown(s.events.close);
        final chat = s.chats[2] = {
          'id': 2,
          'title': 'Example',
          'type': {'@type': 'chatTypePrivate', 'user_id': 2},
          'permissions': {'can_send_basic_messages': true},
          'unread_count': 0,
        };
        s.users[2] = {'id': 2, 'first_name': 'Example'};
        Json msg(int i) => {
          'id': i,
          'chat_id': 2,
          'sender_id': user(i.isEven ? 1 : 2),
          'is_outgoing': i.isEven,
          'date': 1700000000 + i,
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Target $i', 'entities': []},
          },
        };
        var pages = 0;
        s.api = Telegram((r) async {
          if (r['@type'] == 'getChatHistory') {
            pages++;
            final top = r['from_message_id'] == 0
                ? 120
                : r['from_message_id'] - r['offset'] - 1;
            return {
              'messages': [
                for (int i = top; i > 0 && i > top - 50; i--) msg(i),
              ],
            };
          }
          if (r['@type'] == 'searchChatMessages') return {'messages': <Json>[]};
          if (r['@type'] == 'getChatAdministrators') {
            return {'administrators': []};
          }
          return {'@type': 'ok'};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: app.Room(s, chat, highlight: 58),
          ),
        );
        final frames = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.foregroundPainter is MessageJumpFrame,
        );
        MessageJumpFrame frame() =>
            t.widget<CustomPaint>(frames).foregroundPainter!
                as MessageJumpFrame;
        Future<void> check(int id) async {
          for (var i = 0; i < 80; i++) {
            await t.pump(const Duration(milliseconds: 20));
            if (frames.evaluate().isNotEmpty && frame().progress.value > 0) {
              break;
            }
          }
          expect(find.text('Target $id').hitTestable(), findsOneWidget);
          expect(frame().progress.value, inExclusiveRange(0, .1));
          await t.pump(const Duration(milliseconds: 438));
          expect(frame().intensity, greaterThan(.96));
          await t.pumpAndSettle();
          expect(frame().progress.isCompleted, isTrue);
          expect(frame().intensity, 0);
        }

        await check(58);
        expect(pages, greaterThanOrEqualTo(2));
        final row = t.widget<MessageRow>(
          find.ancestor(
            of: find.text('Target 58'),
            matching: find.byType(MessageRow),
          ),
        );
        row.onOriginal!(3);
        await check(3);
        expect(pages, greaterThanOrEqualTo(3));
      },
    );
  }
}
