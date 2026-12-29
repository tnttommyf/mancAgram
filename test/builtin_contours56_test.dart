import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/message_contour.dart';
import 'package:mancagram/preferences.dart';

void main() {
  test(
    'All eleven outlines enclose the content including message metadata',
    () {
      expect(builtinContours.length, 11);
      for (final key in builtinContours.keys) {
        for (final size in [
          const Size(64, 60),
          const Size(132, 75),
          const Size(300, 65),
          const Size(260, 620),
          const Size(320, 2100),
        ]) {
          final path = MessageContour(key).getClip(size);
          // Include the full four-pixel inward border.
          final inner = Rect.fromLTRB(
            20,
            17,
            size.width - 20,
            size.height - 17,
          );
          final unsafe = Path.combine(
            PathOperation.difference,
            Path()..addRect(inner),
            path,
          );
          expect(
            unsafe.getBounds().isEmpty,
            isTrue,
            reason: '$key $size ${unsafe.getBounds()}',
          );
        }
      }
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Offline selection and live preview for all shapes $platform', (
      t,
    ) async {
      String saved = '';
      final p = Preferences((json) async {
        saved = json;
      }, {});
      p.options.addAll({
        'sentWidth': 3.0,
        'receivedGlass': 30.0,
        'sent': 0xff453255,
        'receivedOpacity': 0.7,
      });
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: BubbleSettings(p),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Sprechblasenformen'));
      await t.pumpAndSettle();
      for (final entry in builtinContours.entries) {
        final choice = find.text(entry.value);
        await t.ensureVisible(choice);
        await t.pumpAndSettle();
        await t.tap(choice);
        await t.pumpAndSettle();
        expect(p.options['messageContour'], entry.key);
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is CustomPaint &&
                w.foregroundPainter is ContourFinish &&
                (w.foregroundPainter as ContourFinish).clip.data == entry.key,
          ),
          findsNWidgets(2),
        );
        await p.pending;
        final restored = Preferences((_) async {}, jsonDecode(saved));
        expect(restored.options['messageContour'], entry.key);
        expect(restored.options['sentWidth'], 3);
        expect(restored.options['receivedOpacity'], .7);
        expect(restored.options['sent'], 0xff453255);
        expect(t.takeException(), isNull);
      }
    });
  }
}
