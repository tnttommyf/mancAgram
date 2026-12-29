import 'dart:convert';
import 'dart:io';
import 'package:mancagram/appearance.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/catalog.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/message_contour.dart';
import 'package:mancagram/preferences.dart';

void main() {
  final row = <String, dynamic>{
    'id': 'a' * 32,
    'rev': 'b' * 32,
    'state': 'live',
    'kind': 'contour',
    'name': 'Wolke',
    'contour': 'M 20 9 Q 31 0 40 6 C 46 0 55 0 62 6 Q 74 1 80 9 Q 99 6 96 20 Q 100 30 95 39 Q 100 49 95 62 Q 100 70 95 80 Q 97 97 80 94 Q 69 100 59 94 Q 48 100 38 94 Q 28 99 20 94 Q 3 98 6 80 Q 0 70 6 57 Q 0 46 6 36 Q 0 29 5 20 Q 3 6 20 9 Z',
  };
  test(
    'Download a contour and preserve safe interior at different ratios',
    () async {
      expect(validItem(row), isTrue);
      expect(validItem({...row, 'contour': '<svg/>'}), isFalse);
      final dir = await Directory.systemTemp.createTemp();
      final lib = DesignCatalog()..root = dir;
      addTearDown(() => dir.delete(recursive: true));
      await lib.install(row);
      expect(lib.saved[catalogKey(row)], row);
      for (final size in [
        const Size(53, 46),
        const Size(240, 55),
        const Size(152, 640),
      ]) {
        final path = MessageContour(row['contour']).getClip(size);
        for (double x = 14; x <= size.width - 14; x += 4) {
          for (double y = 14; y <= size.height - 14; y += 4) {
            expect(path.contains(Offset(x, y)), isTrue);
          }
        }
      }
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Downloaded contour preview, both directions, settings and reload $platform',
      (t) async {
        catalog.register(row);
        addTearDown(() => catalog.saved.remove(catalogKey(row)));
        String saved = '';
        final p = Preferences((data) async {
          saved = data;
        }, {});
        p.options.addAll({
          'sentWidth': 3.0,
          'receivedGlass': 30.0,
          'sent': 0xff453255,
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
        final uploaded = find.widgetWithText(ListTile, 'Wolke').last;
        await t.ensureVisible(uploaded);
        await t.pumpAndSettle();
        await t.tap(uploaded);
        await t.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) => w is CustomPaint && w.foregroundPainter is ContourFinish,
          ),
          findsNWidgets(2),
        );
        await p.pending;
        final q = Preferences((_) async {}, jsonDecode(saved));
        expect(q.options['messageContour'], catalogKey(row));
        expect(q.options['sent'], 0xff453255);
        for (final own in [true, false]) {
          await t.pumpWidget(
            MaterialApp(
              theme: q.theme(Brightness.dark).copyWith(platform: platform),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 210,
                    child: Bubble(
                      q,
                      own,
                      Text('Text mit Umbruch\n' * 18 + '12:10 ✓✓'),
                      message: true,
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        }
      },
    );
  }
}
