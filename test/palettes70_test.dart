import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  final additions = standardSkins.skip(10).toList();
  test('Twelve distinct palettes with legible accent and secondary text', () {
    expect(additions.map((s) => s.name), [
      'Pastel Rose',
      'Vanilla Champagne',
      'Lavender Silk',
      'Ice Mint',
      'Peach Pearl',
      'Powder Blue',
      'Dusty Mauve',
      'Amethyst Night',
      'Midnight Petrol',
      'Copper Ember',
      'Olive Noir',
      'Black Fuchsia',
    ]);
    expect(standardSkins.map((s) => s.name).toSet().length, 22);
    for (final (i, s) in additions.indexed) {
      expect(s.pale, i < 6);
      expect(s.art, isNull);
      for (final bg in [s.background, s.surface]) {
        for (final ink in [s.accent, s.muted]) {
          final ratio =
              (Color(bg).computeLuminance() + .05) /
              (Color(ink).computeLuminance() + .05);
          expect(
            ratio > 1 ? ratio : 1 / ratio,
            greaterThanOrEqualTo(4.5),
            reason: s.name,
          );
        }
      }
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Native palette previews and saved overrides $platform', (
      t,
    ) async {
      String saved = '';
      final p = Preferences((v) async {
        saved = v;
      }, {});
      for (final s in additions) {
        p.selectSkin(s);
        p.set('scheme', schemeFor(s));
        await p.pending;
        final restored = Preferences((_) async {}, jsonDecode(saved));
        expect(restored.skin.key, s.key);
        expect(restored.skin.accent, s.accent);
        for (final brightness in Brightness.values) {
          await t.pumpWidget(
            MaterialApp(
              theme: restored.theme(brightness).copyWith(platform: platform),
              home: Scaffold(body: gallerySkin(s, restored, true)),
            ),
          );
          await t.pumpAndSettle();
          expect(find.byType(CoverSample), findsOneWidget);
          expect(t.takeException(), isNull);
        }
        p.set('scheme', schemeFor(s)..['accent'] = 0xff1786af);
        await p.pending;
        expect(
          Preferences((_) async {}, jsonDecode(saved)).skin.accent,
          0xff1786af,
        );
      }
    });
  }
}
