import 'package:mancagram/motif.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/color_mode.dart';
import 'package:mancagram/effects.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  test(
    'Only colours follow the cover. Stored overrides survive restart',
    () async {
      String saved = '';
      final p = Preferences((json) async {
        saved = json;
      }, {});
      const keep = {
        'rimWidth': 2.0,
        'rimLight': .3,
        'rimTransparency': 42,
        'sentOpacity': .55,
        'receivedRadius': 25,
        'cardGap': 5,
        'surfaceFrost': 60,
        'headerTransparency': 45,
        'orbStrength': 74,
        'size': 19,
      };
      const scopes = {
        'rim': 'rimColor',
        'sent': 'sent',
        'received': 'received',
        'header': 'headTone',
        'cards': 'cardColor',
        'type': 'font',
        'surface': 'surfaceColor',
        'orb': 'orbColor',
      };
      p.options.addAll(keep);
      for (final e in scopes.entries) {
        p.options[e.value] = 0xff123456;
        changeColorMode(p, e.key, {e.value: Colors.white}, false);
        expect(p.options[e.value], isNull);
      }
      final first = specialSkins.firstWhere((s) => s.full && !s.local);
      final second = specialSkins.firstWhere(
        (s) => s.full && !s.local && s.border != first.border,
      );
      for (final s in [first, second]) {
        p.selectSkin(s);
        expect(trimOf(p).color, Motif.of(s, true)!.accent);
      }
      await p.pending;
      final restored = Preferences((_) async {}, jsonDecode(saved));
      for (final e in scopes.entries) {
        changeColorMode(restored, e.key, {e.value: Colors.red}, true);
      }
      restored.selectSkin(first);
      for (final k in scopes.values) {
        expect(restored.options[k], 0xff123456);
      }
      for (final e in keep.entries) {
        expect(restored.options[e.key], e.value);
      }
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Switch and restore both bubble directions independently on $platform',
      (t) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final p = Preferences((_) async {}, {});
        p.options.addAll({
          'sent': 0xff123456,
          'received': 0xffabcdef,
          'sentFont': 0xff010203,
          'sentRadius': 23.0,
          'receivedOpacity': .54,
        });
        await t.pumpWidget(
          MaterialApp(theme: p.theme(Brightness.dark), home: BubbleSettings(p)),
        );
        for (final key in ['sent', 'received']) {
          final before = Map.of(p.options);
          final automatic = find.text('Dem Design anpassen');
          expect(automatic, findsOneWidget);
          await t.tap(automatic);
          await t.pumpAndSettle();
          expect(p.options[key], isNull);
          expect(p.options['sentRadius'], 23.0);
          expect(p.options['receivedOpacity'], .54);
          expect(p.options[key == 'sent' ? 'received' : 'sent'], isNotNull);
          await t.tap(find.text('Individuell einstellen'));
          await t.pumpAndSettle();
          expect(p.options, before);
          await t.tap(find.text('Empfangen'));
          await t.pumpAndSettle();
        }
      },
    );
    testWidgets('Colour choice in effect editors on $platform', (t) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final p = Preferences((_) async {}, {});
      for (final part in EffectPart.values.where((v) => v != EffectPart.mode)) {
        await t.pumpWidget(
          MaterialApp(
            home: Effects(p, key: ValueKey(part), part: part),
          ),
        );
        await t.pumpAndSettle();
        for (final name in ['Individuell einstellen', 'Dem Design anpassen']) {
          final choice = part == EffectPart.waves
              ? find.text(name)
              : find.descendant(
                  of: find.byKey(ValueKey('color-mode-${part.name}')),
                  matching: find.text(name),
                );
          await t.scrollUntilVisible(
            choice,
            95,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
          await t.ensureVisible(choice);
          await t.pumpAndSettle();
          await t.tap(choice);
          await t.pumpAndSettle();
          expect(
            t
                .widget<ChoiceChip>(
                  find.ancestor(of: choice, matching: find.byType(ChoiceChip)),
                )
                .selected,
            true,
            reason: part.name,
          );
        }
        expect(t.takeException(), isNull);
      }
    });
  }
}
