import 'settings_scroll.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/skins.dart';

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform seven effect destinations have their own preview and save',
      (t) async {
        t.view.physicalSize = const Size(320, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = Session(0)..me = {'id': 7, 'first_name': 'Test'};
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: DesignMenu(s, sectionId: 2),
          ),
        );
        await t.pumpAndSettle();
        final items = effectLinks(t.element(find.byType(DesignMenu)), s);
        expect(items.map((e) => e.$1), [
          'Umrandungen',
          'Chatkarten',
          'Oberflächen & Buttons',
          'Schrift & Symbole',
          'Chat-Kopfzeile',
          'Sprechblasen & 3D-Effekte',
          'Profilwellen',
        ]);
        for (final item in items) {
          final link = find.text(item.$2);
          await t.ensureVisible(link);
          await t.pumpAndSettle();
          await t.tap(link);
          await t.pumpAndSettle();
          await Scrollable.ensureVisible(t.element(find.byType(ListView).last),alignment:.5);
          await t.pumpAndSettle();
          await revealAction(
            t,
            find.textContaining(RegExp(r'^(Save|Speichern)$')),
          );
          expect(
            find.textContaining(RegExp('^(Save|Speichern)\$')),
            findsOneWidget,
            reason: item.$1,
          );
          if (item.$1 == 'Sprechblasen & 3D-Effekte') {
            await Scrollable.ensureVisible(t.element(find.text('Glass Bubble Avatars')),alignment:.5);
            await t.pumpAndSettle();
            await t.tap(find.text('Glass Bubble Avatars'));
            await t.pumpAndSettle();
          }
          expect(t.takeException(), isNull);
          await t.ensureVisible(link.first);
          await t.pumpAndSettle();
          await t.tap(link.first);
          await t.pumpAndSettle();
          expect(find.textContaining(RegExp(r'^(Save|Speichern)$')),findsNothing);
          await t.pumpAndSettle();
        }
      },
    );
    testWidgets(
      '$platform cover pencil opens full Designs and returns to list',
      (t) async {
        final s = Session(0)
          ..state = 'Ready'
          ..me = {'id': 7};
        app.accounts.sessions[0] = s;
        addTearDown(app.accounts.sessions.clear);
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: const app.Home(),
          ),
        );
        await t.pumpAndSettle();
        for (final soft in [false, true]) {
          s.preferences.set('soft', soft);
          await t.pumpAndSettle();
          final key = find.byKey(const ValueKey('cover-designs'));
          final original = t.state(find.byType(app.Home));
          await t.tap(key);
          await t.pumpAndSettle();
          final menu = t.widget<DesignMenu>(find.byType(DesignMenu));
          expect(menu.session, s);
          expect(menu.glassOnly, isFalse);
          expect(find.byType(Appearance), findsNothing);
          expect(find.text('App designs'), findsOneWidget);
          await t.pageBack();
          await t.pumpAndSettle();
          expect(key, findsOneWidget);
          expect(t.state(find.byType(app.Home)), same(original));
        }
      },
    );
  }

  testWidgets(
    'Single Designs route and bilingual search lead to the same controls',
    (t) async {
      final s = Session(0)
        ..state = 'Ready'
        ..me = {'id': 7};
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      t.view.physicalSize = const Size(375, 1700);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.light),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      expect(find.text('Designs'), findsOneWidget);
      expect(find.text('Notifications & Sounds'), findsOneWidget);
      expect(find.text('Group designs'), findsNothing);
      expect(find.text('Chat appearance'), findsNothing);
      Future<void> openRow(String label)async{
        final row=find.text(label).first;
        await t.ensureVisible(row);
        await t.pumpAndSettle();
        await t.tap(row);
      }
      await t.tap(find.text('Designs'));
      await t.pumpAndSettle();
      expect(find.text('Chat appearance'), findsOneWidget);
      await openRow('Chat appearance');
      await t.pumpAndSettle();
      expect(find.text('Show voice message button'), findsOneWidget);
      await openRow('Chat appearance');
      await t.pumpAndSettle();
      expect(find.byType(DesignMenu), findsOneWidget);
      final links = designLinks(t.element(find.byType(DesignMenu)), s);
      for (final title in [
        'App designs',
        'Individual assignments',
        'Background & adjustments',
        'Appearance & effects',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Profile banner'), findsNothing);
      expect(find.text('Animated effects'), findsOneWidget);
      await openRow('Appearance & effects');
      await t.pumpAndSettle();
      expect(find.text('Profile banner'), findsOneWidget);
      expect(find.text('DM-Banner'), findsOneWidget);
      await openRow('Appearance & effects');
      await t.pumpAndSettle();
      await openRow('Background & adjustments');
      await t.pumpAndSettle();
      expect(
        t.widget<PaperPicker>(find.byType(PaperPicker)).area,
        PaperArea.chat,
      );
      expect(find.text('Winter Crystal'), findsNothing);
      expect(find.text('Use current design'), findsOneWidget);
      expect(s.preferences.options['wallpaper'], isNull);
      await openRow('Background & adjustments');
      await t.pumpAndSettle();
      await openRow('Designs');
      await t.pumpAndSettle();
      expect(find.byType(DesignMenu),findsNothing);
      for (final link in links) {
        await t.enterText(find.byType(EditableText), link.$1);
        await t.pumpAndSettle();
        expect(find.text(link.$2), findsWidgets, reason: link.$1);
      }
      await t.enterText(find.byType(EditableText), 'Hintergrund der Chatliste');
      await t.pumpAndSettle();
      await t.tap(find.text('Background & adjustments'));
      await t.pumpAndSettle();
      await t.tap(find.text('Chat list'));
      await t.pumpAndSettle();
      await t.tap(find.text('Use current design'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(s.preferences.options['listArtAuto'], false);
      expect(s.preferences.options['wallpaper'], isNull);
    },
  );
  testWidgets(
    'List and message artwork stay separate across saved themes and account reload',
    (t) async {
      String data = '';
      final s = Session(0)
        ..preferences = Preferences((json) async {
          data = json;
        }, {});
      final p = s.preferences;
      p.options.addAll({
        'skin': 'Manchester Luxury',
        'listArt': 'Silver_Leaves',
        'privateSkin-5': 'Ocean Dreams',
        'groupSkin-7': 'Black Rose',
        'wallpaper': 'Winter_Crystal',
        'wallpaperShade': 33,
        'listArtShade': 8,
        'bubble': 'Classic',
      });
      p.restoreDesign({
        'name': 'Saved',
        'skin': 'Manchester Luxury',
        'listArt': 'Silver_Leaves',
        'wallpaper': 'Soft_Hearts',
      });
      await p.pending;
      s.preferences = Preferences((_) async {}, jsonDecode(data));
      final r = s.preferences;
      expect(r.options['wallpaper'], 'Winter_Crystal');
      expect(r.options['bubble'], 'Classic');
      expect(r.options['listArtShade'], 8);
      expect(r.options['wallpaperShade'], 33);
      for (final id in [5, 7, 9]) {
        final skin = assigned(s, id) ?? r.skin;
        expect(
          skin.name,
          {5: 'Ocean Dreams', 7: 'Black Rose', 9: 'Manchester Luxury'}[id],
        );
        for (final explicit in [true, false]) {
          r.set('wallpaper', explicit ? 'Winter_Crystal' : null);
          await t.pumpWidget(
            MaterialApp(
              home: Row(
                children: [
                  Expanded(child: SceneBackground(r)),
                  Expanded(child: BackdropScene(r, skin, area: PaperArea.chat)),
                ],
              ),
            ),
          );
          await t.pumpAndSettle();
          List<String> assets(PaperArea area) => t
              .widgetList<Image>(
                find.descendant(
                  of: find.byWidgetPredicate(
                    (w) => w is BackdropScene && w.area == area,
                  ),
                  matching: find.byType(Image),
                ),
              )
              .map(
                (i) => i.image is ResizeImage
                    ? (i.image as ResizeImage).imageProvider
                    : i.image,
              )
              .whereType<AssetImage>()
              .map((asset) => asset.assetName)
              .toList();
          expect(assets(PaperArea.list), ['assets/papers/Silver_Leaves.jpg']);
          if (explicit) {
            expect(assets(PaperArea.chat), [
              'assets/papers/Winter_Crystal.jpg',
            ]);
          } else {
            expect(
              t.widget<SceneArt>(find.byType(SceneArt).first).skin.name,
              skin.name,
            );
          }
          expect(find.byType(SceneArt), explicit ? findsNothing : findsWidgets);
        }
      }
    },
  );
}
