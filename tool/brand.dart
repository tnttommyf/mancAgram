// Run with dart run tool/brand.dart after supplying the unmodified originals.
import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  final dir = Directory('assets/originals');
  final names =
      jsonDecode(File('${dir.path}/manifest.json').readAsStringSync()) as Map;
  final files = dir.listSync().whereType<File>();
  final missing = <String>[];
  img.Image? logo;
  for (final name in [...names.keys, 'logo']) {
    final matches = files
        .where(
          (f) =>
              f.path.startsWith('${dir.path}/$name.') &&
              RegExp(
                r'\.(jpeg|jpg|webp|png)$',
                caseSensitive: false,
              ).hasMatch(f.path),
        )
        .toList();
    if (matches.length != 1) {
      missing.add(name);
      continue;
    }
    final image = img.decodeImage(matches.single.readAsBytesSync());
    if (image == null || image.numFrames != 1) {
      throw FormatException('Invalid file $name');
    }
    if (name == 'logo') logo = image;
  }
  if (missing.isNotEmpty) {
    stderr.writeln('Missing or ambiguous originals: ${missing.join(", ")}');
    exitCode = 1;
    return;
  }
  final source = logo!;
  if (source.hasAlpha && source.any((p) => p.aNormalized < 1)) {
    throw FormatException('iOS requires an opaque icon.');
  }
  final rgb = source.convert(numChannels: 3);
  void export(String path, int size) {
    final icon = img.copyResize(
      rgb,
      width: size,
      height: size,
      maintainAspect: true,
      backgroundColor: rgb.getPixel(0, 0),
      interpolation: img.Interpolation.average,
    );
    File(path).writeAsBytesSync(img.encodePng(icon));
  }

  const root = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
  final data = jsonDecode(File('$root/Contents.json').readAsStringSync());
  for (final spec in data['images']) {
    final points = double.parse(spec['size'].split('x').first);
    final scale = int.parse(spec['scale'].split('x').first);
    export('$root/${spec['filename']}', (scale * points).round());
  }
  const android = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };
  for (final e in android.entries) {
    export('android/app/src/main/res/mipmap-${e.key}/ic_launcher.png', e.value);
  }
}
