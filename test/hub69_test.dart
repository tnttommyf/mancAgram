import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/world.dart' show hubArticle;
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Only active sports and stable status after a reschedule', () {
    expect(
      activeKeys({
        'sports': ['Boxen', 'Formel 1'],
        'hub/mancBox': true,
        'hub/f1': true,
      }),
      isNot(contains('f1')),
    );
    final rows = calendarRows({
      'ufc': [
        {'id': 2, 'title': 'A', 'date': '2027-01-03'},
        {'id': 2, 'title': 'A', 'date': '2027-01-09', 'status': 'postponed'},
      ],
    }, includeChanges: true);
    expect(inactiveEvent(rows.single), isTrue);
    expect(rows.single['date'], '2027-01-09');
  });
  test('Event identity and undercard preserved across sources', () {
    final rows = combatSchedule(
      'guide',
      '<meta name="DC.date.issued" content="2026-12-29"><h3>Jan. 2: Bangkok, Thailand</h3><ul><li>A vs. B, exhibition</li><li>C vs. D, 12 rounds</li></ul>',
    );
    expect(rows.single['date'], '2027-01-02');
    final merged = calendarRows({
      'guide': rows,
      'queen': [
        {
          ...rows.first,
          'source': 'Queensberry',
          'fights': [rows.first['fights'][0]],
        },
      ],
    });
    expect(merged.single['fights'], hasLength(2));
  });
  const local = String.fromEnvironment('SPORT_SAMPLES');
  if (local.isNotEmpty) {
    test('Actual published schedules and league statistics', () {
      String sample(String id) => File('$local/$id').readAsStringSync();
      final feeds = {
        for (final e in {
          'queen': 'q',
          'guide': 'guide',
          'ksw': 'kswe',
          'rizin': 'rdate',
        }.entries)
          e.key: combatSchedule(e.key, sample(e.value)),
      };
      expect(
        kswRankings(sample('kswrank'), true).any((e) => e['interim'] == true),
        isTrue,
      );
      expect(kswRankings(sample('kswrank'), false), isNotEmpty);
      expect(rizinCard(sample('rfight')).length, greaterThan(8));
      expect(
        rizinCard(sample('rresult')).any((e) => e['winner'] != null),
        isTrue,
      );
      addPromoterCard(feeds['guide']!, sample('may'));
      expect(
        feeds['guide']!
            .singleWhere((e) => e['exhibition'] == true)['fights']
            .length,
        greaterThan(3),
      );
      expect(
        mergeGames([
          ...List<Map<String, dynamic>>.from(jsonDecode(sample('bl1'))),
          ...leagueSchedule(jsonDecode(sample('ger.1'))),
        ]).length,
        306,
      );
      final ksw = feeds['ksw']!.firstWhere((e) => e['title'].contains('125'));
      kswTime(ksw, sample('ksw125'));
      expect(ksw['start'], startsWith('2027-01-23T18:00'));
      expect(
        profileFacts(sample('dbreal'), 'Daniel Dubois', true),
        contains('Reichweite'),
      );
      expect(
        profileFacts(sample('fprofile'), 'Alex Pereira', false),
        contains('Siege · 13'),
      );
      expect(profileFacts(sample('fprofile'), 'Daniel Dubois', false), isEmpty);
      final events = calendarRows(feeds, includeChanges: true);
      final daniel = events.singleWhere(
        (e) => e['title'].contains('Dubois') && e['title'].contains('Parker'),
      );
      expect(daniel['date'], '2027-01-30');
      expect(daniel['venue'], contains('Manchester'));
      expect(
        events.singleWhere((e) => e['title'].contains('Mayweather'))['date'],
        '2027-01-02',
      );
      expect(leagueSchedule(jsonDecode(sample('esp202701'))), hasLength(45));
      expect(leagueTable(jsonDecode(sample('espteam')), 2026), hasLength(18));
      expect(playerRows(jsonDecode(sample('roster')), 2026, '132'), isNotEmpty);
      expect(playerRows(jsonDecode(sample('roster')), 2025, '132'), isEmpty);
    });
  }
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Hub details, navigation, no automatic browser $platform', (
      t,
    ) async {
      final s = TestSession();
      addTearDown(s.events.close);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(375, 812);
      addTearDown(t.view.reset);
      final match = {
        'title': 'Card',
        'calendarArea': 'mancBox',
        'date': DateTime.now().toString().substring(0, 10),
        'source': 'Test',
        'fights': [
          {
            'section': 'Main Event',
            'pair': [
              {'name': 'Anthony Joshua'},
              {'name': 'Tommy Fury'},
            ],
          },
        ],
      };
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: Scaffold(
            body: SingleChildScrollView(
              child: HubMonth([match], (_, _) => const SizedBox(), 'DE'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Card'));
      await t.tap(find.text('Card'));
      await t.pumpAndSettle();
      expect(find.text('Anthony Joshua'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      hubArticle(
        t.element(find.text('Card')),
        s,
        {'source': 'Test', 'url': 'https://example.org/'},
        'Heading',
        'Verified summary',
        'January',
      );
      await t.pumpAndSettle();
      expect(find.text('Verified summary'), findsOneWidget);
      expect(find.text('Open source'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Card'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
    for (final bright in Brightness.values) {
      testWidgets('Real portrait renders $platform $bright', (t) async {
        final s = TestSession();
        addTearDown(s.events.close);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences.theme(bright).copyWith(platform: platform),
            home: Scaffold(
              body: SportImage({}, person: 'Anthony Joshua', height: 130),
            ),
          ),
        );
        await t.runAsync(() async {
          final img = t.widget<Image>(find.byType(Image).first);
          await precacheImage(img.image, t.element(find.byType(Image).first));
        });
        await t.pumpAndSettle();
        expect(
          t.widget<RawImage>(find.byType(RawImage).first).image,
          isNotNull,
        );
      });
    }
  }
}
