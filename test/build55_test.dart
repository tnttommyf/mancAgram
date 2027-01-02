import 'settings_scroll.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Header font sizes independently preview and persist $platform',
      (t) async {
        t.view.physicalSize = const Size(420, 1250);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        String data = '';
        final s = TestSession()
          ..me = {'id': 1, 'first_name': 'Toni'}
          ..api = Telegram((r) async => {})
          ..preferences = Preferences((json) async {
            data = json;
          }, {});
        addTearDown(s.events.close);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Builder(
              builder: (c) => TextButton(
                onPressed: () => designEdit(c, s, (d) => HeadPicker(d)),
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await t.tap(find.text('Open'));
        await t.pumpAndSettle();
        double? size(String text) =>
            t.widget<Text>(find.text(text).first).style?.fontSize;
        expect(size('Online'), 11);
        for (final v in {
          'headerNameSize': 18.0,
          'headerStatusSize': 13.0,
        }.entries) {
          t.widget<Slider>(find.byKey(ValueKey(v.key))).onChanged!(v.value);
          await t.pumpAndSettle();
          expect(size('Toni'), 18);
          expect(size('Online'), v.key == 'headerNameSize' ? 11 : 13);
        }
        await t.drag(find.byType(ListView).last, const Offset(0,-900));
        await t.pumpAndSettle();
        final save = find.text('Save');
        await t.ensureVisible(save.last);
        await t.tap(save.last);
        await t.pumpAndSettle();
        await s.preferences.pending;
        final restored = Preferences((_) async {}, jsonDecode(data));
        expect(restored.options['headerNameSize'], 18);
        expect(restored.options['headerStatusSize'], 13);
      },
    );
    testWidgets('Voice preference scoped to account $platform', (t) async {
      String data = '';
      final p = Preferences((json) async {
        data = json;
      }, {});
      Future<void> render(Preferences prefs) => t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: DensitySettings(prefs),
        ),
      );
      await render(p);
      final toggle = find.byType(SwitchListTile);
      expect(t.widget<SwitchListTile>(toggle).value, true);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(p.options['showVoiceButton'],isNot(false));
      expect(find.byIcon(Icons.mic),findsNothing);
      final save=find.byKey(const ValueKey('confirmPreview'));
      await revealAction(t,save);
      await t.tap(save);
      await t.pumpAndSettle();
      await p.pending;
      await render(Preferences((_) async {}, jsonDecode(data)));
      expect(t.widget<SwitchListTile>(toggle).value, false);
      await render(Preferences((_) async {}, {}));
      expect(t.widget<SwitchListTile>(toggle).value, true);
    });
  }
}
