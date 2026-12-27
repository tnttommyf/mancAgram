import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/preferences.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Only a standalone glass button shares its rim $platform', (
      t,
    ) async {
      for (final custom in [false, true]) {
        final p = Preferences((_) async {}, {});
        if (custom) {
          p.options.addAll({
            'surfaceRadius': 17,
            'surfaceGloss': 65,
            'glassTransparency': 42,
            'surfaceFrost': 30,
          });
        }
        TextButton button(String id) =>
            TextButton(key: ValueKey(id), onPressed: () {}, child: Text(id));
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: Scaffold(
              body: Finish.from(
                p,
                Column(
                  children: [
                    button('plain'),
                    Glass(button('single'), metal: true),
                    Glass(SizedBox(width: 170, child: button('wide'))),
                    Glass(button('no outer'), edge: false),
                    Glass(Row(children: [button('a'), button('b')])),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        PolishedBorder shape(String id) => t
            .widgetList<Material>(
              find.descendant(
                of: find.byKey(ValueKey(id)),
                matching: find.byType(Material),
              ),
            )
            .map((m) => m.shape)
            .whereType<PolishedBorder>()
            .single;
        final normal = shape('plain');
        expect(normal.paintEdge, isTrue);
        for (final key in ['no outer', 'a', 'b']) {
          expect(shape(key), normal);
        }
        for (final key in ['single', 'wide']) {
          expect(shape(key).paintEdge, isFalse);
          expect(shape(key).copyWith(paintEdge: true), normal);
          final painters = t
              .widgetList<CustomPaint>(
                find.ancestor(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(CustomPaint),
                ),
              )
              .map((p) => p.painter);
          expect(
            painters.where((p) => p is Rim || (p is FinishPainter && p.edge)),
            hasLength(1),
          );
        }
      }
    });
  }
}
