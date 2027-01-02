import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> revealAction(WidgetTester t, Finder action, {Finder? list}) async {
  final viewport = list ?? find.byType(ListView).last;
  final scroll = find
      .descendant(of: viewport, matching: find.byType(Scrollable))
      .first;
  await t.scrollUntilVisible(action, 200, scrollable: scroll, maxScrolls: 150);
  await t.pumpAndSettle();
  // Center the action in both the editor and its enclosing settings page.
  await Scrollable.ensureVisible(t.element(action), alignment: .5);
  await t.pumpAndSettle();
  expect(action.hitTestable(), findsOneWidget);
}
