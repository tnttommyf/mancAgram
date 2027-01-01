import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/protected_story_ios.dart';

void main() {
  for (final (video, silent) in [(true, false), (false, false), (true, true)]) {
    testWidgets(
      'Protected iOS media video=$video silentGif=$silent uses only native pixels and fails closed',
      (t) async {
        final messenger = t.binding.defaultBinaryMessenger;
        final calls = <MethodCall>[];
        final playing = ValueNotifier(false);
        late MethodChannel native;
        messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
          call,
        ) async {
          if (call.method == 'create') {
            expect(
              call.arguments['viewType'],
              'com.mancagram.app/secure-story',
            );
            native = MethodChannel(
              'com.mancagram.app/secure-story/${call.arguments["id"]}',
            );
            messenger.setMockMethodCallHandler(native, (call) async {
              calls.add(call);
              return null;
            });
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(
            SystemChannels.platform_views,
            null,
          ),
        );
        var frames = 0;
        var progress = 0.0;
        await t.pumpWidget(
          MaterialApp(
            home: ProtectedStoryMedia(
              video: video,
              thumbnail: !video,
              silentGif: silent,
              path: '/test',
              playing: playing,
              onReady: () => frames++,
              progress: (v) => progress = v,
            ),
          ),
        );
        await t.pump();
        expect(calls.single.method, 'load');
        expect(calls.single.arguments['video'], video);
        expect(calls.single.arguments['thumbnail'], video ? null : true);
        expect(calls.single.arguments['silentGif'], silent ? true : null);
        expect(frames, 0);
        Future<void> event(String name, [double? v]) async {
          await messenger.handlePlatformMessage(
            native.name,
            native.codec.encodeMethodCall(MethodCall(name, v)),
            (_) {},
          );
          await t.pump();
        }

        await event('ready');
        expect(frames, 1);
        if (video) {
          expect(calls.last.arguments, false);
          playing.value = true;
          expect(calls.last.arguments, true);
          await event('progress', 0.4);
          expect(progress, 0.4);
        }
        await event('failed');
        expect(find.byType(UiKitView), findsNothing);
        expect(find.byType(Image), findsNothing);
        expect(find.byIcon(Icons.refresh), findsOneWidget);
        expect(calls.last.method, 'stop');
        await t.pumpWidget(const SizedBox.shrink());
        messenger.setMockMethodCallHandler(native, null);
        playing.dispose();
      },
    );
  }
}
