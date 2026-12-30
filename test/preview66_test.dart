import 'package:mancagram/hub_magazine.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' show accounts;
import 'package:mancagram/hub.dart';

import 'package:mancagram/hub_covers.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/preview_identity.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Every category has a local picture and a credit', () {
    for (final key in [...hubAreas.keys, 'mancCalendar']) {
      final item = hubCovers[key]!;
      expect(File('assets/hub66/${item.first}').lengthSync(), greaterThan(0));
      expect(item[1], isNotEmpty);
      expect(item[2], isNotEmpty);
      expect(item.last, startsWith('https://commons.wikimedia.org/'));
      expect(hubSections[key], isNotEmpty);
    }
  });
  test('Fight countdown respects local day and available precision', () {
    final t = DateTime(2026, 1, 1, 23);
    expect(fightCountdown({'date': '2026-01-02'}, t), 'Morgen');
    expect(
      fightCountdown({
        'start': t.add(const Duration(minutes: 90)).toIso8601String(),
      }, t),
      contains('1 Std. 30 Min.'),
    );
    expect(fightCountdown({'finished': true, 'date': '2026-01-02'}, t), isNull);
    expect(
      fightWeights({
        'fights': [
          {'info': 'WBA Super Featherweight Title'},
        ],
      }),
      {'super featherweight'},
    );
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Account-local preview and neutral fallback $platform', (
      t,
    ) async {
      final original = accounts.active;
      addTearDown(() {
        accounts.sessions.clear();
        accounts.active = original;
      });
      final a = TestSession()..me = {'id': 1, 'first_name': 'Konto A'};
      final b = TestSession()..me = {'id': 2, 'first_name': 'Konto B'};
      accounts.sessions.addAll({0: a, 1: b});
      accounts.active = 0;
      FlutterSecureStorage.setMockInitialValues({});
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(body: PreviewPerson(session: a)),
        ),
      );
      expect(find.text('Konto A'), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      await accounts.select(1);
      await t.pump();
      expect(find.text('Konto B'), findsOneWidget);
      expect(find.text('Konto A'), findsNothing);
      expect(a.dispatched, isEmpty);
      expect(b.dispatched, isEmpty);
    });
    testWidgets('Full width calendar and sport banners $platform', (t) async {
      await t.binding.setSurfaceSize(const Size(400, 1350));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final s = TestSession();
      s.preferences.options.addAll({
        'hub/mancBox': true,
        'hub/mancCrime': true,
        'sports': ['Boxen'],
        'hubOrder46': ['mancCrime', 'mancBox'],
      });
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(body: Hub(s, () {})),
        ),
      );
      final tiles = find.byType(SportBanner);
      expect(find.byType(TodaySport), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Radio')).dy,
        lessThan(t.getTopLeft(find.text('Podcasts')).dy),
      );
      expect(t.widgetList<SportBanner>(tiles).map((w) => w.area), activeSports);
      for (final tile in tiles.evaluate()) {
        expect(t.getSize(find.byWidget(tile.widget)), t.getSize(tiles.first));
      }
      expect(
        t.getSize(tiles.first).width,
        t.getSize(find.byType(TodaySport)).width,
      );
      expect(find.text('mancCrime'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
