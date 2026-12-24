import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/global_search.dart';
import 'package:mancagram/reaction_people.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/images.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final dark in [true, false]) {
    testWidgets('Global search, reactions and caption contrast dark=$dark', (
      t,
    ) async {
      final s = TestSession()..me = {'id': 1};
      addTearDown(s.events.close);
      final calls = <Json>[];
      s.users[2] = {'id': 2, 'first_name': 'Testperson'};
      s.api = Telegram((r) async {
        calls.add(r);
        if (r['@type'] == 'searchContacts') {
          return {
            'user_ids': [2],
          };
        }
        if (r['@type'] == 'getMessageAddedReactions') {
          return {
            'reactions': [
              {
                'sender_id': {'user_id': 2},
                'type': {'emoji': '🎉'},
              },
            ],
          };
        }
        return {};
      });
      Widget app(Widget w) => MaterialApp(
        theme: s.preferences.theme(dark ? Brightness.dark : Brightness.light),
        home: Finish.from(s.preferences, Scaffold(body: w)),
      );
      await t.pumpWidget(app(GlobalLookup(s, initial: 'Test')));
      await t.pumpAndSettle();
      expect(find.text('Testperson'), findsOneWidget);
      expect(calls.any((x) => x['@type'] == 'createPrivateChat'), isFalse);
      await t.tap(find.text('Apps'));
      await t.pumpAndSettle();
      expect(find.text('Testperson'), findsNothing);
      expect(find.text('Test'), findsOneWidget);
      final msg = <String, dynamic>{
        'chat_id': 2,
        'id': 3,
        'interaction_info': {
          'reactions': {
            'can_get_added_reactions': true,
            'reactions': [
              {
                'type': {'emoji': '🎉'},
                'total_count': 1,
              },
            ],
          },
        },
      };
      await t.pumpWidget(app(ReactionPeople(s, msg)));
      await t.pumpAndSettle();
      expect(find.text('Testperson'), findsOneWidget);
      await t.tap(find.text('🎉 1'));
      await t.pumpAndSettle();
      expect(
        calls.lastWhere(
          (x) => x['@type'] == 'getMessageAddedReactions',
        )['reaction_type']['emoji'],
        '🎉',
      );
      await t.pumpWidget(
        app(
          SingleChildScrollView(
            child: CaptionSurface(
              s.preferences,
              false,
              RichMessage(
                {
                  'text': 'Titel\n${"Nachricht 🎉 " * 180}',
                  'entities': [
                    {
                      'offset': 0,
                      'length': 5,
                      'type': {'@type': 'textEntityTypeBold'},
                    },
                  ],
                },
                session: s,
                photoChat: 2,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final c = t.element(find.byType(RichMessage));
      expect(CaptionSurface.ground(c, s.preferences, false).a, 1);
      expect(photoScale(1600, 500), lessThan(1));
      expect(photoScale(800, 1600), lessThan(1));
      expect(t.takeException(), isNull);
    });
  }
}
