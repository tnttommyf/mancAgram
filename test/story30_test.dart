import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform Telegram emoji codes, add and undo without leaving story',
      (t) async {
        final requests = <Json>[];
        final pauses = <bool>[];
        final api = Telegram((r) async {
          requests.add(r);
          if (r['@type'] == 'getStoryAvailableReactions') {
            return {
              'top_reactions': [
                for (final emoji in ['❤', '👏', '❤', '🔥'])
                  {
                    'type': {'@type': 'reactionTypeEmoji', 'emoji': emoji},
                    'needs_premium': emoji == '🔥',
                  },
              ],
            };
          }
          return {'@type': 'ok'};
        });
        final options = availableStoryEmoji(api);
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: StoryReactions(
                api,
                {'story_poster_chat_id': 3, 'story_id': 17},
                {},
                options,
                pauses.add,
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('❤'), findsOneWidget);
        expect(find.text('🔥'), findsNothing);
        await t.tap(find.text('❤'));
        await t.pumpAndSettle();
        expect(requests.last['@type'], 'setStoryReaction');
        expect(requests.last['reaction_type']['emoji'], '❤');
        expect(requests.last['story_id'], 17);
        expect(requests.last['story_poster_chat_id'], 3);
        await t.tap(find.text('❤'));
        await t.pumpAndSettle();
        expect(requests.last['reaction_type'], isNull);
        expect(pauses, [true, false, true, false]);
        expect(find.text('👏'), findsOneWidget);
      },
    );
  }
}
