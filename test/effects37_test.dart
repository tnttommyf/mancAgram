import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/effects.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/preferences.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform appearance preview and independent controls survive save',
      (t) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        String saved = '';
        final p = Preferences((json) async {
          saved = json;
        }, {});
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: Builder(
              builder: (c) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    c,
                    MaterialPageRoute(builder: (_) => Effects(p)),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        Future<void> tap(String text) async {
          await t.tap(find.text(text).first);
          await t.pumpAndSettle();
        }

        await tap('Open');
        final preview = find.text('Globale Suche');
        SurfaceValues values() =>
            Theme.of(t.element(preview)).extension<SurfaceValues>()!;
        await tap('Matt');
        expect(values().trim.light, 0);
        await tap('Seidenglanz');
        expect(values().trim.light, .5);
        await tap('Hochglanz');
        expect(values().trim.light, 1);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(p.options['effects37'], isNull);
        await tap('Open');
        for (final name in [
          'Umrandungsstärke',
          'Metallic-Glanz',
          'Rahmentransparenz',
          'Eckenradius',
          'Oberflächenglanz',
          'Deckkraft',
          'Transparenz',
          'Glaseffekt',
          'Button-Rundung',
          'Schriftgröße',
          'Symbolgröße',
        ]) {
          final f = find.byKey(ValueKey(name));
          await t.scrollUntilVisible(
            f,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
          for (final sign in [-1, 1]) {
            await Scrollable.ensureVisible(t.element(f), alignment: .5);
            await t.pumpAndSettle();
            await t.timedDrag(
              f,
              Offset(sign * 250.0, 0),
              const Duration(milliseconds: 130),
            );
            await t.pumpAndSettle();
            final slider = t.widget<Slider>(f);
            expect(
              slider.value,
              closeTo(sign < 0 ? slider.min : slider.max, .01),
              reason: name,
            );
            if (name == 'Deckkraft') expect(values().opacity, sign < 0 ? 0 : 1);
            if (name == 'Umrandungsstärke') {
              expect(values().trim.enabled, sign > 0);
            }
          }
        }
        await tap('Speichern');
        final restored = Preferences((_) async {}, jsonDecode(saved));
        final theme = restored.theme(Brightness.light);
        expect(theme.extension<SurfaceValues>()!.radius, 48);
        expect(theme.iconTheme.size, 34);
        expect(restored.options['size'], 28);
        await tap('Open');
        await tap('Alles zurücksetzen');
        await tap('Speichern');
        expect(p.options['symbolSize'], isNull);
        expect(p.options['rimWidth'], isNull);
      },
    );
  }
}
