import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/silent_gif.dart';
import 'package:mancagram/gallery.dart' show Portraits;
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart' show MediaPart;
import 'package:video_player/video_player.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Silent MP4 uses only video textures inline and at full size $platform',
      (t) async {
        final commands = <String>[];
        var id = 0;
        final messenger = t.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SilentGif.channel, (call) async {
          commands.add(call.method);
          if (call.method == 'open') return [++id, 300, 140];
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(SilentGif.channel, null),
        );
        final s = TestSession()
          ..api = Telegram(
            (r) async => {
              'local': {'path': 'sample.mp4', 'is_downloading_completed': true},
            },
          );
        addTearDown(s.events.close);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: Center(
                child: MediaPart(
                  s,
                  {
                    '@type': 'messageAnimation',
                    'animation': {
                      'width': 300,
                      'height': 140,
                      'mime_type': 'video/mp4',
                      'animation': {'id': 1},
                    },
                  },
                  message: {'chat_id': 2},
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(VideoPlayer), findsNothing);
        expect(find.byType(Texture), findsOneWidget);
        expect(commands, containsAllInOrder(['open', 'play']));
        await t.tap(find.byType(MediaPart));
        await t.pumpAndSettle();
        expect(find.byType(Portraits), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.byType(VideoPlayer), findsNothing);
        expect(id, 2);
        await t.pumpWidget(const SizedBox());
        await t.pump();
        expect(commands.where((x) => x == 'close'), hasLength(2));
      },
    );
  }
}
