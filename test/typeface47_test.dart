import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/typeface_picker.dart';
import 'package:mancagram/typefaces.dart';
import 'package:mancagram/chat_row.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Every face selects, collapses and previews on both cards $platform',
      (t) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()..me = {'id': 1, 'first_name': 'Alex'};
        addTearDown(s.events.close);
        final p = s.preferences;
        p.options.addAll({
          'cardHeight': 75,
          'cardTextScale': 130,
          'bubbleTextScale': 90,
        });
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: TypefacePicker(s),
          ),
        );
        final header = find.byKey(const ValueKey('typeface-choice'));
        expect(
          find.ancestor(of: header, matching: find.byType(Glass)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: header, matching: find.byIcon(Icons.expand_more)),
          findsOneWidget,
        );
        await t.tapAt(t.getCenter(header) + const Offset(43, 0));
        await t.pumpAndSettle();
        expect(
          find.descendant(of: header, matching: find.byIcon(Icons.expand_less)),
          findsOneWidget,
        );
        await t.tap(
          find.descendant(of: header, matching: find.byIcon(Icons.expand_less)),
        );
        await t.pumpAndSettle();
        expect(typefaces, hasLength(30));
        final menu = find.byKey(const ValueKey('typeface-options'));
        for (final e in typefaces.entries) {
          final font = await rootBundle.load(
            'assets/type/${e.value}/regular.ttf',
          );
          expect(font.lengthInBytes, greaterThan(1000));
          await t.tap(find.byKey(const ValueKey('typeface-choice')));
          await t.pumpAndSettle();
          final item = find.byKey(ValueKey('typeface-${e.key}'));
          await t.scrollUntilVisible(
            item,
            225,
            scrollable: find
                .descendant(of: menu, matching: find.byType(Scrollable))
                .first,
          );
          await t.pumpAndSettle();
          expect(
            t
                .widget<Text>(
                  find.descendant(of: item, matching: find.text(e.key)),
                )
                .style
                ?.fontFamily,
            e.key,
          );
          await t.tap(item);
          await t.pumpAndSettle();
          expect(menu, findsNothing);
          expect(find.byType(ChatRow), findsNWidgets(2));
          expect(find.byType(Bubble), findsNWidgets(2));
          for (final el in t.elementList(find.byType(Bubble))) {
            expect(Theme.of(el).textTheme.bodyMedium!.fontFamily, e.key);
          }
        }
        for (final scale in [65.0, 100.0, 180.0]) {
          t
              .widget<Slider>(find.byKey(const ValueKey('personalFontPercent')))
              .onChanged!(scale);
          await t.pumpAndSettle();
          double height(String name) {
            final f = find.text(name);
            expect(t.widget<Text>(f).style!.fontWeight, FontWeight.w700);
            final box = t.renderObject<RenderBox>(f);
            return (box.localToGlobal(box.size.bottomRight(Offset.zero)) -
                    box.localToGlobal(Offset.zero))
                .dy;
          }

          expect(height('Alex'), closeTo(height('Friends'), .01));
          expect(t.takeException(), isNull);
        }
        expect(p.options['uiTypeface'], isNull);
        await t.tap(find.text('Save'));
        await t.pump();
        expect(p.options['uiTypeface'], typefaces.keys.last);
        expect(p.options['cardTextScale'], 130);
        expect(p.options['bubbleTextScale'], 90);
      },
    );
  }
}
