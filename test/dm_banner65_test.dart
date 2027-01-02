import 'package:mancagram/glass.dart';
import 'settings_scroll.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/dm_banner.dart';
import 'package:mancagram/hsv.dart';
import 'package:mancagram/pinned_cards.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/session.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final brightness in Brightness.values) {
      testWidgets('DM banner $platform $brightness', (t) async {
        t.view.physicalSize = const Size(320, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = Session(0)..me = {'id': 1};
        String stored = '';
        final prefs = s.preferences = Preferences(
          (json) async {
            stored = json;
          },
          {
            'options': <String, dynamic>{
              'skin': 'Graphite',
              'accent': 0xff335599,
            },
          },
        );
        await t.pumpWidget(
          MaterialApp(
            theme: prefs.theme(brightness).copyWith(platform: platform),
            home: DesignMenu(s),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('DM-Banner'), findsNothing);
        await t.tap(find.text('Appearance & effects'));
        await t.pumpAndSettle();
        final entry = find.text('DM-Banner');
        await t.ensureVisible(entry);
        await t.pumpAndSettle();
        await t.tap(entry);
        await t.pumpAndSettle();
        expect(find.byType(DmBannerSettings), findsOneWidget);
        expect(dmBannerColor(prefs), const Color(0xffff0000));
        expect(stored, isEmpty);
        Future<void> tapChoice(int i) async {
          final chip = find.byType(ChoiceChip).at(i);
          await Scrollable.ensureVisible(t.element(chip), alignment: .5);
          await t.pumpAndSettle();
          await t.tap(chip);
          await t.pump();
          final color = (t.widget<ChoiceChip>(chip).avatar! as CircleAvatar)
              .backgroundColor!;
          expect(dmBannerColor(prefs), const Color(0xffff0000));
          expect(stored,isEmpty);
          await t.pump(const Duration(milliseconds: 450));
          final surfaces = t
              .widgetList<DecoratedBox>(find.byType(DecoratedBox))
              .map((e) => e.decoration)
              .whereType<BoxDecoration>();
          expect(
            surfaces.any((d) => d.border?.top.color.withAlpha(255) == color),
            isTrue,
          );
          expect(
            surfaces.any(
              (d) =>
                  d.boxShadow?.any(
                    (shadow) => shadow.color.withAlpha(255) == color,
                  ) ==
                  true,
            ),
            isTrue,
          );
        }

        expect(find.byType(ChoiceChip), findsNWidgets(12));
        await tapChoice(1);
        await tapChoice(9);
        final spectrum = find.byType(Spectrum);
        final field = find.descendant(of: spectrum, matching: find.byType(GestureDetector)).first;
        await Scrollable.ensureVisible(t.element(field), alignment: .5);
        await t.pumpAndSettle();
        await t.tapAt(t.getTopLeft(spectrum) + const Offset(91, 28));
        await t.pumpAndSettle();
        final chosen = dmBannerColor(t.widget<Glass>(find.byWidgetPredicate((w)=>w is Glass && w.chatCard!=null).last).chatCard!);
        expect(stored,isEmpty);
        final save=find.byKey(const ValueKey('confirmPreview'));
        await revealAction(t,save);
        await t.tap(save);
        await t.pumpAndSettle();
        expect(dmBannerColor(prefs),chosen);
        expect(chosen, isNot(const Color(0xffff00c8)));
        expect(
          prefs.options.keys,
          unorderedEquals(['skin', 'accent', 'dmBannerColor']),
        );
        expect(find.byType(DmBannerSettings), findsNothing);
        prefs.set('skin', 'Broken Glass');
        await prefs.pending;
        final restored = Preferences((_) async {}, jsonDecode(stored));
        expect(dmBannerColor(restored), chosen);
        expect(dmBannerColor(Session(1).preferences), const Color(0xffff0000));
        expect(t.takeException(), isNull);
      });
    }
  }
}
