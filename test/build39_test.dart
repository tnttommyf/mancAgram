import 'package:mancagram/glass.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/chat_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/composer.dart' show previousCharacter;
import 'package:mancagram/profile_crest.dart';
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/timeline.dart' show summary;
import 'package:mancagram/skins.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform header opacity only changes the fill', (t) async {
      final p = Preferences((_) async {}, {});
      expect(headerAlpha(p), isNull);
      for (final mode in ['Clean', 'Compact', 'Luxury 3D']) {
        for (final transparency in [0, 50, 100]) {
          p.options.addAll({
            'header': mode,
            'headerTransparency': transparency,
          });
          final theme = ThemeData(
            platform: platform,
            extensions: [SurfaceValues.of(p)],
          );
          await t.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Glass(const Text('Lesbar'), headerAlpha: headerAlpha(p)),
              ),
            ),
          );
          await t.pumpAndSettle();
          final fill = find.descendant(
            of: find.byType(Glass),
            matching: find.byType(Opacity),
          );
          expect(t.widget<Opacity>(fill).opacity, 1 - transparency / 100);
          expect(
            find.descendant(of: fill, matching: find.text('Lesbar')),
            findsNothing,
          );
          expect(find.text('Lesbar'), findsOneWidget);
          expect(t.takeException(), isNull);
        }
      }
    });
    testWidgets('$platform sizes center cards and keep gaps separate', (
      t,
    ) async {
      final p = Preferences((_) async {}, {});
      for (final header in [true, false]) {
        final key = header ? 'header' : 'card';
        for (final v in [header ? 80 : 75, 100, 125]) {
          p.options.addAll({
            '${key}Width': header ? 75 : 80,
            '${key}Height': v,
            'cardGap': 12,
          });
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 360,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ChatDimensions(
                          p,
                          header: header,
                          child: SizedBox(
                            key: const ValueKey('surface'),
                            height: header ? 46 : 70,
                            child: const Row(
                              children: [
                                Icon(Icons.person),
                                Expanded(
                                  child: Text(
                                    'Sehr langer Profilname für den Kompakttest',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text('99+'),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          final finder = find.byKey(const ValueKey('surface'));
          expect(t.getCenter(finder).dx, closeTo(400, .01));
          expect(
            (t.getTopRight(finder) - t.getTopLeft(finder)).dx,
            closeTo(header ? 270 : 288, .01),
          );
          expect(
            (t.getBottomLeft(finder) - t.getTopLeft(finder)).dy,
            closeTo((header ? 46 : 70) * v / 100, .1),
          );
          expect(t.takeException(), isNull);
        }
      }
    });
  }

  test('Backspace preserves complete Unicode clusters next to cursor', () {
    for (final glyph in [
      '👨‍👩‍👧‍👦',
      '👍🏽',
      '🇩🇪',
      '🥸',
      'e\u0301',
      '❤️',
    ]) {
      final value = TextEditingValue(
        text: 'A${glyph}B',
        selection: TextSelection.collapsed(offset: 1 + glyph.length),
      );
      final r = previousCharacter(value);
      expect(value.text.replaceRange(r.start, r.end, ''), 'AB');
    }
    expect(previousCharacter(const TextEditingValue()).isValid, false);
    expect(
      previousCharacter(
        const TextEditingValue(
          text: 'abc',
          selection: TextSelection(baseOffset: 1, extentOffset: 2),
        ),
      ),
      const TextRange(start: 1, end: 2),
    );
  });
  test('Dice display reads the actual TDLib result', () {
    for (final e in ['🎲', '🎯', '🏀', '⚽', '🎳', '🎰']) {
      expect(
        summary({
          'content': {'@type': 'messageDice', 'emoji': e, 'value': 3},
        }),
        '$e 3',
      );
    }
  });
  test('Independent public style follows wave updates and keeps private palette private', () {
    final p = Preferences((_) async {}, {});
    final original = profileStyle(p, Brightness.dark);
    p.options['publicLook39'] = original;
    p.options['skin'] = 'Rustic Wood';
    p.options['waveShape'] = 10;
    p.options['waveManual'] = true;
    p.options['waveA'] = 0xffabcdef;
    final saved = profileStyle(p, Brightness.dark);
    expect(saved['skin'], original['skin']);
    expect(saved['waveA'], 0xffabcdef);
    expect(saved['waveShape'], 10);
    expect(p.skin.name, 'Rustic Wood');
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform profile wave selection uses original assets', (
      t,
    ) async {
      for (int i = -1; i <= 10; i++) {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 120,
                child: ProfileWave({'waveShape': i}),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byType(Image), i > 0 ? findsOneWidget : findsNothing);
        expect(t.takeException(), isNull);
      }
    });
  }
}
