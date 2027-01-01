import 'package:mancagram/story_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('Saved owner story, audience and menu $platform', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final s = Session(0)..me = {'id': 1, 'first_name': 'Owner'};
      s.users[2] = {'id': 2, 'first_name': 'Viewer'};
      s.users[3] = {'id': 3, 'first_name': 'Reader'};
      final row = <String, dynamic>{
        'id': 5,
        'date': 10000,
        'poster_chat_id': 1,
        'is_posted_to_chat_page': true,
        'content': {'@type': 'storyContentUnsupported'},
        'caption': {'text': 'Hello'},
        'can_get_interactions': true,
        'can_be_edited': true,
        'can_be_deleted': true,
        'can_set_privacy_settings': true,
        'can_toggle_is_posted_to_chat_page': true,
        'interaction_info': {
          'view_count': 2,
          'reaction_count': 1,
          'recent_viewer_user_ids': [2, 3],
        },
      };
      final calls = <String>[];
      s.api = Telegram((r) async {
        calls.add(r['@type']);
        switch (r['@type']) {
          case 'getChatPostedToChatPageStories':
            return {
              'total_count': 1,
              'stories': [row],
            };
          case 'getStory':
            return row;
          case 'getStoryInteractions':
            return {
              'next_offset': '',
              'interactions': [
                for (final uid in [2, 3])
                  {
                    'actor_id': {'@type': 'messageSenderUser', 'user_id': uid},
                    'interaction_date': 15000,
                    'type': {
                      '@type': 'storyInteractionTypeView',
                      if (uid == 2)
                        'chosen_reaction_type': {
                          '@type': 'reactionTypeEmoji',
                          'emoji': '🔥',
                        },
                    },
                  },
              ],
            };
          default:
            return {'@type': 'ok'};
        }
      });
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ListView(children: [StoryGallery(s, 1)])),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsNothing);
      await t.tap(find.byIcon(Icons.image_outlined));
      await t.pumpAndSettle();
      expect(find.byType(StoryGuard), findsOneWidget);
      expect(find.text('Your story'), findsOneWidget);
      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Edit caption'), findsNothing);
      await t.tap(find.text('2 views'));
      await t.pumpAndSettle();
      expect(find.text('Reader'), findsOneWidget);
      await t.tap(find.text('Reactions'));
      await t.pumpAndSettle();
      expect(find.text('Viewer'), findsOneWidget);
      expect(find.text('🔥'), findsOneWidget);
      expect(find.text('Reader'), findsNothing);
      await t.tapAt(const Offset(10, 12));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.favorite));
      await t.pumpAndSettle();
      expect(find.text('Reader'), findsNothing);
      await t.tapAt(const Offset(10, 12));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.more_vert));
      await t.pumpAndSettle();
      for (final name in [
        'Edit caption',
        'Change audience',
        'Remove from gallery',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      await t.tapAt(const Offset(10, 12));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.close));
      await t.pumpAndSettle();
      expect(find.byType(StoryGuard), findsNothing);
      expect(calls, contains('closeStory'));
      expect(calls, isNot(contains('deleteStory')));
    }, variant: TargetPlatformVariant.only(platform));
  }
}
