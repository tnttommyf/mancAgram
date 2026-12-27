import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/hub.dart';
import 'package:mancagram/sports.dart';

import 'room_test.dart' show TestSession;

void main() {
  test(
    'Only one derived calendar, always last, even with old order and flags',
    () {
      final p = TestSession().preferences;
      p.options.addAll({
        'hubOrder46': ['mancCalendar', 'mancSpace'],
        'hub/mancCalendar': true,
        'hub/mancSpace': true,
      });
      expect(visibleHub(p).map((e) => e.key), ['mancSpace']);
      for (final k in sportNames.keys) {
        p.options['hub/$k'] = true;
        p.options['sports'] = [legacySports[k] ?? sportNames[k]];
        expect(calendarKeys(p.options), isNotEmpty);
        final visible = visibleHub(p).map((e) => e.key).toList();
        expect(visible.last, 'mancCalendar');
        expect(visible.where((k) => k == 'mancCalendar'), hasLength(1));
        p.options['hub/$k'] = false;
        expect(calendarKeys(p.options), isEmpty);
      }
    },
  );
  test('regional listing includes only confirmed information', () {
    expect(
      calendarDetails({
        'teams': ['A', 'B'],
        'broadcasts': {
          'DE': {'tv': 'ABC', 'streaming': 'DEF', 'ppv': '5 €'},
          'GB': 'X',
        },
      }, 'DE'),
      ['A – B', 'TV · ABC', 'Streaming · DEF', 'PPV · 5 €'],
    );
  });
}
