import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'skins.dart';

// The top quarter carries the motif. Weight chroma and midtones above dark
// backgrounds, then average the strongest hue cluster, not the whole scene.
Color? motifAccent(Iterable<Color> pixels) {
  final scores = List.filled(24, 0.0);
  final data = <(HSVColor, int, double)>[];
  for (final color in pixels) {
    final hsv = HSVColor.fromColor(color);
    if (hsv.alpha < .5 || hsv.saturation < .22 || hsv.value < .32) continue;
    final bin = (hsv.hue / 15).round() % 24;
    final w = hsv.saturation * hsv.value * hsv.value;
    scores[bin] += w;
    data.add((hsv, bin, w));
  }
  if (data.isEmpty) return null;
  final bin = scores.indexOf(scores.reduce((a, b) => a > b ? a : b));
  double sum = 0, hue = 0;
  for (final (tone, index, weight) in data) {
    if (index != bin) continue;
    sum += weight;
    hue += ((tone.hue - 15 * bin + 540) % 360 - 180) * weight;
  }
  return HSVColor.fromAHSV(
    1,
    (bin * 15 + hue / sum + 360) % 360,
    .62,
    1,
  ).toColor();
}

final _uploaded = <String, Color>{};
Future<void> sampleUpload(String key, File file) async {
  if (_uploaded.containsKey(key)) return;
  try {
    final codec = await ui.instantiateImageCodec(
      await file.readAsBytes(),
      targetWidth: 72,
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        if (bytes == null) return;
        final color = motifAccent(
          Iterable.generate(image.width * (image.height ~/ 4), (i) {
            final offset = i * 4;
            return Color.fromARGB(
              bytes.getUint8(offset + 3),
              bytes.getUint8(offset),
              bytes.getUint8(offset + 1),
              bytes.getUint8(offset + 2),
            );
          }),
        );
        if (color != null) _uploaded[key] = color;
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  } catch (_) {
    /* Keep the published palette for unreadable artwork. */
  }
}

class Motif {
  final Color accent;
  final Color glass;
  final Color sent;
  final Color received;
  Motif._(this.accent, this.glass, this.sent, this.received);
  static final _cache = <(String, int, bool), Motif>{};
  static Motif? of(Skin skin, bool dark) {
    if (skin.art == null || skin is SchemeSkin) return null;
    final seed =
        _uploaded[skin.key] ?? Color(_bundled[skin.art] ?? skin.accent);
    return _cache.putIfAbsent((skin.key, seed.toARGB32(), dark), () {
      final h = HSVColor.fromColor(seed);
      final violet = h.hue >= 285 && h.hue < 355;
      Color tone(double offset, double saturation, double value) =>
          HSVColor.fromAHSV(
            1,
            (h.hue + offset + 360) % 360,
            h.saturation < .12 ? 0 : saturation,
            value,
          ).toColor();
      return Motif._(
        tone(0, .63, .99),
        tone(violet ? -40 : -14, dark ? .53 : .15, dark ? .28 : .97),
        tone(-8, .55, dark ? .51 : .87),
        tone(violet ? -52 : 22, dark ? .42 : .21, dark ? .34 : .95),
      );
    });
  }
}

// Representative chromatic peaks sampled from the original upper motifs.
const _bundled = <String, int>{
  '01': 0xff61b7ff,
  '02': 0xffffd461,
  '03': 0xffff61d8,
  '04': 0xffffd061,
  '06': 0xff61b4ff,
  '07': 0xffffac61,
  '08': 0xff61d4ff,
  '09': 0xffffb261,
  '10': 0xff61b4ff,
  'f01': 0xff61d5ff,
  'f02': 0xffff616d,
  'f03': 0xffff6191,
  'f04': 0xff61b5ff,
  'f05': 0xffff61af,
  'f06': 0xffffb361,
  'f07': 0xffff8c61,
  'f08': 0xff6188ff,
  'f09': 0xffffae61,
  'f10': 0xff61d2ff,
  'f12': 0xff61a9ff,
  'f17': 0xffffaf61,
  'f18': 0xff61acff,
  'f19': 0xffffb061,
  'f20': 0xffffd761,
  'f21': 0xffff618c,
  'f22': 0xff61b8ff,
  'f23': 0xffffac61,
  'f24': 0xff6193ff,
  'f25': 0xffff6184,
  'f26': 0xff6261ff,
  'f27': 0xff61abff,
  'f28': 0xffff9161,
  'f29': 0xffff6189,
  'f30': 0xffff6167,
  'f31': 0xffff61aa,
  'f32': 0xffff617f,
  'f33': 0xff61b2ff,
  'f34': 0xffffb761,
  'f35': 0xffffb261,
  'f36': 0xffff61ab,
  'f37': 0xff61b8ff,
  'f38': 0xffaf61ff,
  'f39': 0xffa961ff,
  'f40': 0xff61b0ff,
  'f41': 0xffffb461,
  'f42': 0xff61bcff,
  'f43': 0xffffb561,
  'f44': 0xffffb061,
  'f45': 0xffffac61,
  'f46': 0xffffb061,
  'f47': 0xffffaf61,
  'f48': 0xffffa961,
  'f49': 0xffffac61,
  'f50': 0xff61abff,
  'f51': 0xffff6189,
  'f52': 0xffff6187,
  'f53': 0xffff8761,
  'f54': 0xff61b1ff,
  'f55': 0xffffb261,
  'f56': 0xff6190ff,
  'f57': 0xffffae61,
  'f58': 0xffffac61,
  'f59': 0xffd861ff,
  'f60': 0xffffd261,
  'f61': 0xffffa761,
  'f62': 0xffd861ff,
  'f63': 0xffff6163,
  'f64': 0xffda61ff,
  'f65': 0xffffb861,
  'f66': 0xff61dbff,
  'f67': 0xffffb461,
  'f68': 0xffffff61,
  'f69': 0xffffb661,
  'f70': 0xffff6163,
  'f71': 0xff61acff,
  'f72': 0xff61abff,
  'f73': 0xffffab61,
  'f74': 0xffff61a7,
  'f75': 0xffffaf61,
  'f76': 0xffffae61,
  'f77': 0xffffdf61,
  'f78': 0xff6184ff,
  'f79': 0xff61b5ff,
  'f80': 0xffff61d3,
  'f81': 0xff61a7ff,
  'f82': 0xffffad61,
  'f83': 0xffffb361,
  'f84': 0xffff8961,
  'f85': 0xffff8a61,
  'f86': 0xffff61a7,
  'f87': 0xffff61b3,
  'f88': 0xffff9261,
  'f89': 0xffffae61,
};
