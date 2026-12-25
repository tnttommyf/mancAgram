import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform folder menu wins before release', (t) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      final f = s.preferences.add('Training');
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.light)
              .copyWith(platform: platform),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      final tab = find.text('Training');
      await t.ensureVisible(tab);
      final order = s.preferences.strip.toList();
      await t.drag(tab, const Offset(95, 0));
      await t.pumpAndSettle();
      expect(find.text('Move folder'), findsNothing);
      await t.ensureVisible(tab);
      final press = await t.startGesture(t.getCenter(tab));
      await t.pump(const Duration(milliseconds: 700));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Move folder'), findsOneWidget);
      await press.up();
      await t.pumpAndSettle();
      expect(find.text('Delete folder'), findsOneWidget);
      expect(find.byKey(const ValueKey('folder-add-chats')), findsNothing);
      expect(s.preferences.strip, order);
      await t.tap(find.text('Move folder'));
      await t.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(ValueKey(f.key)),
          matching: find.byType(ReorderableDragStartListener),
        ),
        findsOneWidget,
      );
    });
  }
}
