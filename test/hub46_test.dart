import 'package:mancagram/hub_topics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Hub opt-in and separate topic selections', () {
    final p = TestSession().preferences;
    expect(areasByTopic.length, 15);
    for (final a in areasByTopic.values) {
      expect(sectionSelection(p, a), isEmpty);
      expect(sectionsFor(a), isNotEmpty);
    }
    p.options['hubParts/mancTech'] = ['Apple'];
    expect(sectionSelection(p, 'mancTech'), ['Apple']);
    expect(sectionSelection(p, 'mancCinema'), isEmpty);
    expect(inSection('tech', 'Apple', {'title': 'Apple iPhone'}), isTrue);
  });

  test('Only explicit calendar selections and active leagues', () {
    final o = <String, dynamic>{};
    expect(calendarKeys(o), isEmpty);
    o.addAll({
      'sports': ['Fußball', 'MMA & UFC'],
      'leagues': ['bl1'],
      'calendarMMA': ['ufc'],
      'hub/mancMMA': true,
    });
    expect(calendarKeys(o), ['ufc']);
    o['hub/mancBall'] = true;
    expect(calendarKeys(o), containsAll(['ufc', 'bl1']));
    o['hub/mancBall'] = false;
    expect(calendarKeys(o), ['ufc']);
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('Real calendar month year and events $platform', (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      final today = DateTime.now();
      final str = today.toString().substring(0, 10);
      await t.pumpWidget(
        MaterialApp(
          theme: appThemes(s.preferences).dark.copyWith(platform: platform),
          home: Scaffold(
            body: ListView(
              children: [
                HubMonth(
                  [
                    {'title': 'Termin', 'date': str, 'result': 'hidden'},
                  ],
                  (_, _) => const SizedBox(),
                  'DE',
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Termin'), findsOneWidget);
      expect(find.textContaining('hidden'), findsNothing);
      for (final key in ['Next month', 'Previous month', 'Next year', 'Previous year']) {
        await t.tap(find.byTooltip(key));
        await t.pumpAndSettle();
        expect(
          find.text('Termin'),
          key.startsWith('Previous') ? findsOneWidget : findsNothing,
        );
      }
    });
  }
}
