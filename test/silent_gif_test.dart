import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/silent_gif.dart';
import 'package:mancagram/gallery.dart' show Portraits;
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart' show MediaPart;
import 'package:video_player/video_player.dart';

import 'room_test.dart' show TestSession;

void main() {
  testWidgets(
    'A pending GIF open survives a route change without an audio restart',
    (t) async {
      final messenger = t.binding.defaultBinaryMessenger;
      final calls = <String>[];
      final pending = Completer<String>();
      final file = <String, dynamic>{'id': 12};
      messenger.setMockMethodCallHandler(SilentGif.channel, (call) async {
        calls.add(call.method);
        if (call.method == 'open') return [3, 20, 10];
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SilentGif.channel, null),
      );
      final chat = ChatGif(file, () => pending.future);
      final full = ChatGif(file, () => throw StateError('duplicate download'));
      chat.dispose();
      pending.complete('fixture.mp4');
      await full.play();
      await full.play();
      expect(calls, ['open', 'play']);
      full.dispose();
      await t.pump();
      expect(calls, ['open', 'play', 'close']);
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Silent MP4 keeps one decoder during opening, zoom, close and reopen $platform',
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
        expect(commands, ['open', 'play']);
        final texture = t.widget<Texture>(find.byType(Texture)).textureId;
        await t.tap(find.byType(MediaPart));
        await t.pumpAndSettle();
        expect(find.byType(Portraits), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.byType(VideoPlayer), findsNothing);
        expect(t.widget<Texture>(find.byType(Texture)).textureId, texture);
        final center = t.getCenter(find.byType(InteractiveViewer));
        final left = await t.startGesture(
          center - const Offset(24, 0),
          pointer: 1,
        );
        final right = await t.startGesture(
          center + const Offset(24, 0),
          pointer: 2,
        );
        for (var i = 0; i < 4; i++) {
          await left.moveBy(const Offset(-10, 0));
          await right.moveBy(const Offset(10, 0));
          await t.pump(const Duration(milliseconds: 20));
        }
        await left.up();
        await right.up();
        await t.pumpAndSettle();
        expect(
          t
              .widget<InteractiveViewer>(find.byType(InteractiveViewer))
              .transformationController!
              .value
              .getMaxScaleOnAxis(),
          greaterThan(1),
        );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byType(Portraits), findsNothing);
        expect(t.widget<Texture>(find.byType(Texture)).textureId, texture);
        await t.tap(find.byType(MediaPart));
        await t.pumpAndSettle();
        expect(find.byType(Portraits), findsOneWidget);
        expect(commands, ['open', 'play']);
        expect(id, 1);
        await t.pumpWidget(const SizedBox());
        await t.pump();
        expect(commands.where((x) => x == 'close'), hasLength(1));
      },
    );
  }
}
