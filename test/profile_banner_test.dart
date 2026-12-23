import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/profile_share.dart';
import 'package:mancagram/profile_banner.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/design_menu.dart';

void main() {
  test('Crop bounds, ratio and banner encoding', () {
    for (final size in [const Size(1000, 2000), const Size(2600, 320)]) {
      for (final zoom in [1.0, 2.0, 4.0]) {
        for (final x in [0.0, 0.5, 1.0]) {
          final r = cropArea(size.width, size.height, zoom, x, 1 - x);
          expect(r.width / r.height, closeTo(3, .0001));
          expect(
            r.left >= 0 &&
                r.top >= 0 &&
                r.right <= size.width + .001 &&
                r.bottom <= size.height + .001,
            isTrue,
          );
        }
      }
    }
    final data = encodeBanner(Uint8List(1200 * 400 * 4));
    final pic = img.decodeJpg(data)!;
    expect([pic.width, pic.height], [1200, 400]);
  });
  testWidgets('View shared banner and palette without changing the viewer', (
    t,
  ) async {
    final p = Preferences((_) async {}, {
      'options': <String, dynamic>{'profilePalette': 'Cherry Red', 'sent': 123},
    });
    final before = jsonEncode(p.options);
    final s = Session(0)
      ..me = {'id': 4}
      ..preferences = p;
    final child = ProfileBanner(8, false, {
      'banner': base64Encode(encodeBanner(Uint8List(1200 * 400 * 4))),
    });
    expect(profileSurface(p, null, child), same(child));
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            expect(
              designLinks(c, s).where((e) => e.$1 == 'Profilbanner'),
              hasLength(1),
            );
            return Scaffold(body: profileSurface(p, 'Deep Purple', child));
          },
        ),
      ),
    );
    await t.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(
      Theme.of(t.element(find.byType(Image))).scaffoldBackgroundColor,
      const Color(0xff23163c),
    );
    expect(jsonEncode(p.options), before);
    await t.pumpWidget(const MaterialApp(home: ProfileBanner(10, false, null)));
    expect(find.byType(Image), findsNothing);
    final service = ProfileShare(s);
    s.me = {'id': 8};
    expect(service.valid, isFalse);
    expect(service.allowed, isFalse);
  });
}
