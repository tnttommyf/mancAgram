import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/cover_motion.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/rotation.dart';
import 'package:mancagram/skins.dart';

void main() {
  test('Only matching effects after adoption, tuning retained', () {
    final o = <String, dynamic>{
      'coverMotion': <String, dynamic>{
        'auto': false,
        'ids': [1, 3],
        'tuning': {
          '45': {'count': 12},
        },
      },
    };
    matchMotion(o, true);
    expect(o['coverMotion']['ids'], isEmpty);
    expect(o['coverMotion']['auto'], true);
    expect(
      matchedEffects(const Skin('Boxing Arena', 0, 0, 0, 0, 0), Colors.green),
      [45],
    );
    matchMotion(o, false);
    expect(motionEnabled(o), false);
    expect(o['coverMotion']['tuning']['45']['count'], 12);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Classic persists and restores all personal values $platform', (
      t,
    ) async {
      String saved = '';
      final p = Preferences((v) async {
        saved = v;
      }, {});
      p.options.addAll({
        'skin': 'Sunflower',
        'privateSkin-5': 'Galaxy Moon',
        'coverMotion': <String, dynamic>{
          'enabled': true,
          'ids': [4],
        },
        'rotation': {'mode': 2, 'week': List.filled(7, 'Galaxy Moon')},
        'cardHeight': 102,
        'stations': [
          {'name': 'Favorite'},
        ],
      });
      final before = jsonEncode(p.options);
      p.toggleClassic();
      await p.pending;
      final q = Preferences((_) async {}, jsonDecode(saved));
      expect(q.classic, true);
      activateScheduled(q, DateTime.now(), force: true);
      await t.pumpWidget(
        MaterialApp(
          theme: appThemes(q).dark.copyWith(platform: platform),
          home: Finish.from(
            q,
            Scaffold(
              body: Stack(
                children: [
                  SceneBackground(q),
                  Glass(Bubble(q, true, const Text('Hallo'))),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Hallo'), findsOneWidget);
      expect(find.byType(CoverMotion), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(trimOf(q).enabled, false);
      q.toggleClassic();
      expect(jsonEncode(q.options), before);
    });
  }
}
