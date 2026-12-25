import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/images.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform preview scales both limits after parent constraints, retaining full-size open',
      (t) async {
        t.view.physicalSize = const Size(400, 800);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        for (final (w, h) in [
          (720, 1280),
          (900, 900),
          (1400, 800),
          (800, 600),
        ]) {
          final api = Telegram((req) async {
            expect(req['file_id'], 42);
            return {
              'local': {
                'path': 'assets/scenes/f33-full.jpg',
                'is_downloading_completed': true,
              },
            };
          });
          var opened = false;
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(
                body: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 270,
                      maxHeight: 500,
                    ),
                    child: ChatPhotoView(
                      {
                        'photo': {
                          'sizes': [
                            <String, dynamic>{
                              'width': w,
                              'height': h,
                              'photo': {'id': 42},
                            },
                          ],
                        },
                      },
                      api,
                      key: ValueKey(w),
                      open: () {
                        opened = true;
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pump();
          final img = t.widget<Image>(find.byType(Image));
          final previousScale = photoScale(w, h) * (h > w ? 0.8 : 1.0);
          expect(img.fit, BoxFit.contain);
          expect(
            img.width,
            closeTo((352 * previousScale).clamp(0, 270) * .7 * 1.20, .01),
          );
          final limits = t
              .renderObject<RenderBox>(find.byType(Image))
              .constraints;
          expect(
            limits.maxHeight,
            closeTo((664 * previousScale).clamp(0, 500) * .7 * 1.20, .01),
          );
          t.widget<InkWell>(find.byType(InkWell)).onTap!();
          await t.pumpWidget(const SizedBox());
          expect(opened, true);
        }
      },
    );
  }
}
