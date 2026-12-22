import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/gallery.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final p in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final file in [
      'assets/originals/logo.png',
      'assets/originals/metallic-blue.png',
      'assets/scenes/f33-full.jpg',
    ]) {
      testWidgets('$p $file real decoding, scale, zoom and scroll return', (
        t,
      ) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final scroll = ScrollController(initialScrollOffset: 620);
        addTearDown(scroll.dispose);
        final s = TestSession()
          ..api = Telegram((r) async {
            expect(r['file_id'], 82);
            return {
              'local': {'is_downloading_completed': true, 'path': file},
            };
          });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: p),
            home: Scaffold(
              body: ListView.builder(
                controller: scroll,
                itemExtent: 80,
                itemCount: 40,
                itemBuilder: (c, n) => TextButton(
                  onPressed: () => gallery(c, s, [
                    {
                      'small': {'id': 11},
                      'big': {'id': 82},
                    },
                  ]),
                  child: Text('image $n'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('image 10'));
        await t.pumpAndSettle();
        final raw = find.byType(RawImage);
        for (
          int i = 0;
          i < 100 &&
              (raw.evaluate().isEmpty || t.widget<RawImage>(raw).image == null);
          i++
        ) {
          await t.runAsync(
            () => Future.delayed(const Duration(milliseconds: 20)),
          );
          await t.pumpAndSettle();
        }
        final real = t.widget<RawImage>(raw);
        final img = real.image!;
        final box = t.getRect(raw);
        expect(box.center, const Offset(187.5, 406));
        expect(box.size, const Size(375, 812));
        expect(real.fit, BoxFit.contain);
        final area = applyBoxFit(
          real.fit!,
          Size(img.width * 1.0, img.height * 1.0),
          box.size,
        ).destination;
        expect(
          (area.width - 375).abs() < 0.01 || (area.height - 812).abs() < 0.01,
          isTrue,
        );
        debugPrint('Decoded ${img.width}x${img.height} => $area');
        final l = await t.startGesture(const Offset(140, 400), pointer: 5);
        final r = await t.startGesture(const Offset(230, 400), pointer: 6);
        await t.pump();
        for (int n = 1; n < 9; n++) {
          await l.moveBy(const Offset(-10, 0));
          await r.moveBy(const Offset(10, 0));
          await t.pump(const Duration(milliseconds: 30));
        }
        await l.up();
        await r.up();
        await t.pumpAndSettle();
        expect(
          t
              .widget<InteractiveViewer>(find.byType(InteractiveViewer))
              .transformationController!
              .value
              .getMaxScaleOnAxis(),
          greaterThan(1.2),
        );
        await t.tapAt(const Offset(150, 400));
        await t.pump(const Duration(milliseconds: 100));
        await t.tapAt(const Offset(150, 400));
        await t.pumpAndSettle();
        await t.dragFrom(const Offset(130, 320), const Offset(0, 200));
        await t.pumpAndSettle();
        expect(find.byType(Portraits), findsNothing);
        expect(scroll.offset, 620);
      });
    }
  }
}
