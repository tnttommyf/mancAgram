import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/preferences.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'One independent slider updates both chat directions on $platform',
      (t) async {
        String saved = '';
        final p = Preferences((json) async {
          saved = json;
        }, {});
        p.options.addAll({'size': 16, 'cardTextScale': 81});
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: BubbleSettings(p, embedded: true),
          ),
        );
        await t.pumpAndSettle();
        final slider = find.byKey(const ValueKey('bubbleTextScale'));
        expect(slider, findsOneWidget);
        for (final scale in [75.0, 135.0]) {
          t.widget<Slider>(slider).onChanged!(scale);
          await t.pumpAndSettle();
          for (final msg in ['Meet at 6 pm?', 'See you!']) {
            final style = DefaultTextStyle.of(t.element(find.text(msg))).style;
            expect(style.fontSize, 16 * scale / 100);
          }
          await p.pending;
          final restored = Preferences((_) async {}, jsonDecode(saved));
          expect(chatTextScale(restored), scale);
          expect(restored.options['cardTextScale'], 81);
          expect(restored.options['size'], 16);
          expect(t.takeException(), isNull);
        }
      },
    );
  }
}
