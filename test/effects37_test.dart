import 'settings_scroll.dart';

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
        var part = EffectPart.rim;
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: Builder(
              builder: (c) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    c,
                    MaterialPageRoute(builder: (_) => Effects(p, part: part)),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        Future<void> tap(String text) async {
          if (text == 'Standard wiederherstellen' || text == 'Speichern') {
            await revealAction(t, find.text(text));
          }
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
        for (final group in EffectPart.values) {
          part = group;
          await tap('Open');
          if (group == EffectPart.mode) {
            await t.tap(find.text('Hell').last);
            await t.pumpAndSettle();
          }
          if (group == EffectPart.waves) await tap('Keine');
          for (final name in switch (group) {
            EffectPart.rim => [
              'Umrandungsstärke',
              'Metallic-Glanz',
              'Rahmentransparenz',
            ],
            EffectPart.cards => [
              'cardHeight',
              'cardWidth',
              'cardGap',
              'Eckenradius',
              'Größe der Profilbilder',
              'Oberflächenglanz',
              'Deckkraft der Chatkarten',
              'Umrandungsstärke',
              'Rahmentransparenz',
              'Metallic-Glanz',
              'Schriftgröße',
            ],
            EffectPart.surface => [
              'Oberflächenglanz',

              'Transparenz',
              'Glaseffekt',
              'Button-Rundung',
            ],
            EffectPart.type => ['Schriftgröße', 'Symbolgröße'],
            _ => <String>[],
          }) {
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
              if (name == 'Transparenz') {
                expect(
                  Theme.of(t.element(find.text('Senden')))
                      .extension<SurfaceValues>()!
                      .opacity,
                  sign < 0 ? 1 : 0,
                );
              }
              if (group == EffectPart.cards) {
                final sample = t
                    .widgetList<CustomPaint>(find.byType(CustomPaint))
                    .map((w) => w.painter)
                    .whereType<FinishPainter>()
                    .first
                    .values;
                final high = sign > 0;
                switch (name) {
                  case 'Oberflächenglanz':
                    expect(sample.gloss, high ? 1 : 0);
                  case 'Deckkraft der Chatkarten':
                    expect(sample.opacity, high ? 1 : 0);
                  case 'Umrandungsstärke':
                    expect(sample.trim.enabled, high);
                  case 'Rahmentransparenz':
                    expect(sample.rimOpacity, high ? 0 : 1);
                  case 'Metallic-Glanz':
                    expect(sample.trim.light, high ? 1 : 0);
                  case 'Schriftgröße':
                    expect(
                      t.widget<Text>(find.text('My profile')).style!.fontSize,
                      closeTo(17 * (high ? 1.35 : .75), .001),
                    );
                }
              }
              if (group == EffectPart.rim && name == 'Umrandungsstärke') {
                expect(values().trim.enabled, sign > 0);
              }
            }
          }
          await tap('Speichern');
        }
        final restored = Preferences((_) async {}, jsonDecode(saved));
        final theme = restored.theme(Brightness.light);
        expect(theme.extension<SurfaceValues>()!.radius, 48);
        expect(theme.iconTheme.size, 34);
        expect(restored.options['cardAvatar'], 130);
        expect(restored.options['cardTextScale'], 135);
        expect(restored.options['cardRimWidth'], 4);
        expect(restored.options['cardRimLight'], 100);
        expect(restored.options['cardRimTransparency'], 100);
        expect(restored.options['cardGloss'], 100);
        expect(restored.options['cardOpacity'], 100);
        expect(restored.options['size'], 28);
        await tap('Open');
        await tap('Standard wiederherstellen');
        await tap('Speichern');
        expect(p.options['waveShape'], isNull);
        expect(p.options['mode'], 'light');
        expect(p.options['symbolSize'], 34);
        expect(p.options['cardWidth'], 100);
        part = EffectPart.rim;
        await tap('Open');
        await tap('Standard wiederherstellen');
        await tap('Speichern');
        expect(p.options['rimWidth'], isNull);
      },
    );
  }
}
