import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/cover_motion.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  test('14 collections, 137 additions, every saved identifier once', () {
    expect(motionGroups.map((g) => g.names.length), [
      6,
      12,
      6,
      6,
      15,
      10,
      5,
      10,
      10,
      10,
      15,
      10,
      12,
      10,
    ]);
    final ids = [
      for (final g in motionGroups) ...[
        ...g.legacy,
        for (int n = 0; n < g.names.length; n++) g.first + n,
      ],
    ];
    expect(ids..sort(), List.generate(183, (i) => i));
    expect(motionNames.take(46), effects);
    expect(motionNames[45], 'Boxing Gloves');
    expect(motionLabel(126), isNot(motionLabel(151)));
    expect(motionNames.skip(46).toSet().length, 127);
    final options = {
      'auto': false,
      'ids': [45, 161, 182, 45, 199],
    };
    expect(activeMotion(options, standardSkins.first, Colors.blue), [
      182,
    ]);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Every new preview moves with a transparent background $platform',
      (t) async {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: const Scaffold(),
          ),
        );
        final root = t.element(find.byType(Scaffold));
        for (int id = 46; id < 183; id++) {
          await t.runAsync(
            () => precacheImage(AssetImage('assets/motion/$id.webp'), root),
          );
          final cfg = {
            'enabled': true,
            'auto': false,
            'ids': [id],
            'tuning': {
              '$id': {'size': 135, 'count': 1, 'speed': 114, 'transparency': 5},
            },
          };
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(body: CoverMotion(cfg, standardSkins.first)),
            ),
          );
          await t.pump(const Duration(milliseconds: 40));
          final painter = t
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .map((w) => w.painter)
              .whereType<MotionPainter>()
              .single;
          expect(painter.textures[id]?.shader, isNotNull, reason: '$id');
          Future<Uint8List> frame(double time, MotionParams params) async {
            final rec = ui.PictureRecorder();
            MotionPainter(
              AlwaysStoppedAnimation(time),
              [id],
              Colors.red,
              Colors.green,
              {id: params},
              painter.textures,
            ).paint(Canvas(rec), const Size(128, 160));
            final pic = rec.endRecording();
            final bytes = await t.runAsync(() async {
              final image = await pic.toImage(128, 160);
              final raw = await image.toByteData();
              image.dispose();
              return raw!.buffer.asUint8List();
            });
            pic.dispose();
            return bytes!;
          }

          final params = painter.settings[id]!;
          final one = await frame(.007, params);
          final two = await frame(.018, params);
          expect(one.any((b) => b != 0), isTrue, reason: 'invisible $id');
          expect(one[3], 0);
          expect(listEquals(one, two), isFalse, reason: 'static $id');
          if (id >= 151 && id <= 160) {
            for (int pixel = 0; pixel < one.length; pixel += 4) {
              if ((one[pixel] - one[pixel + 1]).abs() > 3 ||
                  (one[pixel] - one[pixel + 2]).abs() > 3) {
                fail('tinted white ocean $id');
              }
            }
          }
          for (final variation in [
            (scale: .25, rate: params.rate, count: 1, alpha: params.alpha),
            (scale: params.scale, rate: 5.0, count: 1, alpha: params.alpha),
            (
              scale: params.scale,
              rate: params.rate,
              count: 150,
              alpha: params.alpha,
            ),
            (scale: params.scale, rate: params.rate, count: 1, alpha: .31),
          ]) {
            final changed = await frame(.007, variation);
            expect(listEquals(one, changed), isFalse, reason: '$id $variation');
          }
          final hidden = await frame(.007, (
            scale: 3.0,
            rate: 5.0,
            count: 150,
            alpha: 0.0,
          ));
          expect(hidden.any((b) => b != 0), isFalse);
          expect(t.takeException(), isNull);
        }
        await t.pumpWidget(const SizedBox());
      },
      timeout: const Timeout(Duration(minutes: 4)),
    );
    testWidgets(
      'Select diamond gloves and save without changing old gloves $platform',
      (t) async {
        t.view.physicalSize = const Size(430, 950);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        String stored = '';
        final p = Preferences(
          (data) async {
            stored = data;
          },
          {
            'options': <String, dynamic>{
              'coverMotion': <String, dynamic>{
                'enabled': false,
                'auto': false,
                'ids': [45],
                'tuning': {
                  '45': {'speed': 123},
                },
              },
            },
          },
        );
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () => Navigator.push(
                    c,
                    MaterialPageRoute(builder: (_) => MotionSettings(p)),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        expect(find.byType(CoverMotion), findsNothing);
        Future<void> tap(Finder f) async {
          await t.ensureVisible(f);
          await t.pumpAndSettle();
          await t.tap(f);
          await t.pump();
          await t.pump(const Duration(milliseconds: 450));
        }

        await tap(find.text('Boxing Gloves'));
        expect(find.text('Boxing World'), findsNothing);
        expect(find.text('Ocean Dolphins · Rainbow'), findsOneWidget);
        expect(find.text('Ocean Dolphins · White'), findsOneWidget);
        expect(find.byKey(const ValueKey('motion-effect-45')), findsOneWidget);
        await tap(find.byKey(const ValueKey('motion-effect-161')));
        expect(find.byType(CoverMotion), findsOneWidget);
        for (final field in ['size', 'speed', 'count', 'transparency']) {
          t.widget<Slider>(find.byKey(ValueKey('motion-$field'))).onChanged!(
            42,
          );
          await t.pump();
        }
        await t.ensureVisible(find.text('Speichern'));
        await t.pump();
        await t.tap(find.text('Speichern'));
        await t.pumpAndSettle();
        final restored = Preferences(
          (_) async {},
          jsonDecode(stored),
        ).options['coverMotion'];
        expect(restored['ids'], [161]);
        expect(restored['tuning']['45']['speed'], 123);
        expect(restored['tuning']['161'], {
          'size': 42,
          'speed': 42,
          'count': 42,
          'transparency': 42,
        });
      },
    );
  }
}
