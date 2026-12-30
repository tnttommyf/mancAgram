import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timed_media.dart';
import 'package:mancagram/images.dart' show timerType;
import 'package:mancagram/main.dart' show Room;
// Use the platform test double shipped with the locked video_player plugin.
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'room_test.dart' show TestSession;

class _Video extends VideoPlayerPlatform {
  bool started = false;
  @override
  Future<void> init() async {}
  @override
  Future<int> create(DataSource source) async => 1;
  @override
  Future<void> dispose(int id) async {}
  @override
  Future<void> setPlaybackSpeed(int id, double v) async {}
  @override
  Future<void> setVolume(int id, double v) async {}
  @override
  Future<void> setLooping(int id, bool v) async {}
  @override
  Future<void> pause(int id) async {}
  @override
  Future<void> play(int id) async {}
  @override
  Future<Duration> getPosition(int id) async =>
      Duration(milliseconds: started ? 300 : 0);
  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand();
  @override
  Stream<VideoEvent> videoEventsFor(int id) => Stream.value(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(seconds: 90),
      size: const Size(320, 180),
    ),
  );
}

Json msg(int ttl, {String kind = 'Video'}) => {
  'chat_id': 2,
  'id': 42,
  'date': 1700000000,
  'is_outgoing': false,
  'sender_id': user(2),
  'self_destruct_type': timerType(ttl),
  'self_destruct_in': 0,
  'content': {
    '@type': 'message$kind',
    'is_secret': true,
    'video': {
      'video': {'id': 7},
      'width': 320,
      'height': 180,
    },
    'photo': {
      'sizes': [
        {
          'photo': {'id': 8},
          'width': 160,
          'height': 160,
        },
      ],
    },
  },
};
void main() {
  test('All Telegram timer seconds and immediate sending payload', () {
    expect(timerType(-1)['@type'], 'messageSelfDestructTypeImmediately');
    for (int n = 1; n <= 60; n++) {
      expect(timerType(n), {
        '@type': 'messageSelfDestructTypeTimer',
        'self_destruct_time': n,
      });
      expect(timedFile(msg(n)['content'])?['id'], 7);
      expect(timedFile(msg(n, kind: 'Photo')['content'])?['id'], 8);
    }
    for (final kind in ['Photo', 'Video', 'VideoNote', 'VoiceNote']) {
      expect(expiredMedia({'@type': 'messageExpired$kind'}), isTrue);
    }
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final n in [-1, 3, 5, 15, 30, 60]) {
      testWidgets('Timed video opens after playback $platform $n', (t) async {
        final orig = VideoPlayerPlatform.instance;
        final fake = _Video();
        VideoPlayerPlatform.instance = fake;
        addTearDown(() => VideoPlayerPlatform.instance = orig);
        final s = TestSession()..me = {'id': 1};
        addTearDown(s.events.close);
        final m = msg(n);
        int opens = 0;
        s.api = Telegram((r) async {
          switch (r['@type']) {
            case 'getMessage':
              return m;
            case 'downloadFile':
              return {
                'local': {
                  'is_downloading_completed': true,
                  'path': 'assets/world.png',
                },
              };
            case 'openMessageContent':
              opens++;
              return {'@type': 'ok'};
          }
          return {};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () => openTimed(c, s, m),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('open'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(seconds: 1));
        expect(opens, 0);
        fake.started = true;
        await t.pump(const Duration(milliseconds: 600));
        await t.pump();
        expect(opens, 1);
        if (n > 0) {
          expect(find.text('$n s'), findsOneWidget);
          await t.pump(Duration(seconds: n + 1));
          await t.pump();
        } else {
          await t.tap(find.byIcon(Icons.close));
          await t.pumpAndSettle();
        }
        expect(find.text('open'), findsOneWidget);
        await t.tap(find.text('open'));
        await t.pump();
        expect(find.byIcon(Icons.close), findsNothing);
        expect(opens, 1);
      });
    }
    for (final ttl in [-1, 3, 5, 10, 15, 30, 60]) {
      testWidgets(
        'Tap timer photo in conversation, failed download does not consume $platform $ttl',
        (t) async {
          final m = msg(ttl, kind: 'Photo');
          final label = ttl < 0
              ? 'View once – Open photo'
              : 'Timer – $ttl seconds';
          final s = TestSession()
            ..me = {'id': 1}
            ..state = 'Ready';
          addTearDown(s.events.close);
          int attempts = 0, opens = 0;
          s.api = Telegram((r) async {
            switch (r['@type']) {
              case 'getMessage':
                return m;
              case 'getChatHistory':
                return {
                  'messages': r['from_message_id'] == 0 ? [m] : [],
                };
              case 'downloadFile':
                attempts++;
                if (attempts == 1) {
                  return {'@type': 'error', 'message': 'unavailable'};
                }
                return {
                  'local': {
                    'is_downloading_completed': true,
                    'path': 'assets/motion/46.webp',
                  },
                };
              case 'openMessageContent':
                opens++;
                return {'@type': 'ok'};
            }
            return {};
          });
          final Json chat = {
            'id': 2,
            'type': {'@type': 'chatTypePrivate', 'user_id': 2},
            'title': 'Test',
            'last_message': m,
          };
          s.chats[2] = chat;
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Room(s, chat),
            ),
          );
          await t.pumpAndSettle();
          await t.tap(find.text(label));
          await t.pump(const Duration(milliseconds: 400));
          await t.pumpAndSettle();
          expect(attempts, 1);
          expect(opens, 0);
          expect(find.text('Could not open media'), findsOneWidget);
          await t.tap(find.byIcon(Icons.close));
          await t.pumpAndSettle();
          expect(find.text(label), findsOneWidget);
          await t.tap(
            find.byIcon(
              ttl < 0 ? Icons.looks_one_outlined : Icons.timer_outlined,
            ),
          );
          await t.pump(const Duration(milliseconds: 400));
          await t.pump(const Duration(milliseconds: 400));
          for (int i = 0; i < 50 && opens == 0; i++) {
            await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await t.pump(const Duration(milliseconds: 10));
          }
          expect(attempts, 2);
          expect(opens, 1);
          expect(find.byType(InteractiveViewer), findsOneWidget);
          if (ttl == 10) {
            await t.pump(const Duration(seconds: 2));
            expect(find.text('8 s'), findsOneWidget);
            final center = t.getCenter(find.byType(InteractiveViewer));
            final a = await t.startGesture(center - const Offset(20,0), pointer: 21);
            final b = await t.startGesture(center + const Offset(20,0), pointer: 22);
            for (var i = 0; i < 8; i++) {
              await a.moveBy(const Offset(-8,0));
              await b.moveBy(const Offset(8,0));
              await t.pump(const Duration(milliseconds: 10));
            }
            await a.up();
            await b.up();
            expect(opens, 1);
            expect(find.text('8 s'), findsOneWidget);
            await t.tap(find.byIcon(Icons.close));
            await t.pumpAndSettle();
            m['self_destruct_in'] = 2.0;
            await t.tap(find.text(label));
            await t.pump(const Duration(milliseconds: 400));
            for (int i = 0; i < 50 && opens == 1; i++) {
              await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
              await t.pump(const Duration(milliseconds: 10));
            }
            expect(opens, 2);
            expect(find.text('10 s'), findsNothing);
            await t.pump(const Duration(seconds: 3));
            await t.pumpAndSettle();
            expect(find.text('Expired'), findsOneWidget);
            return;
          }
          if (ttl > 0) {
            await t.pump(Duration(seconds: ttl + 1));
          } else {
            await t.tap(find.byIcon(Icons.close));
          }
          await t.pumpAndSettle();
          expect(find.text('Expired'), findsOneWidget);
        },
      );
    }
  }
}
