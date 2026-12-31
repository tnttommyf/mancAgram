import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Only exact sport aliases, preserving distinct Floyd identities', () {
    expect(sportPictureName(' Floyd Mayweather '), 'Floyd Mayweather Jr.');
    expect(sportPictureName('Matt Floyd'), 'Matt Floyd');
    expect(sportPictureName('FC Köln'), 'FC Cologne');
    expect(sportPictureName('Bayer 04 Leverkusen'), 'Bayer Leverkusen');
    expect(sportPictureName('Liverpool FC'), 'Liverpool');
    expect(
      sportTerms('ライト級 判定 3-0', 'de').replaceAll(RegExp(r' +'), ' '),
      'Leichtgewicht Punktentscheidung 3-0',
    );
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Verify real badge IDs and local portrait $platform', (
      t,
    ) async {
      const clubs = {
        'Bayer 04 Leverkusen': 131,
        'FC Köln': 122,
        'SC Freiburg': 126,
        'RB Leipzig': 11420,
        'FC Augsburg': 3841,
        'Eintracht Frankfurt': 125,
        'Arsenal': 359,
      };
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: Row(
              children: [
                for (final n in [...clubs.keys, 'Floyd Mayweather'])
                  Expanded(
                    child: SportImage(
                      const {},
                      person: n,
                      height: 62,
                      compact: true,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      for (final entry in clubs.entries) {
        final pictures = find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is SportImage && w.person == entry.key,
          ),
          matching: find.byType(HubPicture),
        );
        if (pictures.evaluate().isNotEmpty) {
          expect(
            t.widget<HubPicture>(pictures.first).uri.path,
            endsWith('/${entry.value}.png'),
          );
        } else {
          expect(
            find.descendant(
              of: find.byWidgetPredicate(
                (w) => w is SportImage && w.person == entry.key,
              ),
              matching: find.byType(Image),
            ),
            findsOneWidget,
          );
        }
      }
      final photo = find.bySemanticsLabel('Floyd Mayweather');
      expect(photo, findsOneWidget);
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump();
      expect(
        t
            .widgetList<RawImage>(find.byType(RawImage))
            .where((e) => e.image != null),
        isNotEmpty,
      );
    });
    testWidgets('Cache only translations with intact scores $platform', (
      t,
    ) async {
      final s = TestSession();
      addTearDown(s.events.close);
      int calls = 0;
      s.api = Telegram((r) async {
        calls++;
        return {'text': 'Tokyo 42'};
      });
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: Column(
              children: [
                for (final n in [42, 42, 45]) SportText(s, '東京 $n'),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Tokyo 42'), findsNWidgets(2));
      expect(find.text('東京 45'), findsOneWidget);
      expect(calls, 2);
    });
  }
}
