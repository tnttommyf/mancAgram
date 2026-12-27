import 'package:mancagram/appearance.dart';

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/cover_motion.dart';
import 'package:mancagram/skins.dart';

void main() {
  test('All 46 renderers react to every parameter', () async {
    final failures = <String>[];
    for (final (i, name) in effects.indexed) {
      Future<Uint8List> frame({
        double scale = 1,
        double rate = 1,
        int count = 7,
        double alpha = 1,
      }) async {
        final r = ui.PictureRecorder();
        MotionPainter(
          const AlwaysStoppedAnimation(.048),
          [i],
          Colors.amber,
          Colors.teal,
          {i: (scale: scale, rate: rate, count: count, alpha: alpha)},
        ).paint(Canvas(r), const Size(180, 240));
        final pic = r.endRecording();
        final image = await pic.toImage(180, 240);
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        image.dispose();
        pic.dispose();
        return bytes!.buffer.asUint8List();
      }

      final base = await frame();
      for (final e in {
        'size': await frame(scale: 2.5),
        'speed': await frame(rate: 4.7),
        'count': await frame(count: 150),
        'opacity': await frame(alpha: .2),
      }.entries) {
        if (listEquals(base, e.value)) failures.add('$name ${e.key}');
      }
      if ((await frame(count: 1)).every((v) => v == 0)) {
        failures.add('$name invisible');
      }
      expect((await frame(alpha: 0)).every((v) => v == 0), isTrue);
    }
    expect(failures, isEmpty);
  });
  test('One matching automatic effect per cover', () {
    for (final e in {
      'Holo Punch': 45,
      'London Fight Night': 45,
      'Boxdesign': 45,
      'Herzdesign': 21,
      'Seifenblasen': 22,
      'Herbst': 8,
      'Weihnachten': 6,
    }.entries) {
      expect(matchedEffects(Skin(e.key, 0, 0, 0, 0, 0), Colors.green), [
        e.value,
      ]);
    }
    for (final skin in specialSkins) {
      expect(matchedEffects(skin, Color(skin.accent)), hasLength(1));
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Preview and restored effect parameters $platform', (t) async {
      t.view.physicalSize = const Size(420, 1220);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      String saved = '';
      final p =
          Preferences((v) async {
              saved = v;
            }, {})
            ..options['coverMotion'] = <String, dynamic>{
              'enabled': true,
              'auto': false,
              'ids': [45],
            };
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute<void>(builder: (_) => MotionSettings(p)),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(ExpansionTile), findsOneWidget);
      expect(find.byType(Slider), findsNWidgets(4));
      MotionParams preview() => t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<MotionPainter>()
          .single
          .settings[45]!;
      for (final e in {
        'size': 225.0,
        'speed': 350.0,
        'count': 101.0,
        'transparency': 75.0,
      }.entries) {
        final before = preview();
        t.widget<Slider>(find.byKey(ValueKey('motion-${e.key}'))).onChanged!(
          e.value,
        );
        await t.pump();
        expect(preview(), isNot(before));
      }
      final result = preview();
      expect(result, (scale: 2.25, rate: 3.5, count: 101, alpha: .25));
      await t.tap(find.text('Speichern'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      final restored = Preferences((_) async {}, jsonDecode(saved));
      expect(motionParams(restored.options['coverMotion'], 45), result);
    });
  }
}
