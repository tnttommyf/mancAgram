import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/images.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform scaled chat photos align captions, reactions and status',
      (t) async {
        t.view.physicalSize = const Size(400, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        for (final (w, h, path, base) in [
          (1254, 1254, 'assets/originals/logo.png', 352.0),
          (2172, 724, 'assets/originals/metallic-blue.png', 352 * .84),
          (941, 1672, 'assets/scenes/f33-full.jpg', 352 * .64),
        ]) {
          final s = TestSession();
          addTearDown(s.events.close);
          s.users[1] = {'id': 1, 'first_name': 'Alex'};
          s.api = Telegram(
            (req) async => {
              'local': {'path': path, 'is_downloading_completed': true},
            },
          );
          for (final own in [true, false]) {
            for (final cap in [false, true]) {
              final text = List.filled(7, 'Text').join(' ');
              final m = <String, dynamic>{
                'chat_id': own ? 1 : -1,
                'id': 44,
                'date': 1700000000,
                'sender_id': user(1),
                'is_outgoing': own,
                'content': {
                  '@type': 'messagePhoto',
                  'photo': {
                    'sizes': [
                      <String, dynamic>{
                        'width': w,
                        'height': h,
                        'photo': {'id': w},
                      },
                    ],
                  },
                  if (cap) 'caption': {'text': text},
                },
              };
              await t.pumpWidget(
                MaterialApp(
                  theme: ThemeData(platform: platform),
                  home: Scaffold(
                    body: MessageRow(
                      s,
                      m,
                      Text(text),
                      key: ValueKey((w, own, cap)),
                      showSender: !own,
                      reactions: const Text('👍 3'),
                    ),
                  ),
                ),
              );
              await t.pumpAndSettle();
              final finder = find.descendant(
                of: find.byType(ChatPhotoView),
                matching: find.byType(RawImage),
              );
              for (
                int i = 0;
                i < 100 &&
                    (finder.evaluate().isEmpty ||
                        t.widget<RawImage>(finder).image == null);
                i++
              ) {
                await t.runAsync(
                  () => Future.delayed(const Duration(milliseconds: 20)),
                );
                await t.pumpAndSettle();
              }
              expect(t.widget<RawImage>(finder).image, isNotNull);
              final box = t.getRect(finder);
              expect(box.width, closeTo(base * .84 * 1.15, .02));
              expect(box.height, closeTo(box.width * h / w, 1));
              expect(t.widget<RawImage>(finder).fit, BoxFit.contain);
              if (cap) {
                final caption = t.getRect(find.byType(CaptionSurface));
                expect(caption.left, closeTo(box.left, .01));
                expect(caption.right, closeTo(box.right, .01));
                expect(caption.top, closeTo(box.bottom, .01));
              }
              expect(
                t.getTopLeft(find.text('👍 3')).dy,
                greaterThanOrEqualTo(box.bottom),
              );
              expect(
                find.byType(Delivery),
                own ? findsOneWidget : findsNothing,
              );
              expect(t.takeException(), isNull);
            }
          }
        }
      },
    );
  }
}
