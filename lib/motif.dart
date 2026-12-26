import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'skins.dart';

typedef MotifPair = (Color, Color);

// Only the upper illustration participates. A large dark canvas must not
// outweigh a small bright subject. Merge neighbouring hues at the red seam.
MotifPair? motifPair(Iterable<Color> pixels) {
  final weights = List.filled(36, 0.0);
  final data = <(HSVColor, double)>[];
  double light = 0;
  int count = 0;
  for (final pixel in pixels) {
    final h = HSVColor.fromColor(pixel);
    if (h.alpha < .55) continue;
    count++;
    light += h.value;
    if (h.saturation < .16 || h.value < .25) continue;
    final w = h.saturation * h.value * h.value;
    final i = (h.hue / 10).round();
    weights[i % 36] += w;
    weights[(i + 35) % 36] += w * .55;
    weights[(i + 1) % 36] += w * .55;
    data.add((h, w));
  }
  if (count == 0) return null;
  final mean = light / count;
  if (data.isEmpty) {
    return (
      HSVColor.fromAHSV(1, 0, 0, .68 + .28 * mean).toColor(),
      HSVColor.fromAHSV(1, 0, 0, .2 + .43 * mean).toColor(),
    );
  }
  double distance(double h, double pivot) => (h - pivot + 540) % 360 - 180;
  Color cluster(int bin) {
    double sum = 0, hue = 0, sat = 0, value = 0;
    for (final (tone, w) in data) {
      final d = distance(tone.hue, bin * 10.0);
      if (d.abs() > 16) continue;
      sum += w;
      hue += d * w;
      sat += tone.saturation * w;
      value += tone.value * w;
    }
    return HSVColor.fromAHSV(
      1,
      (bin * 10 + hue / sum + 360) % 360,
      (sat / sum).clamp(.0, 1.0),
      (value / sum).clamp(.0, 1.0),
    ).toColor();
  }

  final primary = weights.indexOf(weights.reduce((a, b) => a > b ? a : b));
  final main = cluster(primary);
  int? secondary;
  for (int i = 0; i < 36; i++) {
    if (distance(i * 10.0, primary * 10.0).abs() < 38 ||
        weights[i] < weights[primary] * .035) {
      continue;
    }
    if (secondary == null || weights[i] > weights[secondary]) secondary = i;
  }
  if (secondary != null) return (main, cluster(secondary));
  // Monochrome artwork gets its own shadow or pearl tone, never a made-up hue.
  final h = HSVColor.fromColor(main);
  return (
    main,
    h
        .withSaturation(h.saturation * (mean < .42 ? 0.28 : .49))
        .withValue(.18 + .64 * mean)
        .toColor(),
  );
}

Color? motifAccent(Iterable<Color> pixels) => motifPair(pixels)?.$1;
final _uploaded = <String, MotifPair>{};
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
        final color = motifPair(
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
  static final _cache = <(String, int, int, bool), Motif>{};
  static Motif? of(Skin skin, bool dark) {
    if (skin.art == null || skin is SchemeSkin) return null;
    final pair = _bundled[skin.art];
    final (first, second) =
        _uploaded[skin.key] ??
        (Color(pair?.$1 ?? skin.accent), Color(pair?.$2 ?? skin.surface));
    return _cache.putIfAbsent(
      (skin.key, first.toARGB32(), second.toARGB32(), dark),
      () {
        final a = HSVColor.fromColor(first), b = HSVColor.fromColor(second);
        Color tone(HSVColor h, double saturation, double value) =>
            HSVColor.fromAHSV(
              1,
              h.hue,
              (h.saturation * saturation).clamp(0.0, .95),
              value,
            ).toColor();
        final accent = tone(a, .93, .87 + .13 * a.value);
        final glass = tone(
          b,
          dark ? 0.82 : .25,
          dark ? 0.114 + .205 * b.value : .915 + .075 * b.value,
        );
        return Motif._(
          accent,
          glass,
          tone(
            a,
            dark ? 1.06 : .71,
            dark ? 0.37 + .24 * a.value : .82 + .1 * a.value,
          ),
          tone(
            b,
            dark ? 0.95 : .53,
            dark ? 0.16 + .34 * b.value : .82 + .15 * b.value,
          ),
        );
      },
    );
  }
}

