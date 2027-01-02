import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/typefaces.dart';

import 'room_test.dart' show TestSession;

void main() {
  testWidgets('30 distinct, packaged fonts with OFL notices', (t) async {
    expect(typefaces.length, 30);
    for (final dir in typefaces.values) {
      expect(
        (await rootBundle.load('assets/type/$dir/regular.ttf')).lengthInBytes,
        greaterThan(10000),
      );
      expect(
        await rootBundle.loadString('assets/type/$dir/OFL.txt'),
        contains('SIL OPEN FONT LICENSE'),
      );
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Personal font preview, save, theme change and reset on $platform',
      (t) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        String saved = '';
        final s = TestSession()
          ..me = {'id': 1}
          ..preferences = Preferences((json) async {
            saved = json;
          }, {});
        addTearDown(s.events.close);
        final p = s.preferences;
        p.options.addAll({'cardTextScale': 120, 'bubbleTextScale': 130});
        await t.pumpWidget(
          ListenableBuilder(
            listenable: p,
            builder: (_, _) => MaterialApp(
              theme: appThemes(p).dark.copyWith(platform: platform),
              home: DesignMenu(s),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Font family'));
        await t.pumpAndSettle();
        expect(find.text('Outfit'), findsNothing);
        await Scrollable.ensureVisible(t.element(find.text('Roboto')),alignment:.5);
        await t.pumpAndSettle();
        await t.tap(find.text('Roboto'));
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Outfit'));
        await t.pumpAndSettle();
        await t.tap(find.text('Outfit'));
        await t.pumpAndSettle();
        expect(p.options['uiTypeface'], isNull);
        for (final item in ['Hello 👋', 'See you!', 'Settings', 'Profile']) {
          expect(
            DefaultTextStyle.of(t.element(find.text(item))).style.fontFamily,
            'Outfit',
          );
        }
        Future<void> tapControl(String title)async{
          final scroll=find.descendant(of:find.byKey(const ValueKey('typeface-controls')),matching:find.byType(Scrollable)).first;
          await t.scrollUntilVisible(find.text(title),100,scrollable:scroll);
          await t.pumpAndSettle();
          await t.tap(find.text(title));
        }
        await tapControl('Save');
        await t.pumpAndSettle();
        expect(
          Preferences((_) async {}, jsonDecode(saved)).options['uiTypeface'],
          'Outfit',
        );
        p.selectSkin(specialSkins.first);
        await t.pumpAndSettle();
        expect(appThemes(p).light.textTheme.bodyMedium!.fontFamily, 'Outfit');
        expect(
          profileStyle(p, Brightness.dark).containsKey('uiTypeface'),
          isFalse,
        );
        await t.tap(find.text('Font family'));
        await t.pumpAndSettle();
        await tapControl('Restore defaults');
        await t.pumpAndSettle();
        await tapControl('Save');
        await t.pumpAndSettle();
        expect(appThemes(p).dark.textTheme.bodyMedium!.fontFamily, 'Roboto');
        expect(p.options['cardTextScale'], 120);
        expect(p.options['bubbleTextScale'], 130);
      },
    );
  }
}
