import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('Privacy disclosure and independent search routes $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(410, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 5}
        ..state = 'Ready';
      addTearDown(s.events.close);
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      const labels = [
        'Phone number',
        'Find me by phone number',
        'Online status',
        'Profile photos',
        'Profile link',
        'Group invitations',
        'Call permissions',
        'Voice & video messages',
        'Gifts',
      ];
      expect(find.text('App permissions'), findsOneWidget);
      expect(find.text('Permissions'), findsOneWidget);
      for (final label in labels) {
        expect(find.text(label), label == 'Phone number' ? findsOneWidget : findsNothing);
      }
      await t.tap(find.text('Permissions'));
      await t.pumpAndSettle();
      for (final label in labels) {
        expect(find.text(label), label == 'Phone number' ? findsNWidgets(2) : findsOneWidget);
      }
      await t.tap(find.text('Permissions'));
      await t.pumpAndSettle();
      for (final label in labels) {
        expect(find.text(label), label == 'Phone number' ? findsOneWidget : findsNothing);
        await t.enterText(find.byKey(const ValueKey('settings-search')), label);
        await t.pumpAndSettle();
        expect(find.text(label), label == 'Phone number' ? findsNWidgets(3) : findsNWidgets(2));
        await t.enterText(find.byKey(const ValueKey('settings-search')), '');
        await t.pumpAndSettle();
      }
    });
  }
}
