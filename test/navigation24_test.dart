import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart' show DisplayScale;
import 'package:mancagram/session.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'Main navigation insets and text scale $platform $brightness',
        (t) async {
          t.view.physicalSize = const Size(390, 844);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = Session(0)
            ..state = 'Ready'
            ..me = {'id': 7};
          app.accounts.sessions[0] = s;
          addTearDown(app.accounts.sessions.clear);
          final ios = platform == TargetPlatform.iOS;
          final bottom = ios ? 34.0 : 24.0;
          final nav = find.byType(NavigationBar);
          final label = find
              .descendant(of: nav, matching: find.text('Chats'))
              .first;
          final icon = find
              .descendant(of: nav, matching: find.byIcon(Icons.forum_outlined))
              .first;
          List<Rect>? baseline;
          for (final top in [0.0, ios ? 59.0 : 32.0]) {
            final insets = EdgeInsets.only(top: top, bottom: bottom);
            for (final percent in [100, 65, 180]) {
              final p = s.preferences;
              p.options['personalFontPercent'] = percent;
              await t.pumpWidget(
                MaterialApp(
                  theme: p.theme(brightness).copyWith(platform: platform),
                  builder: (c, child) => MediaQuery(
                    data: MediaQuery.of(c).copyWith(
                      padding: insets,
                      viewPadding: insets,
                      textScaler: TextScaler.linear(1.15),
                    ),
                    child: DisplayScale(p, child!),
                  ),
                  home: const app.Home(),
                ),
              );
              await t.pumpAndSettle();
              final bar = t.getRect(nav);
              expect(bar.height, 64);
              expect(bar.bottom, 844 - bottom - 5);
              final geometry = [bar, t.getRect(icon), t.getRect(label)];
              baseline ??= geometry;
              expect(geometry, baseline);
              expect(
                MediaQuery.textScalerOf(t.element(nav)).scale(10),
                closeTo(11.5, .01),
              );
              expect(t.takeException(), isNull);
            }
          }
        },
      );
    }
  }
}
