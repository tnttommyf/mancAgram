import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/glass.dart';

import 'package:mancagram/preferences.dart';

void main() {
  test(
    'Directional material respects personal assignments and public locks',
    () {
      final p = Preferences((_) async {}, {});
      p.options.addAll({
        'sentWidth': 4.0,
        'roomOverrides--18': {'bubble': 'Standard', 'receivedRadius': 18.0},
      });
      expect(p.forChat(-18).options['sentWidth'], isNull);
      expect(p.forChat(-18).options['receivedRadius'], 18.0);
      p.options['blitzLayers--18'] = {
        'layers': {
          'bubble': {
            'locked': true,
            'value': {'bubble': 'Standard', 'sentWidth': 1.0},
          },
        },
      };
      expect(p.forChat(-18).options['sentWidth'], 1.0);
      expect(p.forChat(-18).options['receivedRadius'], isNull);
      expect(p.forChat(2).options['sentWidth'], 4.0);
    },
  );
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform directional bubble settings survive save', (
      t,
    ) async {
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
          home: BubbleSettings(p),
        ),
      );
      for (final key in ['sent', 'received']) {
        if (key == 'received') {
          expect(p.options['receivedWidth'], isNull);
          await t.tap(find.text('Empfangen'));
          await t.pumpAndSettle();
        }
        for (final name in [
          'Deckkraft',
          'Transparenz',
          'Unschärfe',
          'Glaseffekt',
          'Oberflächenglanz',
          'Umrandungsstärke',
          'Metallic-Glanz',
          'Eckenrundung',
        ]) {
          final f = find.byKey(ValueKey(name));
          await t.scrollUntilVisible(
            f,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
          for (final sign in [-1, 1]) {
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
          }
        }
        final restored = Preferences((_) async {}, jsonDecode(saved));
        expect(restored.options['${key}Width'], 4);
        expect(restored.options['${key}Radius'], 48);
        expect(restored.options['${key}Opacity'], 0);
      }
    });
  }
}
