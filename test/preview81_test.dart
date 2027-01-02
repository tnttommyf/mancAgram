import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/effects.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/material_settings.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/preview_draft.dart';
import 'package:mancagram/skins.dart';

void main() {
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Real surface previews across 24 styles with cover, discard $os',
      (t) async {
        t.view.physicalSize = const Size(360, 780);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        expect(AppStyle.choices, hasLength(24));
        final covers = specialSkins.where((s) => s.art != null).toList();
        for (final style in AppStyle.choices) {
          final p = Preferences((_) async {}, {});
          style.apply(p);
          p.set('skin', covers[style.index % covers.length].key);
          p.set('surfaceGloss', 0);
          await p.pending;
          final before = jsonEncode(p.options);
          await t.pumpWidget(
            MaterialApp(
              key: ValueKey(style),
              theme: p.theme(Brightness.dark).copyWith(platform: os),
              home: Effects(p, part: EffectPart.surface),
            ),
          );
          await t.pump();
          final chip = find.text('Hochglanz');
          await t.ensureVisible(chip);
          await t.pump();
          await t.tap(chip);
          await t.pump();
          final scope = t.widget<PreviewScope>(find.byType(PreviewScope).first);
          expect(scope.draft.options['surfaceGloss'], 100);
          final material = t.widget<MenuScope>(find.byType(MenuScope).first);
          expect(material.account, same(scope.draft));
          expect(material.style, style);
          expect(scope.draft.skin.key, p.skin.key);
          await t.pumpWidget(const SizedBox.shrink());
          expect(jsonEncode(p.options), before);
          expect(t.takeException(), isNull);
        }
      },
    );
    testWidgets('Full cover selection dialog updates the preview only $os', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 620);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = Preferences((_) async {}, {});
      final before = jsonEncode(p.options);
      final skin = specialSkins.firstWhere((s) => s.art != null);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: os),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  chooseCoverParts(c, source: p, skinKey: skin.key),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      expect(
        t.widget<MaterialSample>(find.byType(MaterialSample)).p.skin.key,
        skin.key,
      );
      await t.ensureVisible(find.text('Individuell übernehmen'));
      await t.tap(find.text('Individuell übernehmen'));
      await t.pumpAndSettle();
      for (final label in coverParts.values) {
        final tile = find.text(label);
        await Scrollable.ensureVisible(t.element(tile), alignment: .5);
        await t.pumpAndSettle();
        await t.tap(tile);
        await t.pumpAndSettle();
        expect(find.byType(Bubble), findsNWidgets(2));
        expect(t.takeException(), isNull);
      }
      await t.tap(find.text('Abbrechen'));
      await t.pumpAndSettle();
      expect(jsonEncode(p.options), before);
    });
  }
}
