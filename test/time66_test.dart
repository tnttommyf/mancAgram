import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/glass.dart' show Bubble, clock;
import 'package:mancagram/message_contour.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Bot bubble anchors time even under a longer sender name $os', (
      t,
    ) async {
      final s = TestSession()..api = Telegram((_) async => {});
      addTearDown(s.events.close);
      s.users[9] = {
        'id': 9,
        'first_name': 'Benachrichtigungsbot',
        'type': {'@type': 'userTypeBot'},
      };
      const date = 1700000000;
      for (final reacted in [false, true]) {
        final m = <String, dynamic>{
          'chat_id': -3,
          'id': 1,
          'date': date,
          'sender_id': {'@type': 'messageSenderUser', 'user_id': 9},
          'content': {
            '@type': 'messageText',
            'text': {'text': 'OK', 'entities': []},
          },
        };
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: os),
            home: Scaffold(
              body: MessageRow(
                s,
                m,
                const Text('OK'),
                reactions: reacted ? const Text('👍') : null,
              ),
            ),
          ),
        );
        final surface = find.byType(CaptionSurface);
        final rect = t.getRect(surface);
        final time = t.getRect(find.text(clock(t.element(surface), date)));
        expect(rect.right - time.right, closeTo(12, .1));
        expect(rect.bottom - time.bottom, closeTo(8, .1));
        expect(t.takeException(), isNull);
      }
    });
    testWidgets(
      'Timestamp stays inside bottom right, including reactions $os',
      (t) async {
        t.view.physicalSize = const Size(355, 760);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()..api = Telegram((_) async => {});
        addTearDown(s.events.close);
        const date = 1700000000;
        for (final own in [false, true]) {
          for (final shape in [null, ...builtinContours.keys]) {
            s.preferences.options['messageContour'] = shape;
            Offset? margin;
            for (final text in [
              'Hi',
              'Wie spät treffen wir uns morgen?\nAm Bahnhof oder am Markt?',
            ]) {
              for (final reacted in [false, true]) {
                final m = <String, dynamic>{
                  'id': 12,
                  'chat_id': -3,
                  'is_outgoing': own,
                  'date': date,
                  'content': {
                    '@type': 'messageText',
                    'text': {'text': text, 'entities': []},
                  },
                };
                await t.pumpWidget(
                  MaterialApp(
                    theme: ThemeData(platform: os),
                    home: Scaffold(
                      body: MessageRow(
                        s,
                        m,
                        Text(text),
                        reactions: reacted
                            ? const Wrap(children: [Text('👍 3'), Text('❤ 2')])
                            : null,
                      ),
                    ),
                  ),
                );
                final bubble = find.byType(Bubble);
                final time = find.text(clock(t.element(bubble), date));
                final box = t.getRect(bubble);
                final stamp = t.getRect(time);
                final edge = own ? t.getRect(find.byType(Delivery)) : stamp;
                expect(
                  stamp.top,
                  greaterThanOrEqualTo(t.getRect(find.text(text)).bottom - .1),
                );
                if (own) expect(edge.left, closeTo(stamp.right, .1));
                final delta = box.bottomRight - edge.bottomRight;
                expect(delta.dx, greaterThanOrEqualTo(0));
                expect(delta.dy, greaterThanOrEqualTo(0));
                margin ??= delta;
                expect(
                  (delta - margin).distance,
                  lessThan(.1),
                  reason: '$shape $text $reacted',
                );
                expect(t.takeException(), isNull);
              }
            }
          }
        }
      },
    );
  }
}
