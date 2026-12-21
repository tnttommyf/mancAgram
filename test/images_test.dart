import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mancagram/images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final lossless in [true, false]) {
    test(
      'strip GPS metadata and preserve dimensions lossless=$lossless',
      () async {
        final raw = img.Image(width: 20, height: 30);
        raw.exif.gpsIfd.gpsLatitudeRef = 'N';
        raw.exif.gpsIfd.gpsLongitudeRef = 'W';
        raw.exif.gpsIfd.gpsLatitude = 48.8566;
        raw.exif.gpsIfd.gpsLongitude = 2.3522;
        raw.exif.imageIfd[270] = 'Location-Sensitive';
        final encoded = img.encodeJpg(raw);
        expect(img.decodeJpg(encoded)!.exif.gpsIfd.isEmpty, false);
        final result = await cleanImage(encoded, lossless);
        final image = img.decodeImage(result.bytes)!;
        expect(image.width, 20);
        expect(image.height, 30);
        expect(image.exif.gpsIfd.isEmpty, true);
        expect(
          latin1.decode(result.bytes),
          isNot(contains('Location-Sensitive')),
        );
      },
    );
  }
}
