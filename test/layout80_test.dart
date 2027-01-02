import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/app_information.dart';
import 'package:mancagram/setting_branch.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Compact navigation and reachable expanded settings $os', (
      t,
    ) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      addTearDown(s.events.close);
      final p = s.preferences;
      for (final style in AppStyle.choices) {
        style.apply(p);
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(style),
            theme: p.theme(Brightness.dark).copyWith(platform: os),
            themeAnimationDuration: Duration.zero,
            home: Finish.from(
              p,
              StyleSurface(style, app.Home(key: ValueKey(style)), account: p),
            ),
          ),
        );
        await t.pumpAndSettle();
        final bar = find.byType(NavigationBar);
        expect(t.getSize(bar).height, 64, reason: style.name);
        expect(t.getTopLeft(bar).dy, 780 - 64 - 5, reason: style.name);
        await t.tap(find.text('Settings'));
        await t.pumpAndSettle();
        for (final name in ['Designs', 'App designs', 'Language']) {
          final title = find.text(name);
          expect(title, findsOneWidget, reason: style.name);
          await t.ensureVisible(title);
          await t.pumpAndSettle();
          await t.tap(title);
          await t.pumpAndSettle();
          expect(title, findsOneWidget);
          if(name!='Language'){
            expect(find.byType(SettingBranch), findsNothing);
            expect(find.byType(AppBar),findsOneWidget);
          }
          if(name=='App designs'){
            await t.pageBack();
            await t.pumpAndSettle();
            await t.pageBack();
            await t.pumpAndSettle();
          }
        }
        expect(find.byType(SettingBranch), findsWidgets);
        final end = find.byType(AppInformation);
        await Scrollable.ensureVisible(t.element(end), alignment: 1);
        await t.pumpAndSettle();
        expect(
          t.getBottomLeft(end).dy,
          lessThanOrEqualTo(t.getTopLeft(bar).dy),
          reason: style.name,
        );
        expect(t.takeException(), isNull);
      }
    }, timeout: const Timeout(Duration(minutes: 4)));
  }
}
