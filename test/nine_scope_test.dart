import 'dart:convert';
import 'package:mancagram/skins.dart';
import 'package:mancagram/catalog.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart' show StickerTile;

import 'room_test.dart' show TestSession;

void main() {
  test('Reviewed styles keep stable IDs and respect new owner choices', () {
    final bundled = specialSkins.where((s) => !s.local).map(
        (s) => specialStyle('builtin-${s.art}', 'Boxing World', null));
    expect(bundled.where((x) => x == 'Classic Edition'), hasLength(54));
    expect(bundled.where((x) => x == 'Full Cover Edition'), hasLength(20));
    expect(bundled.where((x) => x == 'Blur Edition'), hasLength(19));
    expect(specialStyle('builtin-f12', 'Blur Edition', null), 'Blur Edition');
    expect(specialStyle('1b60fff00d3b5843396740c9b35476df', 'Abstract & Surreal', null), 'Blur Edition');
  });

  test(
    'Promoter UTC, deduplication, schedule replacement and cancellations',
    () {
      final mvp = mvpCalendar(
        '''<div class="event-card event-past event-boxing">
   <a href="https://www.mostvaluablepromotions.com/event/paul-vs-doumbe/"></a>
   <!-- Event Name --><p>Paul vs. Doumbé</p>
   <!-- Date --><h2>THURSDAY - DECEMBER 24, 2026</h2>
   <p data-et-time="1798138800"></p><!-- Location --><p>📍 Coca-Cola Arena, Dubai, UAE</p></div>''',
      ).single;
      expect(mvp['start'], '2026-12-24T19:00:00.000Z');
      expect(mvp['venue'], contains('Dubai'));
      final feed = calendarRows({
        'mvp': [mvp, mvp],
        'ufc': [
          {'eventId': 1, 'title': 'A', 'date': '2026-12-01'},
          {'eventId': 1, 'title': 'A', 'date': '2026-12-03'},
          {
            'eventId': 2,
            'title': 'B',
            'date': '2026-12-03',
            'status': 'cancelled',
          },
        ],
      });
      expect(feed.length, 2);
      expect(feed.last['date'], '2026-12-03');
      expect(
        kick(feed.first),
        DateTime.utc(2026, 12, 24, 19).toLocal().toString().substring(0, 16),
      );
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    Widget page(Widget body) => MaterialApp(
      theme: ThemeData(platform: platform),
      home: Scaffold(body: body),
    );
    testWidgets(
      'Calendar event, rights by region and no duplicate date $platform',
      (t) async {
        final events = calendarRows({
          'f1': [
            {
              'title': 'Test race',
              'date': DateTime.now().toString().substring(0, 10),
              'venue': 'Monaco',
              'broadcasts': {
                'GB': {'tv': 'GB fixture'},
                'DE': {'tv': 'DE fixture'},
              },
            },
          ],
        });
        for (final region in ['DE', 'GB']) {
          await t.pumpWidget(
            page(
              SingleChildScrollView(
                child: HubMonth(
                  events,
                  (_, _) => const Icon(Icons.alarm),
                  region,
                ),
              ),
            ),
          );
          expect(find.text('Monaco'), findsOneWidget);
          expect(find.textContaining('$region fixture'), findsOneWidget);
          expect(find.text('Test race'), findsOneWidget);
          expect(find.text(events.single['date']), findsNothing);
        }
      },
    );
    testWidgets('Champions, not rankings or collapsible divisions $platform', (
      t,
    ) async {
      final rows = championRows([
        {
          'columns': ['Nr.', 'Name', 'Titelzeit', 'Verteidigungen'],
          'name': 'Lightweight',
          'rows': [
            ['1', 'A', '2020 – 2021', '0'],
            ['2', 'B', '2021 – Present', '1'],
          ],
        },
      ]);
      expect(rows.single['holder'], 'B');
      await t.pumpWidget(
        page(
          champions([
            {...rows.single, 'group': 'Women'},
            {'holder': 'C', 'division': 'Heavyweight', 'group': 'Men'},
          ]),
        ),
      );
      expect(find.byType(ExpansionTile), findsNothing);
      expect(find.text('Frauen'), findsOneWidget);
      expect(find.text('Männer'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
      expect(find.text('Lightweight · 2021'), findsOneWidget);
    });
    testWidgets(
      'Special browsing, persistence independent of activation $platform',
      (t) async {
        String stored = '';
        final p = Preferences((json) async {
          stored = json;
        }, {});
        final key = p.rawSkin.key;
        final rows = specialEntries([
          {'id': 'one', 'name': 'Boxing', 'published': 12, 'category': 'Full Cover Edition'},
          {'id': 'two', 'name': 'Luxury', 'published': 45, 'category': 'Classic Edition'},
        ], []);
        await t.pumpWidget(
          page(
            CustomScrollView(
              slivers: [SpecialGrid(p, rows, (_, i) => Text(rows[i].name))],
            ),
          ),
        );
        await t.tap(find.byIcon(Icons.star_border).first);
        await t.pumpAndSettle();
        await p.pending;
        expect(
          Preferences(
            (_) async {},
            jsonDecode(stored),
          ).options['specialFavorites'],
          ['one'],
        );
        expect(p.rawSkin.key, key);
        expect(designThemes, ['Classic Edition', 'Full Cover Edition', 'Blur Edition']);
        Future<void> mode(String name) async {
          await t.tap(find.byType(DropdownButton<String>).first);
          await t.pumpAndSettle();
          await t.tap(find.text(name).last);
          await t.pumpAndSettle();
        }

        await mode('Meine Favoriten');
        expect(find.text('Luxury'), findsNothing);
        await mode('Zuletzt hinzugefügt');
        expect(
          t.getTopLeft(find.text('Luxury')).dx,
          lessThan(t.getTopLeft(find.text('Boxing')).dx),
        );
        await mode('Designstile');
        expect(find.text('Boxing'), findsNothing);
        expect(find.text('Luxury'), findsOneWidget);
        Future<void> style(String label) async {
          await t.tap(find.byType(DropdownButton<String>).last);
          await t.pumpAndSettle();
          await t.tap(find.text(label).last);
          await t.pumpAndSettle();
        }
        await style('Designstil 2 – Full Cover Edition');
        expect(find.text('Boxing'), findsOneWidget);
        expect(find.text('Luxury'), findsNothing);
        await style('Designstil 3 – Blur Edition');
        expect(find.text('Boxing'), findsNothing);
        expect(find.text('Luxury'), findsNothing);
        await style('Designstil 1 – Classic Edition');
        expect(specialStyle('one', 'Boxing World', 'Blur Edition'), 'Blur Edition');
        expect(specialStyle('one', 'Classic Edition', 'Blur Edition'), 'Classic Edition');
        expect(specialStyle('one', 'Boxing World', 'Ocean World'), isNull);
        p.set('specialCategory/one', 'Boxing World');
        await p.pending;
        final synced = specialEntries([
          {'id':'one', 'name':'Boxing', 'category':'Classic Edition'},
        ], []);
        await t.pumpWidget(page(CustomScrollView(slivers:[
          SpecialGrid(p, synced, (_, i) => Text(synced[i].name)),
        ])));
        await t.pumpAndSettle();
        expect(find.text('Boxing'), findsOneWidget);
        expect(p.options['specialCategory/one'], 'Boxing World');
        final skin = specialSkins.firstWhere((s) => !s.local);
        final before = catalog.bundled;
        addTearDown(() => catalog.bundled = before);
        catalog.bundled = {skin.art!: {'category':'Blur Edition'}};
        expect(specialEntries([], [skin]).single.category, 'Blur Edition');
      },
    );
    testWidgets('DE/EN matched stickers local first and single tap $platform', (
      t,
    ) async {
      expect(suggestions('müde').first, suggestions('tired').first);
      Json item(int id) => {
        'sticker': {'id': id},
        'format': {'@type': 'stickerFormatWebp'},
      };
      final session = TestSession()
        ..api = Telegram(
          (r) async => switch (r['@type']) {
            'getStickers' => {
              'stickers': [item(9)],
            },
            'searchStickers' => {
              'stickers': [item(9), item(1)],
            },
            _ => <String, dynamic>{},
          },
        );
      addTearDown(session.events.close);
      final selected = <int>[];
      await t.pumpWidget(
        page(
          SizedBox(
            height: 44,
            child: StickerMatches(
              session,
              1,
              '😴',
              (d) => selected.add(d['sticker']['id']),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 200));
      await t.pump();
      expect(find.byType(StickerTile), findsNWidgets(2));
      await t.tapAt(t.getCenter(find.byType(StickerTile).first));
      expect(selected, [9]);
    });
  }
}
