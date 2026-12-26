import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/chat_dimensions.dart';
import 'package:mancagram/chat_row.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/motif.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/world.dart';

void main() {
  testWidgets(
    'Cover confirmation can cancel or replace chosen manual colours',
    (t) async {
      Set<String>? parts;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () async {
                  parts = await chooseCoverParts(c);
                },
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      );
      for (final accept in [false, true]) {
        await t.tap(find.text('Start'));
        await t.pumpAndSettle();
        expect(find.text('Umrandungen'), findsNothing);
        await t.tap(find.text('Individuell übernehmen'));
        await t.pumpAndSettle();
        expect(find.text('Linkfarben'), findsNothing);
        expect(find.byType(CheckboxListTile), findsNWidgets(4));
        await t.tap(find.text('Umrandungen'));
        await t.pumpAndSettle();
        await t.tap(find.text(accept ? 'Übernehmen' : 'Abbrechen'));
        await t.pumpAndSettle();
        if (!accept) {
          expect(parts, isNull);
          continue;
        }
        final data = <String, dynamic>{
          'rimColor': 123,
          'cardColor': 234,
          'cardGap': 5,
          'surfaceColor': 123,
          'sent': 456,
          'received': 567,
        };
        takeCoverColors(data, parts!);
        expect(data['rimColor'], 123);
        expect(data['cardGap'], 5);
        expect(data['surfaceColor'], 123);
        for (final key in ['cardColor', 'sent', 'received']) {
          expect(data.containsKey(key), isFalse);
        }
      }
    },
  );
  test('Only confirmed overrides are replaced, without changing effects', () {
    final data = <String, dynamic>{
      'rimColor': 123,
      'rimWidth': 2.5,
      'cardColor': 321,
      'sent': 456,
      'sentOpacity': .33,
      'received': 654,
      'linkColor': 444,
      'cardGap': 12,
      'manualColors41-rim': {'rimColor': 555},
    };
    takeCoverColors(data, {'rim', 'bubbles'});
    expect(data, {
      'rimWidth': 2.5,
      'cardColor': 321,
      'sentOpacity': .33,
      'linkColor': 444,
      'cardGap': 12,
    });
  });
  test('Motive favours chromatic highlights over the dark field', () {
    final c = motifAccent([
      for (int i = 0; i < 100; i++) Colors.black,
      const Color(0xffff12a5),
    ])!;
    expect(HSVColor.fromColor(c).hue, inInclusiveRange(310, 337));
  });
  test('All topics, including hidden ones, stay read on reload', () async {
    String saved = '';
    final p = Preferences((json) async {
      saved = json;
    }, {});
    for (final k in topics.keys) {
      p.options['world-$k'] = [
        {'url': 'https://example.org/$k'},
      ];
    }
    await markWorldRead(p);
    final q = Preferences((_) async {}, jsonDecode(saved));
    expect(unreadWorld(q), 0);
    for (final k in topics.keys) {
      expect(seen(q, k), contains('https://example.org/$k'));
    }
    q.options['world-gaming'].add({'url': 'https://example.org/next'});
    expect(unreadWorld(q), 1);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final topic in topics.keys) {
      testWidgets('Inline body and collapse for $topic on $platform', (
        t,
      ) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final s = Session(0)..me = {'id': 8};
        final body = List.filled(
          20,
          'Ein weiterer Absatz des Beitrags.',
        ).join(' ');
        s.preferences.options['world-$topic'] = [
          {
            'topic': topic,
            'url': 'https://example.org/original',
            'title': 'Artikel',
            'summary': 'Einleitung',
            'source': 'Test',
            'body': body,
            'fullTextAllowed': true,
            'time': 1700000000000,
          },
        ];
        await t.pumpWidget(MaterialApp(home: World(s, topic: topic)));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.view_list), findsNothing);
        final content = find.textContaining('Ein weiterer Absatz');
        expect(t.widget<Text>(content).maxLines, 4);
        await t.tap(find.text('Weiterlesen'));
        await t.pumpAndSettle();
        expect(t.widget<Text>(content).maxLines, isNull);
        expect(unreadWorld(s.preferences), 0);
        expect(find.textContaining('Quelle · Test'), findsOneWidget);
        await t.ensureVisible(find.text('Weniger anzeigen'));
        await t.pumpAndSettle();
        await t.tap(find.text('Weniger anzeigen'));
        await t.pumpAndSettle();
        expect(t.widget<Text>(content).maxLines, 4);
      });
      testWidgets('Preview only $topic on $platform', (t) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final s = Session(0)..me = {'id': 8};
        s.preferences.options['world-$topic'] = [
          {
            'topic': topic,
            'url': 'https://example.org/news',
            'title': 'Titel',
            'source': 'Test',
            'summary': 'Kurzfassung',
            'fullTextAllowed': false,
            'body': 'Gesperrter Text',
            'time': 1700000000000,
          },
        ];
        await t.pumpWidget(MaterialApp(home: World(s, topic: topic)));
        await t.pumpAndSettle();
        expect(find.text('Originalartikel'), findsNothing);
        await t.tap(find.text('Weiterlesen'));
        await t.pumpAndSettle();
        expect(find.text('Kurzfassung'), findsOneWidget);
        expect(find.text('Gesperrter Text'), findsNothing);
        expect(find.byIcon(Icons.open_in_new), findsOneWidget);
        expect(unreadWorld(s.preferences), 0);
        await t.tap(find.text('Weniger anzeigen'));
        await t.pumpAndSettle();
        expect(find.text('Weiterlesen'), findsOneWidget);
        expect(unreadWorld(s.preferences), 0);
        expect(find.byType(WorldRefresh), findsOneWidget);
      });
    }
    testWidgets('Compact and large cards during notifications on $platform', (
      t,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)..me = {'id': 1};
      final p = s.preferences;
      p.selectSkin(specialSkins.firstWhere((s) => s.full));
      for (final size in [75, 125]) {
        p.options.addAll({
          'cardWidth': 80,
          'cardHeight': size,
          'cardTextScale': 135,
          'cardAvatar': 130,
          'cardRimColor': 0xff123456,
          'cardRimWidth': 2.0,
          'cardGloss': 92,
        });
        final theme = appThemes(p).dark;
        for (final unread in [99, 1000]) {
          final chat = <String, dynamic>{
            'id': 5,
            'title': 'Langer Kontaktname',
            'type': {'@type': 'chatTypePrivate', 'user_id': 5},
            'unread_count': unread,
            'last_message': {
              'date': 1700000000,
              'content': {
                '@type': 'messageText',
                'text': {'text': 'Vorschau'},
              },
            },
          };
          s.chats[5] = chat;
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Center(
                  child: ChatDimensions(
                    p,
                    child: Glass(
                      ChatRow(s, chat, Colors.white, true, () {}, () {}),
                      chatCard: p,
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(appThemes(p).dark, same(theme));
          expect(find.text(unread > 999 ? '999+' : '99'), findsOneWidget);
          expect(
            t.widget<Text>(find.text('Vorschau')).style!.fontSize,
            closeTo(13 * 1.35, .01),
          );
          expect(
            theme.extension<SurfaceValues>()!.trim.color,
            isNot(const Color(0xff123456)),
          );
        }
      }
    });
  }
}
