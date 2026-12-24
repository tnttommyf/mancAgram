import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/glass.dart';

Json active(int id, int read, List<int> ids) => {
  'chat_id': id,
  'max_read_story_id': read,
  'stories': [
    for (final n in ids) {'story_id': n},
  ],
};
void update(Session s, Json data) =>
    s.update({'@type': 'updateChatActiveStories', 'active_stories': data});

void main() {
  test('Read status, deletion and order use TDLib poster IDs', () {
    final s = Session(0)..me = {'id': 1};
    update(s, active(1, 0, [1]));
    update(s, active(2, 2, [1, 2]));
    update(s, active(3, 0, [7]));
    expect(storyOrder(s), [3, 2]);
    s.update({
      '@type': 'updateStoryDeleted',
      'story_poster_chat_id': 3,
      'story_id': 7,
    });
    expect(storyOrder(s), [2]);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Cover controls, live count, plus and media sheet $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)
        ..state = 'Ready'
        ..me = {'id': 1, 'first_name': 'Test'}
        ..api = Telegram(
          (r) async => switch (r['@type']) {
            'loadActiveStories' => {'@type': 'error', 'message': '404'},
            'canPostStory' => {'@type': 'canPostStoryResultOk'},
            'getChatActiveStories' => active(1, 0, []),
            _ => {'@type': 'ok'},
          },
        );
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      s.users[2] = {'id': 2, 'first_name': 'Two'};
      for (final theme in ['Rustic Wood', 'Pastel Ink']) {
        s.preferences.selectSkin(
          specialSkins.firstWhere((v) => v.name == theme),
        );
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(
                  theme == 'Pastel Ink' ? Brightness.light : Brightness.dark,
                )
                .copyWith(platform: platform),
            home: const app.Home(),
          ),
        );
        await t.pumpAndSettle();
        final rects = [
          for (final k in ['new-chat', 'cover-stories', 'cover-designs'])
            t.getRect(find.byKey(ValueKey(k))),
        ];
        expect(rects.map((v) => v.size).toSet().length, 1);
        expect(
          rects[0].overlaps(rects[1]) || rects[1].overlaps(rects[2]),
          false,
        );
        expect(
          rects[1].center.dy,
          closeTo((rects.first.center.dy + rects.last.center.dy) / 2, 1),
        );
      }
      final badge = find.byKey(const ValueKey('story-count'));
      expect(badge, findsNothing);
      update(s, active(2, 1, [1, 2, 3]));
      await t.pump();
      expect(t.widget<Text>(badge).data, '2');
      update(s, active(2, 3, [1, 2, 3]));
      await t.pump();
      expect(badge, findsNothing);
      await t.tap(find.byKey(const ValueKey('cover-stories')));
      await t.pumpAndSettle();
      expect(find.text('Two'), findsOneWidget);
      for (final id in [1, 2]) {
        final avatar = find.descendant(
          of: find.byKey(ValueKey('story-poster-$id')),
          matching: find.byType(Avatar),
        );
        expect(t.widget<Avatar>(avatar).size, 53);
      }
      await t.tap(find.byKey(const ValueKey('story-add')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Photo'), findsOneWidget);
      expect(find.text('Video'), findsOneWidget);
      expect(
        find.ancestor(of: find.text('Photo'), matching: find.byType(Glass)),
        findsWidgets,
      );
      expect(t.takeException(), isNull);
    });
    testWidgets(
      'Real image frames, timed progress, hold and return $platform',
      (t) async {
        final opened = <int>[], closed = <int>[];
        final file = File('assets/scenes/f85-full.jpg').absolute;
        final s = Session(0)
          ..me = {'id': 1}
          ..api = Telegram((r) async {
            final id = r['chat_id'] ?? r['story_poster_chat_id'];
            switch (r['@type']) {
              case 'getChatActiveStories':
                return active(id, 0, id == 2 ? [21, 22] : [31]);
              case 'getStory':
                return {
                  'content': {
                    'photo': {
                      'sizes': [
                        {
                          'width': 840,
                          'photo': {'id': 9},
                        },
                      ],
                    },
                  },
                };
              case 'openStory':
                opened.add(r['story_id']);
                break;
              case 'closeStory':
                closed.add(r['story_id']);
                break;
              case 'downloadFile':
                return {
                  'local': {
                    'is_downloading_completed': true,
                    'path': file.path,
                  },
                };
            }
            return {'@type': 'ok'};
          });
        for (final id in [2, 3]) {
          s.users[id] = {'id': id, 'first_name': 'User$id'};
          update(s, active(id, 0, [id * 10 + 1])..['order'] = 10 - id);
        }
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(body: StoryButton(s)),
          ),
        );
        await t.tap(find.byType(StoryButton));
        await t.pumpAndSettle();
        await t.tap(find.text('User2'));
        Future<void> waitFor(int count) async {
          for (int i = 0; i < 100 && opened.length < count; i++) {
            await t.pump(const Duration(milliseconds: 20));
            await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
          }
          await t.pump();
          expect(opened.length, count);
        }

        await waitFor(1);
        final touch = await t.startGesture(const Offset(300, 300));
        await t.pump(const Duration(milliseconds: 650));
        await t.pump(const Duration(seconds: 7));
        expect(opened, [21]);
        await touch.up();
        await t.pump();
        await t.pump(const Duration(seconds: 7));
        await waitFor(2);
        await t.pump(const Duration(seconds: 7));
        await waitFor(3);
        expect(opened, [21, 22, 31]);
        expect(closed, [21, 22]);
        await t.tapAt(const Offset(40, 300));
        await waitFor(4);
        expect(opened.last, 22);
        await t.tapAt(const Offset(720, 300));
        await waitFor(5);
        expect(opened.last, 31);
        await t.flingFrom(const Offset(300, 250), const Offset(0, 200), 700);
        await t.pumpAndSettle();
        expect(find.byType(StoryButton), findsOneWidget);
        expect(closed, opened);
      },
    );
  }
}
