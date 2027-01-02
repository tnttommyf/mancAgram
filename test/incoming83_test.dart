import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/catalog.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/material24.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/timeline.dart';

PublishedSkin cover(String key, int accent, int incoming) =>
    PublishedSkin(key, key, {
      'background': 0x151515,
      // Surface deliberately differs from the incoming message palette.
      'surface': 0x523017,
      'button': accent,
      'border': accent,
      'font': 0xffffff,
      'incoming': incoming,
      'outgoing': accent,
      'transparency': 12,
    }, File('assets/app_styles/clockwork-3d.jpg'));

Widget conversation(Session s, TargetPlatform os) {
  final p = s.preferences;
  return ListenableBuilder(
    listenable: p,
    builder: (c, _) => MaterialApp(
      theme: appThemes(p).dark.copyWith(platform: os),
      themeAnimationDuration: Duration.zero,
      builder: (c, child) => Finish.from(
        p,
        StyleSurface(AppStyle.selected(p), child!, account: p),
      ),
      home: Scaffold(
        body: Column(
          children: [
            for (final id in [5, -6])
              Expanded(
                child: GroupSurface(
                  s,
                  id,
                  Align(
                    child: MessageRow(s, {
                      'id': 3,
                      'chat_id': id,
                      'date': 100,
                      'is_outgoing': false,
                      'content': {
                        '@type': 'messageText',
                        'text': {'text': 'Test'},
                      },
                    }, const Text('Test')),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  test('Full covers use their assigned surface before decorative colours', () {
    final p = Preferences((_) async {}, {});
    for (final skin in specialSkins.where((s) => s.full)) {
      p.selectSkin(skin);
      expect(
        appThemes(p).dark.extension<CoverLight>()!.incoming,
        Color(skin.surface),
        reason: skin.key,
      );
    }
  });
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Real DM and group incoming fills on switch and reload $os', (
      t,
    ) async {
      final graphite = cover('pink-graphite', 0xff0080, 0x26282a);
      final blue = cover('blue', 0x69bcff, 0x133c75);
      for (final skin in [graphite, blue]) {
        catalog.skins[skin.key] = skin;
        addTearDown(() => catalog.skins.remove(skin.key));
      }
      final s = Session(0)..me = {'id': 1};
      s.chats[5] = {
        'id': 5,
        'type': {'@type': 'chatTypePrivate', 'user_id': 5},
      };
      s.chats[-6] = {
        'id': -6,
        'type': {'@type': 'chatTypeBasicGroup', 'basic_group_id': 6},
      };
      addTearDown(s.dispose);
      String saved = '';
      Preferences load() => Preferences((json) async {
        saved = json;
      }, saved.isEmpty ? {} : jsonDecode(saved));
      final bubbles = find.byType(Bubble);
      Future<void> check(AppStyle style, int expected) async {
        await t.pump();
        expect(bubbles, findsNWidgets(2));
        for (final row in [bubbles.first, bubbles.last]) {
          if (style == AppStyle.luxury) {
            final glass = t.widget<Glass>(
              find.descendant(of: row, matching: find.byType(Glass)).first,
            );
            expect(glass.color, Color(expected));
            expect(glass.opacity, .62);
          } else {
            final dynamic face = t
                .widget<CustomPaint>(
                  find
                      .descendant(of: row, matching: find.byType(CustomPaint))
                      .first,
                )
                .painter;
            final painter = face.renderer() as Material24Painter;
            expect(painter.base, Color(expected), reason: style.name);
            expect(painter.opacity, .62);
            expect(painter.tintStrength, 1);
            expect(painter.recipe, approvedMaterials[style.name]);
          }
        }
        expect(t.takeException(), isNull);
      }

      for (final style in AppStyle.choices) {
        saved = '';
        final p = s.preferences = load();
        style.apply(p);
        p.set('receivedOpacity', .62);
        await t.pumpWidget(conversation(s, os));
        for (final skin in [graphite, blue]) {
          final next = cloneOptions(p.options);
          applyCoverParts(
            t.element(bubbles.first),
            p,
            next,
            skin.key,
            completeCover,
          );
          p.options
            ..clear()
            ..addAll(next);
          p.changed();
          await p.pending;
          await check(style, 0xff000000 | (skin.values['incoming'] as int));
        }
        s.preferences = load();
        await t.pumpWidget(conversation(s, os));
        await check(style, 0xff133c75);
        s.preferences.set('auto', false);
        await check(style, 0xff133c75);
        s.preferences.set('received', 0xff337744);
        await check(style, 0xff337744);
      }
    });
  }
}
