import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' show MessageReactionLabel;
import 'package:mancagram/glass.dart' show Glass;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform plain reaction label, adjacent count and intact tap target',
      (t) async {
        for (final brightness in Brightness.values) {
          int taps = 0;
          final theme = ThemeData(platform: platform, brightness: brightness);
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Center(
                  child: GestureDetector(
                    onTap: () => taps++,
                    child: const MessageReactionLabel('🔥', 124),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(find.byType(Glass), findsNothing);
          expect(
            find.descendant(
              of: find.byType(MessageReactionLabel),
              matching: find.byType(DecoratedBox),
            ),
            findsNothing,
          );
          expect(
            t.widget<Text>(find.text('🔥')).style!.fontSize,
            closeTo(22, 0.001),
          );
          expect(
            t.widget<Text>(find.text('124')).style!.color,
            theme.colorScheme.onSurface,
          );
          expect(
            t.getTopLeft(find.text('124')).dx -
                t.getTopRight(find.text('🔥')).dx,
            4,
          );
          final label = t.getRect(find.byType(MessageReactionLabel));
          final icon = t.getRect(find.text('🔥'));
          expect(icon.top - label.top, closeTo(1, .01));
          expect(label.bottom - icon.bottom, closeTo(1, .01));
          await t.tap(find.text('🔥'));
          await t.tap(find.text('124'));
          expect(taps, 2);
        }
      },
    );
  }
}
