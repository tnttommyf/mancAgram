import 'package:mancagram/appearance.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/hub.dart';
import 'package:mancagram/sports.dart';

import 'room_test.dart' show TestSession;

void main() {
  const source = String.fromEnvironment('PORTAL_SAMPLES');
  if (source.isNotEmpty) {
    String sample(String k) => File('$source/$k').readAsStringSync();
    test('Live snapshots: Queensberry, WBA, UFC, match details', () {
      final events = combatSchedule('queen', sample('qq'));
      expect(
        events.singleWhere(
          (e) => e['title'].contains('Dubois') && e['title'].contains('Parker'),
        )['date'],
        '2027-01-30',
      );
      final ufc = officialRanking('ufcranks', sample('ufcweb'));
      expect(ufc.length, greaterThan(8));
      expect(ufc.where((r) => r['name'].contains('Pound')), isNotEmpty);
      final wba = officialRanking('wba-direct', sample('wba'));
      expect(wba.length, greaterThan(10));
      final game = jsonDecode(sample('donegame'));
      expect(gameDetails(game, game['header']['id']).length, greaterThan(4));
      expect(() => gameDetails(game, 'other'), throwsFormatException);
    });
  }
  test('Article fallback requires an exact name and a sport', () {
    expect(
      sportArticleSubject({'topic': 'mma', 'title': 'Islam Makhachev debut'}),
      'Islam Makhachev',
    );
    expect(
      sportArticleSubject({'topic': 'mma', 'title': 'Makhachev debut'}),
      isNull,
    );
    expect(
      sportArticleSubject({'topic': 'music', 'title': 'Islam Makhachev debut'}),
      isNull,
    );
  });
  test('Major matches overseas remain prominent', () {
    expect(
      sportPriority({'venue': 'Tokyo', 'title': 'World title fight'}),
      greaterThan(sportPriority({'venue': 'London'})),
    );
    expect(
      sportPriority({'venue': 'Dubai'}),
      greaterThan(sportPriority({'venue': 'Tokyo'})),
    );
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final bright in Brightness.values) {
      testWidgets('Real banner and Kabayel photos $platform $bright', (
        t,
      ) async {
        final s = TestSession();
        addTearDown(s.events.close);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences.theme(bright).copyWith(platform: platform),
            home: Scaffold(
              body: Column(
                children: [
                  for (final area in activeSports)
                    SportBanner(area, open: () {}),
                  const SizedBox(
                    width: 85,
                    height: 80,
                    child: SportImage(
                      {},
                      person: 'Agit Kabayel',
                      height: 76,
                      compact: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        await t.pumpAndSettle();
        expect(
          t
              .widgetList<RawImage>(find.byType(RawImage))
              .where((e) => e.image != null)
              .length,
          greaterThanOrEqualTo(13),
        );
        expect(t.takeException(), isNull);
      });
    }
    testWidgets(
      'Result, athlete colors, match details and full fight card $platform',
      (t) async {
        await t.binding.setSurfaceSize(const Size(350, 790));
        addTearDown(() => t.binding.setSurfaceSize(null));
        Widget star(String name) => const SizedBox.shrink();
        final first = {
          'pair': [
            {'name': 'Anthony Joshua'},
            {'name': 'Tyson Fury'},
          ],
          'section': 'Main Event',
          'result': 'Winner: Anthony Joshua by TKO',
        };
        final second = {
          'pair': [
            {'name': 'Daniel Dubois'},
            {'name': 'Joseph Parker'},
          ],
          'section': 'Undercard',
        };
        final row = <String, dynamic>{
          'title': 'Test card',
          'source': 'Test',
          'date': '2024-01-01',
          'fights': [second, first],
          'finished': true,
        };
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: ListView(
                children: [
                  SportFixture(
                    row,
                    'DE',
                    star,
                    (f) => duel(f, star, null, boxing: true),
                  ),
                ],
              ),
            ),
          ),
        );
        expect(
          t.widget<Text>(find.text('Anthony Joshua')).style?.color,
          Colors.green,
        );
        expect(
          t.widget<Text>(find.text('Tyson Fury')).style?.color,
          Colors.red,
        );
        expect(find.text('Joseph Parker'), findsNothing);
        await t.tap(find.text('Test card'));
        await t.pumpAndSettle();
        expect(find.text('Joseph Parker'), findsOneWidget);
        expect(
          t.getTopLeft(find.text('Main Event')).dy,
          lessThan(t.getTopLeft(find.text('Undercard')).dy),
        );
        expect(t.takeException(), isNull);
      },
    );
    if (source.isNotEmpty) {
      testWidgets('Live rankings, titles and table $platform', (t) async {
        await t.binding.setSurfaceSize(const Size(350, 790));
        addTearDown(() => t.binding.setSurfaceSize(null));
        String sample(String k) => File('$source/$k').readAsStringSync();
        List<Map<String, dynamic>> rows(String k) =>
            List<Map<String, dynamic>>.from(jsonDecode(sample(k)));
        for (final k in [
          'rank',
          'pound',
          'ufcranks',
          'wba-direct',
          'wba-women',
        ]) {
          final data = k.startsWith('wba')
              ? officialRanking(
                  k,
                  sample(k == 'wba-direct' ? 'wba' : 'wba-female-ranking'),
                )
              : rows(k);
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: RankList(data, k, key: ValueKey(k)),
                ),
              ),
            ),
          );
          expect(find.byType(DropdownButton<int>), findsWidgets);
          expect(find.byType(ExpansionTile), findsNothing);
          expect(t.takeException(), isNull);
        }
        final titles = rows('holders-WBC');
        expect(
          championRows(
            titles,
          ).any((r) => r['holder'] == 'Agit Kabayel' && r['interim'] != true),
          isTrue,
        );
        expect(
          championRows(titles).any((r) => r['holder'] == 'Ryad Merhy'),
          isTrue,
        );
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: SingleChildScrollView(child: champions(titles)),
            ),
          ),
        );
        expect(find.text('Agit Kabayel'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
    testWidgets('Open and leave all 18 sport pages on $platform', (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      await t.binding.setSurfaceSize(const Size(375, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      for (final area in activeSports) {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: SportMenu(s, area),
          ),
        );
        for (int i = 0; i < 6; i++) {
          final tile = find
              .descendant(
                of: find.byType(GridView),
                matching: find.byType(InkWell),
              )
              .at(i);
          await t.tap(tile);
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
          expect(find.byType(BackButton), findsWidgets, reason: '$area $i');
          expect(t.takeException(), isNull, reason: '$area $i');
          await t.tap(find.byType(BackButton).first);
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
          expect(t.takeException(), isNull, reason: '$area $i');
        }
      }
    });
    testWidgets('German title groups and interim status $platform', (t) async {
      await t.pumpWidget(
        MaterialApp(
          locale: const Locale('de'),
          supportedLocales: const [Locale('de'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: champions([
              {'holder': 'Test A', 'group': 'Men', 'division': 'A'},
              {
                'holder': 'Test B',
                'group': 'Women',
                'division': 'B',
                'interim': true,
              },
            ]),
          ),
        ),
      );
      expect(find.text('Frauen'), findsOneWidget);
      expect(find.text('Männer'), findsOneWidget);
      expect(find.textContaining('Interim-Weltmeister'), findsOneWidget);
    });
    testWidgets('Six equal tiles for each sport $platform', (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      await t.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      for (final area in activeSports) {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: SportMenu(s, area),
          ),
        );
        final tiles = find.descendant(
          of: find.byType(GridView),
          matching: find.byType(InkWell),
        );
        expect(tiles, findsNWidgets(6));
        for (var i = 1; i < 6; i++) {
          expect(t.getSize(tiles.at(i)), t.getSize(tiles.first));
        }
        expect(t.takeException(), isNull);
      }
    });
  }
}
