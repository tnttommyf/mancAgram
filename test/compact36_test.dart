import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/glass.dart' show Bubble;

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform sticker, GIF, video fit media without surrounding bubble',
      (t) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()..api = Telegram((_) async => {});
        addTearDown(s.events.close);
        for (final kind in ['Sticker', 'Animation', 'Video']) {
          for (final own in [true, false]) {
            for (final caption in [false, true]) {
              if (kind == 'Sticker' && caption) continue;
              final field = kind.toLowerCase();
              final data = <String, dynamic>{
                '@type': 'message$kind',
                field: {
                  field: {'id': 12},
                  'width': own ? 320 : 640,
                  'height': own ? 640 : 320,
                  'format': {'@type': 'stickerFormatWebp'},
                  'mime_type': 'image/gif',
                  'duration': 12,
                },
                if (caption) 'caption': {'text': 'Real caption'},
              };
              final m = <String, dynamic>{
                'chat_id': kind == 'Animation' && caption ? -2 : 2,
                'id': 7,
                'content': data,
                'date': 1700000000,
                'is_outgoing': own,
              };
              var opened = 0;
              await t.pumpWidget(
                MaterialApp(
                  theme: ThemeData(platform: platform),
                  home: Scaffold(
                    body: MessageRow(
                      s,
                      m,
                      const Text('Real caption'),
                      reactions: const Text('👍 3'),
                      mediaHeight: 200,
                      onPhoto: () => opened++,
                      key: ValueKey('$kind$own$caption'),
                    ),
                  ),
                ),
              );
              await t.pump();
              final media = find.byKey(const ValueKey('compact-preview'));
              final size = t.getSize(media);
              if (kind == 'Animation') {
                expect(size.width, closeTo((own ? 105 : 236) * 1.2, .01));
                expect(size.height, closeTo((own ? 210 : 118) * 1.2, .01));
                expect(t.getSize(find.byType(MediaPart)), size);
                if (caption) {
                  final photo = t.getRect(media);
                  final text = t.getRect(find.byType(CaptionSurface));
                  expect(text.left, closeTo(photo.left, .01));
                  expect(text.right, closeTo(photo.right, .01));
                  expect(text.top, closeTo(photo.bottom, .01));
                }
              }
              expect(size.aspectRatio, closeTo(own ? .5 : 2, .01));
              expect(t.widget<Bubble>(find.byType(Bubble)).bare, isTrue);
              expect(
                find.byType(CaptionSurface),
                caption ? findsOneWidget : findsNothing,
              );
              expect(
                find.text('Real caption'),
                caption ? findsOneWidget : findsNothing,
              );
              expect(
                find.text('GIF'),
                kind == 'Animation' ? findsOneWidget : findsNothing,
              );
              expect(
                find.byType(Delivery),
                own ? findsOneWidget : findsNothing,
              );
              expect(
                t.getTopLeft(find.text('👍 3')).dy,
                greaterThanOrEqualTo(t.getBottomLeft(media).dy),
              );
              if (kind == 'Video') {
                expect(size.height, closeTo(own ? 220 : 375 * .75 * 1.1 / 2, .01));
                expect(find.byIcon(Icons.fullscreen), findsNothing);
                await t.tapAt(t.getTopLeft(media) + const Offset(10,10));
                expect(opened, 1);
                expect(
                  t.getCenter(find.byIcon(Icons.play_circle_fill)),
                  t.getCenter(media),
                );
              }
              expect(t.takeException(), isNull);
            }
          }
        }
      },
    );
  }
}
