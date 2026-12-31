import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/standard_banner.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/layers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBanners);
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Only the standard header reacts to palette changes $platform',
      (t) async {
        final s = Session(0)
          ..me = {'id': 7}
          ..state = 'Ready';
        app.accounts.sessions[0] = s;
        addTearDown(app.accounts.sessions.clear);
        addTearDown(t.view.reset);
        t.view.devicePixelRatio = 1;
        final p = s.preferences;
        p.selectSkin(standardSkins.first);
        final banner = find.byType(StandardBanner);
        await t.pumpWidget(
          ListenableBuilder(
            listenable: p,
            builder: (_, a) => MaterialApp(
              theme: p.theme(Brightness.dark).copyWith(platform: platform),
              home: const app.Home(),
            ),
          ),
        );
        for (final width in [320.0, 390.0, 430.0]) {
          t.view.physicalSize = Size(width, 852);
          CustomPainter? previous;
          for (final tone in [0xff050505, 0xffbe2040, 0xff0666da, 0xffa66aff]) {
            p.set('scheme', schemeFor(standardSkins.first)..['accent'] = tone);
            await t.pumpAndSettle();
            expect(banner, findsOneWidget);
            final word = find
                .descendant(of: banner, matching: find.byType(FittedBox))
                .first;
            for (final key in ['new-chat', 'cover-designs']) {
              expect(
                t.getRect(word).overlaps(t.getRect(find.byKey(ValueKey(key)))),
                false,
              );
            }
            final painter = t
                .widget<CustomPaint>(
                  find
                      .descendant(
                        of: banner,
                        matching: find.byType(CustomPaint),
                      )
                      .first,
                )
                .painter!;
            if (previous != null) {
              expect(painter.shouldRepaint(previous), isTrue);
            }
            previous = painter;
            final y = t.getTopLeft(find.byType(SearchBar)).dy;
            final button = t.getRect(find.byKey(const ValueKey("new-chat")));
            p.set("standardWordmark", false);
            await t.pumpAndSettle();
            expect(banner, findsNothing);
            expect(t.getTopLeft(find.byType(SearchBar)).dy, y);
            expect(t.getRect(find.byKey(const ValueKey("new-chat"))), button);
            p.set("standardWordmark", true);
            await t.pumpAndSettle();
            expect(t.takeException(), isNull);
          }
        }
        for (final skin in specialSkins) {
          p.selectSkin(skin);
          if (!skin.local) expect(StandardBanner.applies(p), isFalse);
        }
        p.selectSkin(standardSkins.first);
        for (final custom in ['private-file', null]) {
          p.set('banner', custom);
          expect(StandardBanner.applies(p), isFalse);
        }
      },
    );
  }
}
