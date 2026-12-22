import 'package:record/record.dart';
import 'package:flutter/services.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/boxing.dart';
import 'package:mancagram/voice.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/profile_parts.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/timeline.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('5-bit Telegram audio waveform survives byte boundaries', () {
    final data = List.generate(100, (i) => i % 32);
    expect(unpackWave(packWave(data)), data);
    expect(unpackWave('!'), isEmpty);
  });
  test(
    'Group design checks live membership and persists per account',
    () async {
      var role = 'Member', raw = '';
      final s = TestSession()
        ..me = {'id': 8}
        ..preferences = Preferences((json) async {
          raw = json;
        }, {})
        ..api = Telegram((req) async {
          expect(req['@type'], 'getChatMember');
          expect(req['chat_id'], -44);
          expect(req['member_id'], user(8));
          return {
            'status': {'@type': 'chatMemberStatus$role'},
          };
        });
      final chat = <String, dynamic>{
        'id': -44,
        'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
      };
      final skin = groupSkins(s).last;
      await expectLater(assign(s, chat, skin), throwsStateError);
      expect(raw, isEmpty);
      for (role in ['Creator', 'Administrator']) {
        await assign(s, chat, skin);
        s.preferences = Preferences((_) async {}, jsonDecode(raw));
        expect(assigned(s, -44), skin);
        expect(assigned(TestSession(), -44), isNull);
        expect(assigned(s, -45), isNull);
        await assign(s, chat, null);
        expect(assigned(s, -44), isNull);
      }
      chat['type']['is_channel'] = true;
      await expectLater(assign(s, chat, skin), throwsStateError);
    },
  );
  test('Links keep invite tokens and exclude final punctuation', () {
    expect(
      parseLinks('🎉 @hello, t.me/+aBC. https://example.net!')
          .map((p) => p.link),
      ['@hello', 't.me/+aBC', 'https://example.net'],
    );
  });
  testWidgets('Invite preview does not join on open or cancel', (t) async {
    final calls = <String>[];
    final s = TestSession()
      ..api = Telegram((r) async {
        calls.add(r['@type']);
        return r['@type'] == 'getInternalLinkType'
            ? {'@type': 'internalLinkTypeChatInvite', 'invite_link': r['link']}
            : {
                'chat_id': 0,
                'title': 'Invite',
                'member_count': 12,
                'description': 'Details',
              };
      });
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: LinkedText(s, 't.me/+aBC'))),
    );
    await t.tap(find.byType(LinkedText));
    await t.pumpAndSettle();
    expect(find.text('Invite'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(calls, ['getInternalLinkType', 'checkChatInviteLink']);
  });
  for (final round in [true, false]) {
    testWidgets('Video round=$round waits for explicit play', (t) async {
      var calls = 0;
      final s = TestSession()
        ..api = Telegram((r) async {
          calls++;
          return {};
        });
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaPart(s, {
              '@type': round ? 'messageVideoNote' : 'messageVideo',
              (round ? 'video_note' : 'video'): {
                'duration': 63,
                'video': {'id': 42},
              },
            }),
          ),
        ),
      );
      await t.pump(const Duration(seconds: 2));
      expect(find.text('1:03'), findsOneWidget);
      expect(calls, 0);
      await t.tap(find.byIcon(Icons.play_circle_fill));
      await t.pump();
      expect(calls, 1);
    });
  }
  test('RSS only uses official image enclosures', () {
    final rows = parseFeed(
      'Boxing News',
      '<rss xmlns:media="http://search.yahoo.com/mrss/"><channel><item><title>Report</title><link>https://boxingnewsonline.net/a</link><pubDate>Mon, 01 Jan 2024 11:00:00 GMT</pubDate><media:content medium="image" url="https://cdn-img.boxingnewsonline.net/news.jpg"/></item></channel></rss>',
    );
    expect(
      rows.single['image'],
      'https://cdn-img.boxingnewsonline.net/news.jpg',
    );
    expect(
      imageUrl(
        'Boxing News',
        'https://cdn-img.boxingnewsonline.net.example.com/news.jpg',
      ),
      isNull,
    );
  });
  testWidgets(
    'Composer sends recent, favorite, pack sticker and GIF on first tap',
    (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final sent = <Json>[], visible = <Json>[];
      final s = TestSession()
        ..api = Telegram((r) async {
          final method = r['@type'];
          switch (method) {
            case 'getInstalledStickerSets':
              return {
                'sets': [
                  {'id': 9, 'title': 'Set', 'covers': []},
                ],
              };
            case 'getSavedAnimations':
              return {
                'animations': [
                  {
                    'animation': {'id': 8},
                    'mime_type': 'image/gif',
                    'width': 120,
                    'height': 120,
                    'duration': 2,
                  },
                ],
              };
            case 'sendMessage':
              sent.add(r);
              return {'id': sent.length};
            case 'downloadFile':
              return {};
            default:
              return {
                'stickers': [
                  {
                    'sticker': {
                      'id': {
                        'getRecentStickers': 5,
                        'getFavoriteStickers': 6,
                        'getStickerSet': 7,
                      }[method],
                    },
                    'format': {'@type': 'stickerFormatWebp'},
                    'width': 120,
                    'height': 120,
                    'emoji': '😀',
                  },
                ],
              };
          }
        });
      final input = TextEditingController();
      addTearDown(input.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Composer(
              s,
              {
                'id': 33,
                'permissions': {'can_send_other_messages': true},
              },
              input,
              () {},
              false,
              null,
              visible.add,
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        await t.pump();
      }

      await tap(find.byIcon(Icons.sentiment_satisfied_alt));
      await tap(find.text('Stickers'));
      for (final (id, f) in [
        (5, null),
        (6, find.byIcon(Icons.star_outline)),
        (7, find.text('Set').first),
        (8, find.text('GIFs')),
      ]) {
        if (f != null) {
          await tap(f);
        }
        await tap(find.byKey(ValueKey('media-$id-0')));
        expect(sent.length, id - 4);
        expect(visible.length, sent.length);
        expect(sent.last['chat_id'], 33);
        final key = id == 8 ? 'animation' : 'sticker';
        expect(sent.last['input_message_content'][key][key]['id'], id);
      }
    },
  );

  testWidgets(
    'Hold, lock up, pause, resume and delete. Slide left cancels without sending',
    (t) async {
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final calls = <String>[];
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (m) async => '/tmp',
      );
      final old = RecordPlatform.instance;
      RecordPlatform.instance = TestRecorder(calls);
      addTearDown(() => RecordPlatform.instance = old);
      final input = TextEditingController();
      addTearDown(input.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Composer(
              TestSession(),
              {
                'id': 33,
                'permissions': {'can_send_voice_notes': true},
              },
              input,
              () {},
              false,
              null,
              (_) => fail('cancelled'),
            ),
          ),
        ),
      );
      Future<void> gesture(Offset delta) async {
        final press = await t.startGesture(
          t.getCenter(find.byIcon(Icons.mic_rounded)),
        );
        await t.pump(const Duration(milliseconds: 650));
        await t.pump();
        expect(find.byIcon(Icons.delete_outline), findsOneWidget);
        await press.moveBy(delta);
        await t.pump();
        await press.up();
        await t.pump();
      }

      await gesture(const Offset(0, -72));
      await t.tap(find.byIcon(Icons.pause));
      await t.pump();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      await t.tap(find.byIcon(Icons.mic));
      await t.pump();
      await t.tap(find.byIcon(Icons.delete_outline));
      await t.pump();
      await gesture(const Offset(-86, 0));
      expect(
        calls,
        containsAllInOrder([
          'start',
          'pause',
          'resume',
          'cancel',
          'start',
          'cancel',
        ]),
      );
      expect(calls, isNot(contains('stop')));
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump();
    },
  );
}

class TestRecorder extends RecordPlatform {
  final List<String> calls;
  TestRecorder(this.calls);
  @override
  Future<void> create(String recorderId) async {}
  @override
  Future<bool> hasPermission(String recorderId, {bool request = true}) async =>
      true;
  @override
  Stream<RecordState> onStateChanged(String recorderId) => const Stream.empty();
  @override
  Future<void> start(
    String recorderId,
    RecordConfig config, {
    required String path,
  }) async {
    calls.add('start');
  }

  @override
  Future<void> pause(String recorderId) async {
    calls.add('pause');
  }

  @override
  Future<void> resume(String recorderId) async {
    calls.add('resume');
  }

  @override
  Future<void> cancel(String recorderId) async {
    calls.add('cancel');
  }

  @override
  Future<void> dispose(String recorderId) async {}
  @override
  Future<bool> isRecording(String recorderId) async {
    return true;
  }

  @override
  Future<Amplitude> getAmplitude(String recorderId) async =>
      Amplitude(current: -12, max: -5);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