// Main colour and contrasting detail of each built-in upper illustration.
// Uploaded versions use the revision-specific samples above.
const _bundled = <String, (int, int)>{
  '01': (0xffb9cddd, 0xffab2135),
  '02': (0xffffc02b, 0xff1875bd),
  '03': (0xfff960c2, 0xff55cfff),
  '04': (0xfff7b947, 0xff38343b),
  '06': (0xfff1b856, 0xff165f9b),
  '07': (0xfff5b489, 0xff6185c5),
  '08': (0xffdbac53, 0xff16866a),
  '09': (0xffff8e36, 0xff433567),
  '10': (0xffb2ceef, 0xff222b38),
  'f01': (0xff52dcfa, 0xff1364ba),
  'f02': (0xffdc304c, 0xff262327),
  'f03': (0xffff98b6, 0xff4a436a),
  'f04': (0xff70b3fd, 0xff2f394d),
  'f05': (0xffff63b1, 0xff4e9cd1),
  'f06': (0xffffb84e, 0xff559632),
  'f07': (0xfff7b066, 0xffef7baa),
  'f08': (0xff977dff, 0xff459ee4),
  'f09': (0xffff64c9, 0xff506adc),
  'f10': (0xff409cd6, 0xff134782),
  'f12': (0xffb0ddff, 0xff415ea7),
  'f17': (0xffffad39, 0xff8e2422),
  'f18': (0xfff5bb6b, 0xff335d88),
  'f19': (0xfff8c376, 0xff202e48),
  'f20': (0xffffe162, 0xffcf6492),
  'f21': (0xffee6790, 0xff659338),
  'f22': (0xff59bdff, 0xff368761),
  'f23': (0xffff9128, 0xff971e0b),
  'f24': (0xffb5c9ff, 0xff344f9e),
  'f25': (0xffff5478, 0xff911232),
  'f26': (0xffaa79fc, 0xff282289),
  'f27': (0xff9fafc3, 0xff272938),
  'f28': (0xffffc287, 0xff304266),
  'f29': (0xffff89ae, 0xff583c66),
  'f30': (0xffdc2443, 0xff223042),
  'f31': (0xffff6cae, 0xffa24631),
  'f32': (0xffe53756, 0xff5c1724),
  'f33': (0xff67aeff, 0xffb47625),
  'f34': (0xffe3ad58, 0xff204879),
  'f35': (0xffefae46, 0xff281d11),
  'f36': (0xffff82ba, 0xff65bdea),
  'f37': (0xffbddfff, 0xff3570af),
  'f38': (0xffbb86ff, 0xfff0939f),
  'f39': (0xffb477fb, 0xffff8523),
  'f40': (0xff73c6ff, 0xff23549f),
  'f41': (0xffffd173, 0xff1d5b9e),
  'f42': (0xffffab58, 0xff24659e),
  'f43': (0xffe3a74d, 0xff496129),
  'f44': (0xfff88943, 0xff4b6436),
  'f45': (0xffffaf40, 0xff914122),
  'f46': (0xfff9ba61, 0xff245579),
  'f47': (0xfff49544, 0xff285a79),
  'f48': (0xfff0ae63, 0xff364d76),
  'f49': (0xfff99c51, 0xff34426a),
  'f50': (0xff5de4be, 0xff524ba3),
  'f51': (0xfff877ba, 0xff9d3050),
  'f52': (0xffff96aa, 0xffba7249),
  'f53': (0xfffd7e65, 0xff353b83),
  'f54': (0xff428cde, 0xffcf883e),
  'f55': (0xffe9be76, 0xffdfd2c8),
  'f56': (0xffced5e2, 0xff797787),
  'f57': (0xffff8c22, 0xff639532),
  'f58': (0xffe09544, 0xff591d10),
  'f59': (0xffd16ef8, 0xff662c68),
  'f60': (0xfff8c34f, 0xff177242),
  'f61': (0xfff0c297, 0xffb89180),
  'f62': (0xffcb59f2, 0xff218db8),
  'f63': (0xffef4555, 0xff2c272c),
  'f64': (0xffc185f8, 0xff42286c),
  'f65': (0xff47cec5, 0xffb19136),
  'f66': (0xff69d7f0, 0xffd29d6a),
  'f67': (0xffffc037, 0xff936120),
  'f68': (0xffc0de45, 0xff427526),
  'f69': (0xfff9ae38, 0xff1b425b),
  'f70': (0xfffb5354, 0xffb72b35),
  'f71': (0xff51affb, 0xffc8302e),
  'f72': (0xff63b5ff, 0xfff054a7),
  'f73': (0xffa8d63b, 0xffb77945),
  'f74': (0xfffd87bf, 0xff596936),
  'f75': (0xfff9b445, 0xff4e2c14),
  'f76': (0xfff2bf6e, 0xff492618),
  'f77': (0xff9acc48, 0xffc64a29),
  'f78': (0xff7897fb, 0xffad509c),
  'f79': (0xffd1d1d1, 0xff333333),
  'f80': (0xfffb35ac, 0xff5923ae),
  'f81': (0xfff4ac75, 0xff416998),
  'f82': (0xffe8ad6c, 0xff583116),
  'f83': (0xfff4c379, 0xff2b1d17),
  'f84': (0xffea83bb, 0xff9976d0),
  'f85': (0xffd87353, 0xff602f21),
  'f86': (0xffff388b, 0xff520e32),
  'f87': (0xffff48b6, 0xff66105a),
  'f88': (0xfff59639, 0xff56261a),
  'f89': (0xffd1a077, 0xff272126),
};
