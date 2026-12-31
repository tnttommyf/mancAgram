import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform quote uses original sender color and only formatted ranges are bold',
      (t) async {
        final s = TestSession();
        addTearDown(s.events.close);
        s.api = Telegram(
          (req) async => {
            'sender_id': user(req['message_id'] == 2 ? 22 : 11),
            'content': {
              '@type': 'messageText',
              'text': {'text': 'full text'},
            },
          },
        );
        for (final id in [11, 22]) {
          s.users[id] = {'id': id, 'first_name': 'Sender$id'};
        }
        for (final brightness in Brightness.values) {
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform, brightness: brightness),
              home: Scaffold(
                body: Column(
                  children: [
                    for (final n in [1, 2, 3])
                      Quote(s, {
                        'chat_id': -3,
                        'sender_id': user(33),
                        'is_outgoing': n == 3,
                        'reply_to': {
                          'message_id': n,
                          'quote': {
                            'text': {
                              'text': 'a bold word',
                              'entities': [
                                {
                                  'offset': 2,
                                  'length': 4,
                                  'type': {'@type': 'textEntityTypeBold'},
                                },
                              ],
                            },
                          },
                        },
                      }, key: ValueKey(n)),
                  ],
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final fills = <List<Color>>[];
          for (final n in [1, 2, 3]) {
            final root = find.byKey(ValueKey(n));
            final id = n == 2 ? 22 : 11;
            final color = senderColor(t.element(root), id);
            final name = find.descendant(
              of: root,
              matching: find.text('Sender$id'),
            );
            expect(t.widget<Text>(name).style!.color, color);
            final boxes = t
                .widgetList<DecoratedBox>(
                  find.descendant(
                    of: root,
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .map((w) => w.decoration)
                .whereType<BoxDecoration>();
            expect(boxes.any((b) => b.color == color), isTrue);
            fills.add(
              boxes.firstWhere((b) => b.gradient != null).gradient!.colors,
            );
            final rich = t.widget<Text>(
              find.descendant(of: root, matching: find.text('a bold word')),
            );
            final parts = (rich.textSpan! as TextSpan).children!
                .cast<TextSpan>();
            expect(parts.map((p) => p.style?.fontWeight), [
              null,
              FontWeight.bold,
              null,
            ]);
            expect(
              DefaultTextStyle.of(
                t.element(
                  find.descendant(of: root, matching: find.text('a bold word')),
                ),
              ).style.fontWeight,
              FontWeight.normal,
            );
          }
          expect(fills[0], isNot(equals(fills[1])));
        }
      },
    );
  }
}
