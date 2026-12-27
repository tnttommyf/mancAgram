import 'settings_scroll.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/typeface_picker.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Font menu, preview scale and separate ink $platform', (
      t,
    ) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()..me = {'id': 1};
      addTearDown(s.events.close);
      final p = s.preferences;
      p.options.addAll({
        'inkAuto/sent': false,
        'ink/sent': 0xff112233,
        'inkAuto/received': false,
        'ink/received': 0xff225566,
      });
      await t.pumpWidget(
        MaterialApp(
          theme: appThemes(p).dark.copyWith(platform: platform),
          home: TypefacePicker(s),
        ),
      );
      expect(find.text('Manrope'), findsNothing);
      await t.tap(find.text('Roboto'));
      await t.pumpAndSettle();
      await t.tap(find.text('Manrope'));
      await t.pumpAndSettle();
      expect(find.text('Outfit'), findsNothing);
      expect(find.text('Manrope'), findsOneWidget);
      final slider = t.widget<Slider>(
        find.byKey(const ValueKey('personalFontPercent')),
      );
      slider.onChanged!(180);
      await t.pumpAndSettle();
      for (final e in t.elementList(find.byType(Bubble))) {
        final b = e.widget as Bubble;
        expect(MediaQuery.textScalerOf(e).scale(10), closeTo(18, .001));
        expect(
          personalInk(e, b.prefs, b.own, Colors.black),
          Color(b.own ? 0xff112233 : 0xff225566),
        );
      }
      expect(find.byType(Bubble), findsNWidgets(2));
      expect(personalFontFactor(p), 1);
      await revealAction(
        t,
        find.textContaining(RegExp(r'^(Save|Speichern)$')),
        list: find.byKey(const ValueKey('typeface-controls')),
      );
      await t.tap(
        find.text('Speichern').evaluate().isEmpty
            ? find.text('Save')
            : find.text('Speichern'),
      );
      await t.pump();
      expect(p.options['uiTypeface'], 'Manrope');
      expect(personalFontFactor(p), 1.8);
    });
  }
}
