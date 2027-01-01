import 'package:mancagram/story_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/media_days.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final owner in [1, 2]) {
      testWidgets('profile $owner saved stories only, newest first $platform', (
        t,
      ) async {
        final s = Session(0)..me = {'id': 1};
        final offsets = <int>[];
        s.api = Telegram((r) async {
          expect(r['@type'], 'getChatPostedToChatPageStories');
          expect(r['chat_id'], owner);
          final start = r['from_story_id'] == 0 ? 19 : 9;
          offsets.add(start);
          return {
            'total_count': 19,
            'stories': <Json>[
              for (int i = start; i > (start == 19 ? 9 : 0); i--)
                {
                  'id': i,
                  'poster_chat_id': owner,
                  'date': i,
                  'interaction_info': {'view_count': 12345},
                  'content': {
                    'video': {'duration': i},
                  },
                  'is_posted_to_chat_page': true,
                },
              if (start == 9)
                {
                  'id': 40,
                  'poster_chat_id': owner,
                  'date': 40,
                  'is_posted_to_chat_page': false,
                },
            ],
          };
        });
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(body: ListView(children: [StoryGallery(s, owner)])),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(StoryGuard), findsNothing);
        Future<void> tap(String title) async {
          await t.ensureVisible(find.text(title));
          await t.pumpAndSettle();
          await t.tap(find.text(title));
          await t.pumpAndSettle();
        }

        expect(find.text('Page 1 of 3'), findsOneWidget);
        expect(find.byType(GalleryDuration), findsNWidgets(9));
        expect(find.text('0:19'), findsOneWidget);
        expect(find.text('12345'), owner == 1 ? findsNWidgets(9) : findsNothing);
        await tap('Next');
        expect(find.text('Page 2 of 3'), findsOneWidget);
        expect(find.text('0:10'), findsOneWidget);
        expect(find.byType(GalleryDuration), findsNWidgets(9));
        await tap('Next');
        expect(find.text('Page 3 of 3'), findsOneWidget);
        expect(find.text('0:01'), findsOneWidget);
        expect(find.byType(GalleryDuration), findsOneWidget);
        await tap('Back');
        expect(find.text('Page 2 of 3'), findsOneWidget);
        await tap('First');
        expect(find.text('Page 1 of 3'), findsOneWidget);
        expect(offsets, [19, 9]);
      }, variant: TargetPlatformVariant.only(platform));
    }
  }
}
