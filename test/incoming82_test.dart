import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/material24.dart';
import 'package:mancagram/material_settings.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  test(
    'Style switches invalidate the incoming theme even on the same skin',
    () {
      final p = Preferences((_) async {}, {});
      for (final style in AppStyle.choices) {
        style.apply(p);
        final cached = appThemes(p);
        for (final brightness in Brightness.values) {
          final active = brightness == Brightness.dark
              ? cached.dark
              : cached.light;
          expect(
            active.extension<CoverLight>()!.incoming,
            p.theme(brightness).extension<CoverLight>()!.incoming,
            reason: style.name,
          );
        }
      }
    },
  );

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Incoming colour follows local design and preview on $platform',
      (t) async {
        final p = Preferences((_) async {}, {});
        const manual = 0xff2e71ba;
        final covers = specialSkins.where((s) => s.full).toList();
        expect(covers, isNotEmpty);
        final incoming = find.byWidgetPredicate((w) => w is Bubble && !w.own);
        Future<void> check(AppStyle style, Brightness brightness) async {
          final theme = p.theme(brightness).copyWith(platform: platform);
          final expected =
              p.color('received') ?? theme.extension<CoverLight>()!.incoming;
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              themeAnimationDuration: Duration.zero,
              home: Scaffold(
                body: MenuScope(
                  style,
                  Column(
                    children: [
                      Bubble(p, false, const Text('Test'), message: true),
                      MaterialSample(p, skin: p.skin),
                    ],
                  ),
                  account: p,
                ),
              ),
            ),
          );
          await t.pump();
          expect(incoming, findsNWidgets(2));
          for (final bubble in [incoming.first, incoming.last]) {
            final match = find.descendant(
              of: bubble,
              matching: find.byType(Glass),
            );
            if (style == AppStyle.luxury) {
              final glass = t.widget<Glass>(match.first);
              expect(glass.color, expected);
              expect(glass.opacity, .63);
            } else {
              final paint = t.widget<CustomPaint>(
                find
                    .descendant(of: bubble, matching: find.byType(CustomPaint))
                    .first,
              );
              final dynamic finish = paint.painter;
              final painter = finish.renderer() as Material24Painter;
              expect(painter.base, expected, reason: style.name);
              expect(painter.opacity, .63);
              expect(painter.recipe, approvedMaterials[style.name]);
            }
          }
          expect(t.takeException(), isNull);
        }

        for (final style in AppStyle.choices) {
          style.apply(p);
          p.set('receivedOpacity', .63);
          for (final brightness in Brightness.values) {
            for (final cover in covers) {
              p.selectSkin(cover);
              await check(style, brightness);
            }
            p.set('received', manual);
            await check(style, brightness);
            p.options.remove('received');
          }
        }
      },
      timeout: const Timeout(Duration(minutes: 12)),
    );
  }
}
