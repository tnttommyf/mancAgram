import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/news21.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/football_translation.dart';

void main() {
  test(
    'Missing placeholders trigger translation around protected names',
    () async {
      final api = Telegram(
        (r) async => {
          'text': r['text']['text'] == 'scores'
              ? 'trifft'
              : 'trifft ohne Namen',
        },
      );
      expect(
        await footballTranslation(api, {'title': 'Harry Kane scores'}, 'de'),
        'Harry Kane trifft',
      );
    },
  );

  test('Legacy and new English stories keep names, links, metadata and article identity', () async {
    final news = press(
      'BBC Sport',
      '''<rss xmlns:content="urn:rss"><item><title>Harry Kane scores</title><link>https://www.bbc.com/sport/football/1</link><description>Bayern Munich win</description><content:encoded>Fans cheer for Harry Kane.</content:encoded><pubDate>Sat, 03 Jan 2026 10:00:00 GMT</pubDate></item></rss>''',
      false,
    ).single;
    final snapshot = jsonEncode(news);
    int calls = 0;
    final api = Telegram((req) async {
      expect(req['@type'], 'translateText');
      expect(req['to_language_code'], 'de');
      calls++;
      String line = req['text']['text'];
      expect(line, isNot(contains('Kane')));
      return {
        'text': line
            .replaceAll('scores', 'trifft')
            .replaceAll('win', 'gewinnt')
            .replaceAll('Fans cheer for', 'Fans jubeln für'),
      };
    });
    expect(
      await footballTranslation(api, news, 'de'),
      'Harry Kane trifft\nBayern Munich gewinnt\nFans jubeln für Harry Kane.',
    );
    await footballTranslation(api, jsonDecode(snapshot), 'de');
    expect(calls, 3);
    expect(jsonEncode(news), snapshot);
    expect(
      await footballTranslation(api, {
        'title': 'Harry Kane scores',
        'source': 'BBC Sport',
      }, 'de'),
      'Harry Kane trifft',
    );
    expect(
      await footballTranslation(api, news, 'original'),
      footballText(news),
    );
  });
  test(
    'Failed requests can be retried and are not shared across sessions',
    () async {
      int n = 0;
      final api = Telegram((r) async => {'text': ++n == 1 ? '' : 'Sieg'});
      final row = {'title': 'victory', 'lang': 'en'};
      await expectLater(
        footballTranslation(api, row, 'de'),
        throwsFormatException,
      );
      expect(await footballTranslation(api, row, 'de'), 'Sieg');
      expect(
        await footballTranslation(
          Telegram((r) async => {'text': 'Erfolg'}),
          row,
          'de',
        ),
        'Erfolg',
      );
    },
  );
  test(
    'Every item movable, legacy order survives restart independently',
    () async {
      var raw = '';
      final p = Preferences(
        (json) async {
          raw = json;
        },
        {
          'options': <String, dynamic>{
            'strip': ['boxing', 'saved', 'private'],
          },
        },
      );
      final custom = p.add('Music');
      expect(p.strip, [
        'all',
        'boxing',
        'football',
        'crime',
        'saved',
        'private',
        custom.key,
        'new',
        'archive',
      ]);
      for (final k in p.strip) {
        p.moveStrip(p.strip.indexOf(k), 0);
        expect(p.strip.first, k);
      }
      await p.pending;
      expect(Preferences((_) async {}, jsonDecode(raw)).strip, p.strip);
      expect(Preferences((_) async {}, {}).strip.first, 'all');
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Drag archive, new and all on $platform', (t) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.physicalSize = const Size(1280, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)
        ..state = 'Ready'
        ..me = {'id': 7};
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.light),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      for (final key in ['archive', 'new', 'all']) {
        final old = s.preferences.strip.indexOf(key);
        await t.longPress(find.byKey(ValueKey(key)));
        await t.pumpAndSettle();
        expect(s.preferences.strip.indexOf(key), old);
        await t.tap(find.text('Move folder'));
        await t.pumpAndSettle();
        final pos = t.getCenter(find.byKey(ValueKey(key)));
        final g = await t.startGesture(pos);
        await g.moveBy(Offset(old == 0 ? 25 : -25, 0));
        await t.pump();
        for (int j = 0; j < 10; j++) {
          await g.moveBy(Offset(old == 0 ? 22 : -22, 0));
          await t.pump(const Duration(milliseconds: 35));
        }
        await t.pump(const Duration(milliseconds: 400));
        await g.up();
        await t.pumpAndSettle();
        expect(s.preferences.strip.indexOf(key), old);
        await t.tap(find.byKey(const ValueKey('confirm-folder-order')));
        await t.pumpAndSettle();
        expect(s.preferences.strip.indexOf(key), isNot(old), reason: key);
      }
      await t.tap(find.text('+ New'));
      await t.pumpAndSettle();
      expect(find.text('Folder name'), findsOneWidget);
    });
  }
}
