// Extract decorative regions only. No private directory, complete screenshots,
// navigation, chat list, examples or avatars go into the Flutter asset bundle.
import 'dart:io';
import 'dart:math';

import 'package:image/image.dart' as img;

// Coordinates in a 320-point reference. Exact approved public files only.
// name, header end, footer start, footer end, side controls y, inner right edge
const regions = [
  ('01_Boxing', 141, 399, 501, 92, 230),
  ('02_Sunflower', 104, 348, 500, 62, 238),
  ('03_Unicorn_Candy', 104, 347, 500, 63, 238),
  ('04_TNT_Fury', 114, 347, 498, 69, 235),
  ('06_Manchester', 111, 339, 495, 72, 239),
  ('07_Warnemuende', 115, 347, 496, 75, 234),
  ('08_Mystic_Forest', 113, 339, 494, 72, 238),
  ('09_Halloween', 118, 346, 493, 76, 237),
  ('10_Gothic_Romance', 148, 379, 493, 108, 235),
];
void main(List<String> args) {
  final output = Directory('assets/scenes')..createSync();
  for (final (name, top, start, end, side, right) in regions) {
    final input = File('${args.single}/Themendesigns/$name.jpg');
    final image = img.decodeJpg(input.readAsBytesSync())!;
    if (image.width != 941 || image.height < 1670 || image.height > 1672) {
      throw FormatException(name);
    }
    final scale = image.width / 320;
    final head = img
        .copyCrop(
          image,
          x: 0,
          y: 0,
          width: image.width,
          height: (top * scale).floor(),
        )
        .convert(numChannels: 4);
    for (final p in head) {
      final x = p.x / scale, y = p.y / scale;
      // Hard exclusion of control areas, feathering only on the artwork side.
      var distance = max(side - y, min(x - 48, right - x));
      if (name == '01_Boxing') {
        distance = min(distance, max(x - 72, y - 63));
      }
      p.a = (255 * (distance / 10).clamp(0, 1)).round();
      if (p.a == 0) {
        p.setRgb(0, 0, 0);
      }
    }
    final bottom = img.copyCrop(
      image,
      x: 0,
      y: (start * scale).ceil(),
      width: image.width,
      height: ((end - start) * scale).floor(),
    );
    final id = name.substring(0, 2);
    File('${output.path}/$id-top.png').writeAsBytesSync(img.encodePng(head));
    File('${output.path}/$id-base.jpg')
        .writeAsBytesSync(img.encodeJpg(bottom, quality: 94));
  }
}
