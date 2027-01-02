import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/main.dart' as app;

import 'room_test.dart' show TestSession;

void main() {
  for (final os in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'Folder plus follows a single tap in all 24 styles $os',
      (t) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        app.accounts.sessions[0] = s;
        addTearDown(app.accounts.sessions.clear);
        addTearDown(s.events.close);
        final p = s.preferences;
        final extra = p.add('Bots');
        for (final style in AppStyle.choices) {
          style.apply(p);
          await t.pumpWidget(
            MaterialApp(
              theme: p.theme(Brightness.dark).copyWith(platform: os),
              themeAnimationDuration: Duration.zero,
              home: Finish.from(
                p,
                StyleSurface(style, app.Home(key: ValueKey(style)), account: p),
              ),
            ),
          );
          await t.pumpAndSettle();
          final plus = find.byKey(const ValueKey('folder-add-chats'));
          expect(plus, findsNothing, reason: style.title);
          for (final key in ['all', 'private', extra.key, extra.key]) {
            final row = find.byKey(ValueKey(key));
            await t.ensureVisible(row);
            await t.pumpAndSettle();
            final hide =
                key == extra.key &&
                find.descendant(of: row, matching: plus).evaluate().isNotEmpty;
            await t.tap(
              find.descendant(of: row, matching: find.byType(ChoiceChip)),
            );
            await t.pumpAndSettle();
            expect(
              plus,
              hide ? findsNothing : findsOneWidget,
              reason: style.title,
            );
            if (!hide) {
              expect(find.descendant(of: row, matching: plus), findsOneWidget);
            }
            expect(t.takeException(), isNull, reason: style.title);
          }
        }
      },
      variant: TargetPlatformVariant.only(os),
      timeout: const Timeout(Duration(minutes: 4)),
    );
  }
}
