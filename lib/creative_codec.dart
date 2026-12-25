import 'dart:typed_data';
import 'dart:io';

import 'package:image/image.dart' as im;

// Flood from the outer edge only. Similar colours inside a closed subject stay intact.
Uint8List stickerBase((Uint8List, bool, bool) job) {
  final src = im.decodePng(job.$1)!.convert(numChannels: 4);
  final w = src.width, h = src.height;
  if (job.$2) {
    final seen = Uint8List(w * h);
    final todo = <int>[];
    var left = w, right = -1, top = h, bottom = -1;
    for (final pixel in src) {
      if (pixel.a < 240) continue;
      if (pixel.x < left) left = pixel.x;
      if (pixel.x > right) right = pixel.x;
      if (pixel.y < top) top = pixel.y;
      if (pixel.y > bottom) bottom = pixel.y;
    }
    if (right < left) return job.$1;
    for (final (x, y) in [
      (left, top),
      (right, top),
      (left, bottom),
      (right, bottom),
    ]) {
      final seed = src.getPixel(x, y);
      final r = seed.r, g = seed.g, b = seed.b;
      todo.add(y * w + x);
      while (todo.isNotEmpty) {
        final i = todo.removeLast();
        if (seen[i] != 0) continue;
        final px = i % w, py = i ~/ w;
        final p = src.getPixel(px, py);
        if (p.a > 0 &&
            ((p.r - r).abs() + (p.g - g).abs() + (p.b - b).abs() > 105)) {
          continue;
        }
        seen[i] = 1;
        if (px > 0) todo.add(i - 1);
        if (px < w - 1) todo.add(i + 1);
        if (py > 0) todo.add(i - w);
        if (py < h - 1) todo.add(i + w);
      }
    }
    if (src.any((p) => p.a > 0 && seen[p.y * w + p.x] == 0)) {
      for (final p in src) {
        if (seen[p.y * w + p.x] != 0) p.a = 0;
      }
    }
  }
  if (job.$3) {
    final mask = Uint8List(w * h);
    for (final p in src) {
      if (p.a > 90) {
        for (int i = -5; i <= 5; i++) {
          if (p.x + i >= 0 && p.x + i < w) mask[p.y * w + p.x + i] = 1;
        }
      }
    }
    for (final p in src) {
      if (p.a >= 90) continue;
      for (int i = -5; i <= 5; i++) {
        if (p.y + i >= 0 && p.y + i < h && mask[(p.y + i) * w + p.x] != 0) {
          p.setRgba(255, 255, 255, 255);
          break;
        }
      }
    }
  }
  return im.encodePng(src);
}

typedef ClipJob = ({
  String directory,
  int frames,
  double zoom,
  double x,
  double y,
  Uint8List overlay,
});
Uint8List encodeClip(ClipJob job) {
  final overlay = im.decodePng(job.overlay)!;
  final encoder = im.GifEncoder(repeat: 0);
  if (job.frames < 10 || job.frames > 100) throw FormatException();
  for (var i = 0; i < job.frames; i++) {
    final src = im.decodeImage(
      File('${job.directory}/$i.jpg').readAsBytesSync(),
    )!;
    final w = src.width, h = src.height;
    final side = ((w < h ? w : h) / job.zoom).round().clamp(1, w < h ? w : h);
    final box = im.copyCrop(
      src,
      x: ((w - side) * job.x).round(),
      y: ((h - side) * job.y).round(),
      width: side,
      height: side,
    );
    final output = im.copyResize(
      box,
      width: 320,
      height: 320,
      interpolation: im.Interpolation.linear,
    );
    im.compositeImage(output, overlay);
    encoder.addFrame(output, duration: 10);
  }
  return encoder.finish()!;
}

Uint8List stickerWebp(Uint8List png) {
  final image = im.decodePng(png)!;
  for (final quality in [96, 84, 66]) {
    final bytes = im.encodeWebP(image, lossless: false, quality: quality);
    if (bytes.length <= 512 * 1024) return bytes;
  }
  throw StateError('Sticker size');
}
