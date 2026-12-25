import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as im;
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/sticker_canvas.dart';
import 'package:mancagram/creative_codec.dart';
import 'package:mancagram/creative_editor.dart';

void main() {
  test('Drag, rotate, resize and crop retain the original focal point', () {
    const pose = StickerPose(Offset(256, 256), 1, 0, fullSticker);
    const from = Offset(130, 100), to = Offset(200, 165);
    final center = pose.drag(from, to, .4, math.pi / 3);
    final next = StickerPose(center, .4, math.pi / 3, fullSticker);
    expect((next.original(to) - from).distance, lessThan(.001));
    final bounds = stickerCrop(
      fullSticker,
      Offset.zero,
      const Offset(85, 10),
      1,
      15,
    );
    expect(bounds, const Rect.fromLTRB(85, 10, 512, 512));
  });
  testWidgets(
    'Real WebP uses the same erase and restore paths as sticker preview',
    (t) async {
      await t.runAsync(() async {
        final raw = await pictureBytes(
          512,
          (c) => c.drawRect(fullSticker, Paint()..color = Colors.orange),
        );
        final codec = await ui.instantiateImageCodec(raw);
        final source = (await codec.getNextFrame()).image;
        final png = await pictureBytes(
          512,
          (c) =>
              const StickerPose(
                Offset(256, 256),
                1,
                math.pi / 2,
                fullSticker,
              ).paint(c, source, source, [
                (
                  points: const [Offset(120, 256), Offset(360, 256)],
                  width: 50,
                  restore: false,
                ),
                (points: const [Offset(256, 256)], width: 32, restore: true),
              ]),
        );
        codec.dispose();
        source.dispose();
        final webp = stickerWebp(png);
        final result = im.decodeWebP(webp)!;
        expect(result.getPixel(256, 150).a, 0);
        expect(result.getPixel(256, 256).a, 255);
        expect(result.getPixel(150, 256).a, 255);
        expect(webp.length, lessThanOrEqualTo(524288));
      });
    },
  );
}
