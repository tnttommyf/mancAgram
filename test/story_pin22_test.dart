import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/search.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform direct story starts at first unseen item, retries broken file and closes',
      (t) async {
        final requests = <Json>[];
        final s = Session(0)
          ..me = {'id': 1}
          ..api = Telegram((r) async {
            requests.add(r);
            return switch (r['@type']) {
              'getChatActiveStories' => {
                'max_read_story_id': 4,
                'stories': [
                  {'story_id': 4},
                  {'story_id': 9},
                ],
              },
              'getStory' => {
                'content': {
                  '@type': 'storyContentPhoto',
                  'photo': {
                    'sizes': [
                      {
                        'width': 60,
                        'photo': {'id': 2},
                      },
                      {
                        'width': 840,
                        'photo': {'id': 3},
                      },
                    ],
                  },
                },
              },
              'downloadFile' => {
                'local': {'is_downloading_completed': false},
              },
              _ => {'@type': 'ok'},
            };
          });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Builder(
              builder: (c) => TextButton(
                onPressed: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) => Stories(s, false, poster: 2, direct: true),
                  ),
                ),
                child: const Text('Go'),
              ),
            ),
          ),
        );
        await t.tap(find.text('Go'));
        await t.pumpAndSettle();
        expect(
          requests.firstWhere((r) => r['@type'] == 'openStory')['story_id'],
          9,
        );
        expect(requests.last['file_id'], 3);
        await t.tap(find.byIcon(Icons.refresh));
        await t.pumpAndSettle();
        expect(
          requests.where((r) => r['@type'] == 'downloadFile'),
          hasLength(2),
        );
        await t.pageBack();
        await t.pumpAndSettle();
        expect(requests.last['@type'], 'closeStory');
        expect(find.text('Go'), findsOneWidget);
      },
    );
    testWidgets(
      '$platform pin management checks rights and removes only selected pin',
      (t) async {
        final requests = <Json>[];
        bool pinned = true;
        final s = Session(0)
          ..me = {'id': 1}
          ..api = Telegram((r) async {
            requests.add(r);
            if (r['@type'] == 'getMessageProperties') {
              return {'can_be_pinned': true};
            }
            if (r['@type'] == 'unpinChatMessage') {
              pinned = false;
              return {'@type': 'ok'};
            }
            return {
              'total_count': pinned ? 1 : 0,
              'messages': [
                if (pinned)
                  {
                    'id': 7,
                    'chat_id': 12,
                    'is_pinned': true,
                    'date': 100,
                    'content': {
                      '@type': 'messageText',
                      'text': {'text': 'Pinned sample'},
                    },
                  },
              ],
            };
          });
        s.chats[12] = {'id': 12, 'title': 'Room'};
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Search(s, chat: 12, startFilter: 'Pinned'),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Unpin all'), findsOneWidget);
        await t.longPress(find.text('Pinned sample', findRichText: true));
        await t.pumpAndSettle();
        await t.tap(find.text('Unpin'));
        await t.pumpAndSettle();
        expect(
          requests
              .where((v) => v['@type'] == 'unpinChatMessage')
              .single['message_id'],
          7,
        );
        expect(requests.any((v) => v['@type'] == 'deleteMessages'), false);
        expect(find.text('Unpin all'), findsNothing);
      },
    );
  }
}
