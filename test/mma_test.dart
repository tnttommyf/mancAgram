import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/hub.dart';
import 'package:mancagram/mma.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('MMA card, favorite, visibility, back on $platform', (t) async {
      final s = TestSession()..me = {'id': 1};
      addTearDown(s.events.close);
      final p = s.preferences;
      p.set('hubParts/mancMMA', ['Fightcards', 'Favoriten']);
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Future<List<Json>> request(String k) async => k != 'ufc'
          ? []
          : [
              {
                'title': 'Testkarte',
                'url': 'https://example.org',
                'source': 'UFC',
                'start': '2099-01-03T22:00:00Z',
                'fights': [
                  {
                    'section': 'Prelims',
                    'info': '',
                    'result': '',
                    'pair': [
                      {'name': 'Fighter A'},
                      {'name': 'Fighter B'},
                    ],
                  },
                ],
              },
            ];
      await t.pumpWidget(
        MaterialApp(
          theme: appThemes(p).dark.copyWith(platform: platform),
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) => MmaPage(s, request: request),
                  ),
                ),
                child: const Text('Hub'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Hub'));
      await t.pumpAndSettle();
      await t.tap(find.text('Testkarte'));
      await t.pumpAndSettle();
      await t.tap(find.text('Prelims (1)'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Fighter A'));
      await t.tap(find.byTooltip('Lieblingskämpfer').first);
      await t.pumpAndSettle();
      expect(p.options['mmaFav'], ['Fighter A']);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Hub'), findsOneWidget);
      p.set('hub/mancMMA', false);
      await t.pumpWidget(
        MaterialApp(
          theme: appThemes(p).dark.copyWith(platform: platform),
          home: Scaffold(body: Hub(s, () {})),
        ),
      );
      expect(find.text('mancMMA'), findsOneWidget);
      expect(p.options['hub/mancMMA'], isFalse);
      expect(p.options['mmaFav'], ['Fighter A']);
      expect(t.takeException(), isNull);
    });
  }
}
