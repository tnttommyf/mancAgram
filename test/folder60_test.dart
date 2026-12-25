import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform folder menu wins before release', (t) async {
      t.view.physicalSize = const Size(375, 812);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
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
      await t.dragUntilVisible(
        tab,
        find.byType(ReorderableListView),
        const Offset(-110, 0),
      );
      await t.pumpAndSettle();
      final order = s.preferences.strip.toList();
      await t.drag(tab, const Offset(95, 0));
      await t.pumpAndSettle();
      expect(find.text('Move folder'), findsNothing);
      await t.dragUntilVisible(
        tab,
        find.byType(ReorderableListView),
        const Offset(-110, 0),
      );
      await t.pumpAndSettle();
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
      final check = find.byKey(const ValueKey('confirm-folder-order'));
      expect(check, findsOneWidget);
      final finger = await t.startGesture(t.getCenter(tab));
      for (int x = t.getCenter(tab).dx.round(); x > 0; x -= 5) {
        await finger.moveTo(Offset(x.toDouble(), t.getCenter(check).dy));
        await t.pump(const Duration(milliseconds: 20));
      }
      for (int i = 0; i < 60; i++) {
        await finger.moveTo(Offset(1, t.getCenter(check).dy));
        await t.pump(const Duration(milliseconds: 35));
      }
      await finger.up();
      await t.pumpAndSettle();
      expect(s.preferences.strip, order);
      expect(
        t.getCenter(tab).dx,
        lessThan(t.getCenter(find.byKey(const ValueKey('all'))).dx),
      );
      await t.tap(check);
      await t.pumpAndSettle();
      expect(check, findsNothing);
      expect(s.preferences.strip.first, f.key);
      expect(s.preferences.strip.skip(1), order.where((k) => k != f.key));
    });
  }
}
