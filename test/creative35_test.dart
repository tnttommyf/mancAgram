import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:mancagram/telegram.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as im;
import 'package:mancagram/creative_codec.dart';
import 'package:mancagram/creative_library.dart';

import 'room_test.dart' show TestSession;

void main() {
  testWidgets(
    'Favorite limit preserves existing Telegram media and falls back locally',
    (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      final calls = <String>[];
      final server = <Json>[];
      s.api = Telegram((r) async {
        calls.add(r['@type']);
        if (r['@type'] == 'getSavedAnimations') return {'animations': server};
        if (r['@type'] == 'getOption') return {'value': '1'};
        return {'@type': 'ok'};
      });
      Json media(int i) => {
        'width': 100,
        'animation': {
          'id': i,
          'remote': {'id': 'file$i'},
        },
      };
      server.add(media(1));
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('ok'))));
      final c = t.element(find.text('ok'));
      await toggleMedia(c, s, media(2), true, onlyAdd: true);
      expect(storedMedia(s, savedKey(true)).keys, ['file2']);
      expect(calls.contains('addSavedAnimation'), isFalse);
      for (int i = 3; i <= 20; i++) {
        await toggleMedia(c, s, media(i), true, onlyAdd: true);
      }
      final attempt = toggleMedia(c, s, media(21), true, onlyAdd: true);
      await t.pumpAndSettle();
      expect(find.textContaining('20 Favoriten erreicht'), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await attempt;
      expect(storedMedia(s, savedKey(true)).length, 19);
      expect(calls.contains('removeSavedAnimation'), isFalse);
    },
  );

  test(
    'Sticker border mask, reversible cutout and Telegram WebP dimensions',
    () {
      final src = im.Image(width: 512, height: 512, numChannels: 4)
        ..clear(im.ColorRgba8(30, 40, 50, 255));
      im.fillRect(
        src,
        x1: 100,
        y1: 100,
        x2: 400,
        y2: 400,
        color: im.ColorRgba8(190, 40, 50, 255),
      );
      final bytes = im.encodePng(src);
      final edited = stickerBase((bytes, true, true));
      final png = im.decodePng(edited)!;
      expect(png.getPixel(5, 5).a, 0);
      expect(png.getPixel(97, 200).r, 255);
      expect(png.getPixel(200, 200).r, 190);
      expect(
        im.decodePng(stickerBase((bytes, false, false)))!.getPixel(5, 5).a,
        255,
      );
      final webp = stickerWebp(edited);
      expect(webp.length, lessThanOrEqualTo(524288));
      final output = im.decodeWebP(webp)!;
      expect(output.width, 512);
      expect(output.getPixel(5, 5).a, 0);
    },
  );
  test('Looping animation has ten frames, crop and one-second duration', () {
    final dir = Directory.systemTemp.createTempSync('gif35');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (int i = 0; i < 10; i++) {
      final image = im.Image(width: 80, height: 52)
        ..clear(im.ColorRgb8(20 * i, 30, 40));
      File('${dir.path}/$i.jpg').writeAsBytesSync(im.encodeJpg(image));
    }
    final overlay = im.Image(width: 320, height: 320, numChannels: 4);
    final gif = encodeClip((
      directory: dir.path,
      frames: 10,
      zoom: 1.5,
      x: .1,
      y: .3,
      overlay: im.encodePng(overlay),
    ));
    final decoded = im.decodeGif(gif)!;
    expect(decoded.width, 320);
    expect(decoded.numFrames, 10);
    expect(
      decoded.frames.last.getPixel(9, 9).r,
      greaterThan(decoded.frames.first.getPixel(9, 9).r + 90),
    );
    expect(decoded.frames.fold<int>(0, (n, f) => n + f.frameDuration), 1000);
    expect(decoded.loopCount, 0);
  });
  test('recent GIFs deduplicate without touching favorites', () {
    final s = TestSession();
    addTearDown(s.events.close);
    for (final key in ['one', 'two', 'one']) {
      rememberAnimation(s, {
        'animation': {
          'remote': {'id': key},
        },
        'width': 220,
      });
    }
    expect(storedMedia(s, gifRecent).keys, ['one', 'two']);
    expect(storedMedia(s, savedKey(true)), isEmpty);
  });
}
