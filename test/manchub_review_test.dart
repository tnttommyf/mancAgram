import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/hub_topics.dart';
import 'package:mancagram/hub.dart';
import 'package:mancagram/hub_audio.dart' show episodeDate;
import 'package:mancagram/sports.dart';
import 'package:mancagram/world.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Initial opt-in only populates content, including sports, never alerts or calendar', () {
    final s = TestSession();
    addTearDown(s.events.close);
    final p = s.preferences;
    final before = Map.of(p.options);
    for (final area in hubAreas.keys.where((v) => sectionsFor(v).isNotEmpty)) {
      setHubArea(p, area, true);
      expect(sectionSelection(p, area), sectionsFor(area));
      p.set('hubParts/$area', <String>[]);
      setHubArea(p, area, false);
      setHubArea(p, area, true);
      expect(sectionSelection(p, area), isEmpty);
    }
    expect(
      p.options.keys.where(
        (k) =>
            !before.containsKey(k) &&
            !k.startsWith('hub/') &&
            !k.startsWith('hubParts/'),
      ),
      isEmpty,
    );
  });
  test('Saved subset, political filter, archives and programme time zones', () {
    final s = TestSession();
    addTearDown(s.events.close);
    s.preferences.options['hubParts/f1'] = ['Ergebnisse'];
    setHubArea(s.preferences, 'f1', true);
    expect(sectionSelection(s.preferences, 'f1'), ['Ergebnisse']);
    expect(
      inSection('fun', 'Memes', {
        'title': 'Witziges Meme',
        'summary': 'Bundestag',
      }),
      isFalse,
    );
    expect(inSection('fun', 'Memes', {'title': 'Lustiges Katzenmeme'}), isTrue);
    expect(
      inSection('crime', 'Historische Fälle', {
        'tag': 'Historische Fälle · Archiv',
      }),
      isTrue,
    );
    expect(
      inSection('mystery', 'Paranormales', {
        'tag': 'Paranormales · Unbestätigt',
      }),
      isTrue,
    );
    expect(
      episodeDate('Fri, 25 Dec 2026 01:01:00 +0100'),
      DateTime.utc(2026, 12, 25, 0, 1),
    );
  });
  test('Champion filter excludes former holders and vacancies', () {
    expect(
      championRows([
        {
          'columns': ['Nr.', 'Name', 'Titelzeit', 'Verteidigungen'],
          'name': 'Test',
          'rows': [
            ['1', 'A', '2026 – present', '3'],
            ['2', 'B', '2025 – 2026', '5'],
          ],
        },
      ]).single['holder'],
      'A',
    );
    expect(
      championRows([
        {
          'columns': ['Division', 'Champion', 'Since'],
          'name': 'Current champions',
          'rows': [
            ['A', 'Vacant', '2026'],
          ],
        },
      ]),
      isEmpty,
    );
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    Widget frame(Widget child) => MaterialApp(
      theme: ThemeData(platform: platform),
      home: Scaffold(body: ListView(children: [child])),
    );
    testWidgets('Regional coverage and no leaking broadcaster $platform', (
      t,
    ) async {
      final e = <String, dynamic>{
        'title': 'Test',
        'venue': 'Prague',
        'broadcasts': {
          'DE': {
            'providers': [
              {'name': 'RTL+', 'url': 'https://plus.rtl.de/'},
            ],
          },
        },
      };
      await t.pumpWidget(frame(Transmission(e, 'DE')));
      expect(find.text('RTL+'), findsOneWidget);
      await t.pumpWidget(frame(Transmission(e, 'GB')));
      expect(find.text('RTL+'), findsNothing);
      expect(find.textContaining('No confirmed details'), findsOneWidget);
    });
    testWidgets('No unlicensed full text or misleading duplicate $platform', (
      t,
    ) async {
      await t.pumpWidget(
        frame(
          ArticleReader(
            {
              'body': 'Kurz',
              'summary': 'Kurz',
              'fullTextAllowed': true,
              'url': 'https://example.org/',
            },
            'Kurz',
            true,
            () {},
          ),
        ),
      );
      expect(
        find.textContaining('Kein freigegebener Volltext'),
        findsOneWidget,
      );
      expect(find.text('Kurz'), findsOneWidget);
    });
    testWidgets('Champion cards and F1 standings $platform', (t) async {
      final list = <Map<String, dynamic>>[
        {
          'name': 'Test',
          'team': 'Team',
          'kind': 'Driver',
          'position': '1',
          'points': '20',
          'season': '2026',
          'round': '2',
        },
      ];
      await t.pumpWidget(
        frame(Column(children: raceViews(list, 'Fahrerwertung'))),
      );
      expect(find.text('20 Pkt.'), findsOneWidget);
      await t.pumpWidget(
        frame(
          champions([
            {'group': 'Women', 'holder': 'Test', 'division': 'Klasse'},
          ]),
        ),
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.text('Frauen'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
