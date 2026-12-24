import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/profile_crest.dart';
import 'package:mancagram/banner_position.dart';
import 'package:mancagram/profile_share.dart';

import 'room_test.dart';

void main() {
  test('Normalised position round trip and local save', () async {
    final s = TestSession()
      ..me = {'id': 1}
      ..state = 'Ready';
    const value = BannerPosition(Offset(.1, -.15), 1.2);
    await savePosition(ProfileShare(s), value, null, shared: false);
    final loaded = BannerPosition.read(
      jsonDecode(jsonEncode(s.preferences.options['bannerPosition'])),
    );
    expect(loaded.json, value.json);
    expect(BannerPosition.read({'zoom': 200, 'x': -6}).json, {
      'zoom': 4,
      'x': -2,
      'y': 0,
    });
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Drag, pinch, reset and save over fixed portrait $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(375, 660);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession();
      final bytes = File('assets/scenes/f85-full.jpg').readAsBytesSync();
      BannerPosition? stored;
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: PositionBanner(
            bytes,
            const BannerPosition(),
            const SizedBox.square(dimension: 130, key: ValueKey('portrait')),
            (value) async {
              stored = value;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      BannerPosition current() =>
          t.widget<BannerFrame>(find.byType(BannerFrame)).position;
      final frame = find.byType(BannerFrame);
      final portrait = find.byKey(const ValueKey('portrait'));
      final rect = t.getRect(portrait);
      await t.dragFrom(t.getCenter(frame), const Offset(55, 0));
      await t.pumpAndSettle();
      expect(current().offset.dx, greaterThan(0));
      await t.dragFrom(t.getCenter(frame), const Offset(0, -38));
      await t.pumpAndSettle();
      expect(current().offset.dy, lessThan(0));
      final center = t.getCenter(frame);
      final a = await t.startGesture(center - const Offset(30, 0));
      final b = await t.startGesture(center + const Offset(30, 0));
      await t.pump();
      for (int i = 0; i < 5; i++) {
        await a.moveBy(const Offset(-8, 0));
        await b.moveBy(const Offset(8, 0));
        await t.pump();
      }
      await a.up();
      await b.up();
      await t.pumpAndSettle();
      expect(current().zoom, greaterThan(1));
      expect(t.getRect(portrait), rect);
      expect(find.byType(ProfileCrest), findsOneWidget);
      expect(stored, isNull);
      await t.tap(find.text('Reset position'));
      await t.pumpAndSettle();
      expect(current().json, const BannerPosition().json);
      await t.dragFrom(t.getCenter(frame), const Offset(-50, 0));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(stored!.offset.dx, lessThan(0));
    });
  }
}
