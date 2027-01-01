import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/date_settings.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Promoter date without a start time does not imply midnight or worldwide coverage', () {
    final card = promoterBoxing(
      '''<script data-page="app" type="application/json">{"props":{"events":{"data":[{"startsAt":"2027-02-20","sport":"boxing","startTimeTba":true,"title":"A vs B","liveOn":{"uk":["Sky Sports"]}}]}}}</script>''',
    ).single;
    expect(card['date'], '2027-02-20');
    expect(card.containsKey('start'), isFalse);
    expect(card['broadcasts'], {'GB': 'Sky Sports'});
  });
  test('regional listing matches overnight, not conference, repeat or other season', () {
    const text = '''<div class="schedule__date"><div class="schedule__month">January</div><div class="schedule__day"><span>10</span></div></div>
 <div class="standard-rail"><a href="/de-DE/home/a"><span data-testid="standard-rail__tile__name">Falzon vs. Serrano</span></a>
 <a href="/de-DE/home/b"><span data-testid="standard-rail__tile__name">Serrano vs. Falzon: Pressekonferenz</span></a></div>''';
    final de = daznProgramme(text, 'DE', DateTime.utc(2027, 1, 1));
    expect(de.length, 1);
    expect(daznProgramme(text, 'GB', DateTime.utc(2027, 1, 1)), isEmpty);
    final card = januaryBoxing().first..remove('broadcasts');
    expect(withBoxTimes(card, de)['broadcasts'], {
      'DE': {'streaming': 'DAZN'},
    });
    expect(
      withBoxTimes({...card, 'date': '2026-01-09'}, de)['broadcasts'],
      isNull,
    );
    expect(
      withBoxTimes({...card, 'status': 'cancelled'}, de)['broadcasts'],
      isNull,
    );
  });
  testWidgets(
    'Editorial ringwalk separate from official start and localized across midnight',
    (t) async {
      final schedule = editorialBoxing(
        '''<article class="rs-card"><div class="rs-top"><time datetime="2027-01-09"></time></div>
 <div class="rsd-card-head"><h3>Skye Falzon vs. Amanda Serrano</h3></div>
 <div class="rsd-time"><span class="rs-broadcast-label">Estimated ring walks</span><time datetime="2027-01-09T22:45:00-05:00"></time></div>
 <div class="rsd-time"><span class="rs-broadcast-label">Confirmed main card start</span><time datetime="2027-01-09T22:00:00"></time></div></article>''',
      );
      final e = withBoxTimes(januaryBoxing().first, schedule);
      expect(e['start'], '2027-01-09T21:15:00Z');
      expect(e['reportedMain'], isNull);
      expect(e['fights'].length, 2);
      AppTime.configure({'timeZone68': 'Europe/Berlin'});
      addTearDown(() => AppTime.configure({}));
      await t.pumpWidget(
        MaterialApp(home: Scaffold(body: Transmission(e, 'DE'))),
      );
      expect(find.textContaining('04:45'), findsOneWidget);
      expect(find.textContaining('02:00'), findsOneWidget);
      expect(find.textContaining('22:15'), findsOneWidget);
    },
  );
}
