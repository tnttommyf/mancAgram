import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/chat_row.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/preferences.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '$platform $brightness preview is local and interactive at 320px',
        (t) async {
          t.view.physicalSize = const Size(320, 680);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final writes = <String>[];
          final p = Preferences((data) async => writes.add(data), {});
          for (final style in AppStyle.values) {
            await t.pumpWidget(
              MaterialApp(
                theme: p.theme(brightness).copyWith(platform: platform),
                home: StylePreview(p, style, key: ValueKey(style)),
              ),
            );
            await t.pumpAndSettle();
            expect(find.byType(TextField), findsOneWidget);
            expect(find.byType(ChatRow), findsWidgets);
            expect(find.byType(NavigationDestination), findsNWidgets(4));
            expect(t.getSize(find.byType(NavigationBar)).height,64);
            await t.enterText(find.byType(TextField), 'unmatched-75');
            await t.pump();
            expect(find.byType(ListTile), findsNothing);
            await t.tap(find.byIcon(Icons.chat_outlined));
            await t.pumpAndSettle();
            expect(find.byType(Bubble), findsNWidgets(2));
            await t.enterText(find.byType(TextField), 'Preview only');
            await t.tap(
              style == AppStyle.academy
                  ? find.byType(AcademyQuill)
                  : find.byIcon(Icons.arrow_upward),
            );
            await t.pumpAndSettle();
            expect(find.text('Preview only'), findsOneWidget);
            expect(t.takeException(), isNull, reason: style.title);
            expect(writes, isEmpty);
          }
        },
      );
    }
  }
}
