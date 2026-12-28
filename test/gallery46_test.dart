import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/layers.dart';
import 'package:mancagram/skins.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Lazy three-column gallery, complete preview and cancel $platform',
      (t) async {
        final s = TestSession()..me = {'id': 1};
        addTearDown(s.events.close);
        t.view.physicalSize = const Size(320, 680);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final p = s.preferences;
        await t.pumpWidget(
          MaterialApp(
            theme: appThemes(p).dark.copyWith(platform: platform),
            home: ArtGrid(s, 'special', selected: 'Sunflower'),
          ),
        );
        await t.pumpAndSettle();
        final tiles = find.byType(GalleryTile);
        expect(tiles.evaluate().length, lessThan(specialSkins.length));
        final pts = [for (int i = 0; i < 4; i++) t.getTopLeft(tiles.at(i))];
        expect(pts[0].dy, pts[1].dy);
        expect(pts[2].dy, pts[1].dy);
        expect(pts[3].dy, greaterThan(pts[0].dy));
        expect(pts[2].dx - pts[1].dx, closeTo(pts[1].dx - pts[0].dx, .01));
        expect(t.widget<GalleryTile>(tiles.at(1)).selected, isTrue);
        await t.tap(tiles.at(1));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('gallery.apply')), findsOneWidget);
        final apply = find.byKey(const ValueKey('gallery.apply'));
        final border = t
            .widgetList<Material>(
              find.descendant(of: apply, matching: find.byType(Material)),
            )
            .map((w) => w.shape)
            .whereType<PolishedBorder>()
            .single;
        expect(border.paintEdge, isFalse);
        expect(t.widget<SceneArt>(find.byType(SceneArt)).galleryWidth, 1200);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(tiles, findsWidgets);
        expect(p.options['skin'], 'Graphite');
      },
    );
  }
  testWidgets(
    'Full and split scene assets resolve in gallery without cropping',
    (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      for (final skin in specialSkins.where((x) => !x.local)) {
        await t.pumpWidget(
          MaterialApp(home: gallerySkin(skin, s.preferences, false)),
        );
        await t.pumpAndSettle();
        expect(
          find.byIcon(Icons.broken_image),
          findsNothing,
          reason: skin.name,
        );
        final images = t.widgetList<Image>(find.byType(Image));
        expect(images, isNotEmpty, reason: skin.name);
        for (final im in images) {
          expect(im.fit, BoxFit.contain, reason: skin.name);
        }
      }
    },
  );
}
