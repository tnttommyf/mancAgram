
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/cover_motion.dart' show CoverMotion;
import 'package:mancagram/finish.dart' show ClassicScope;
import 'package:mancagram/profile_glass.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/designs.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/public_look.dart';
import 'package:mancagram/public21.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/catalog.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('Public motion is isolated and opt-in $platform', (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      final p = s.preferences;
      p.options['skin'] = 'Sunflower';
      final look = profileStyle(p, Brightness.dark);
      expect(look.containsKey('profileMotion'), isFalse);
      for (final enabled in [null, true, false, true, null]) {
        final style = {...look, 'profileMotion': ?enabled};
        await t.pumpWidget(MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: styledProfile(style, const ProfileBackdrop(SizedBox.expand())),
        ));
        await t.pump(const Duration(milliseconds: 50));
        expect(find.byType(CoverMotion), enabled == true ? findsOneWidget : findsNothing);
        expect(p.options.containsKey('coverMotion'), isFalse);
        expect(style.containsKey('coverMotion'), isFalse);
      }
    });

    testWidgets('Public artwork remains visible in classic mode $platform', (t) async {
      final s = TestSession()
        ..me = {'id': 72}
        ..state = 'Ready';
      addTearDown(s.events.close);
      final p = s.preferences;
      p.options['skin'] = 'Sunflower';
      final look = profileStyle(p, Brightness.dark);
      p.options.addAll({
        'skin': 'Galaxy Moon',
        'publicLook39': look,
        'classic46': true,
      });
      await t.pumpWidget(MaterialApp(
        theme: p.theme(Brightness.dark).copyWith(platform: platform),
        builder: (_, child) => ClassicScope(p.classic, child!),
        home: Scaffold(body: PublicLookLink(s)),
      ));
      await t.tap(find.byType(PublicLookLink));
      await t.pumpAndSettle();
      final preview = t.element(find.byType(ProfileBackdrop));
      expect(ProfileStyle.of(preview)!.skin.key, 'Sunflower');
      expect(ClassicScope.of(preview), false);
      expect(p.classic, true);
      expect(p.options['skin'], 'Galaxy Moon');
      expect(p.options['publicLook39'], look);
      expect(t.takeException(), isNull);
    });
    for (final direct in [true, false]) {
      testWidgets(
        'Non-owner sees public design only in own profile (profile: $direct, $platform)',
        (t) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          t.view.physicalSize = const Size(375, 780);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = TestSession()
            ..me = {'id': 72, 'first_name': 'Testkonto'}
            ..state = 'Ready';
          addTearDown(s.events.close);
          s.preferences.options['hasLocalBanner'] = false;
          s.api = Telegram(
            (r) async => switch (r['@type']) {
              'getUser' => s.me!,
              'getUserFullInfo' => {
                'bio': {'text': 'Test', 'entities': []},
              },
              'getUserProfilePhotos' => {'photos': []},
              _ => {},
            },
          );
          expect(dashboardAllowed(s), false);
          await t.pumpWidget(
            MaterialApp(
              locale: const Locale('de'),
              supportedLocales: const [Locale('de')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: s.preferences.theme(Brightness.dark),
              home: direct ? Profile(s, 72) : DesignMenu(s),
            ),
          );
          await t.pumpAndSettle();
          expect(find.text('Owner Dashboard'), findsNothing);
          final link = find.byType(PublicLookLink);
          if (!direct) {
            expect(link, findsNothing);
            expect(find.text('Öffentliches Profildesign'), findsNothing);
            return;
          }
          final menu = find.text('Öffentliches Profil');
          await Scrollable.ensureVisible(t.element(menu), alignment: .5);
          await t.pumpAndSettle();
          await t.tap(menu);
          await t.pumpAndSettle();
          expect(find.text('Öffentlicher App-Stil'), findsOneWidget);
          expect(link, findsOneWidget);
          await t.pumpAndSettle();
          await t.tap(find.text('Öffentliches Design'));
          await t.pumpAndSettle();
          expect(find.byType(PublicGroups), findsNothing);
          expect(find.text('Testkonto'), findsOneWidget);
          expect(find.text('Akzentfarbe'), findsOneWidget);
          final skin = catalog.available.firstWhere((v) => v.art == 'f42');
          final name = catalog.label(skin);
          final tile = find.text(name);
          await t.scrollUntilVisible(
            tile,
            120,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
          final row = find
              .ancestor(of: tile, matching: find.byType(GalleryTile))
              .first;
          final thumbnail = find.descendant(
            of: row,
            matching: find.byType(SceneArt),
          );
          expect(t.widget<SceneArt>(thumbnail).skin.key, skin.key);
          expect(
            find.descendant(of: row, matching: find.byType(Image)),
            findsWidgets,
          );
          await t.tap(tile);
          await t.pumpAndSettle();
          expect(find.text('Design übernehmen?'), findsOneWidget);
          expect(find.text('Speichern'), findsNothing);
          await t.tap(find.text('Nein'));
          await t.pumpAndSettle();
          expect(s.preferences.options['publicLook39'], isNull);
          await t.tap(tile);
          await t.pumpAndSettle();
          await t.tap(find.text('Ja'));
          await t.pumpAndSettle();
          expect(find.text('Passende Animationen übernehmen?'), findsOneWidget);
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
          expect(s.preferences.options['publicLook39'], isNull);
          expect(find.text('Profilgestaltung verbinden'), findsNothing);
          await t.tap(tile);
          await t.pumpAndSettle();
          await t.tap(find.text('Ja'));
          await t.pumpAndSettle();
          await t.tap(find.text('Nein, ohne Animationen übernehmen'));
          await t.pumpAndSettle();
          expect(t.widget<GalleryTile>(row).selected, true);
          final preview = ProfileStyle.of(
            t.element(find.byType(ProfileBackdrop)),
          )!;
          expect(preview.skin.key, skin.key);
          expect(preview.skin.art, skin.art);
          expect(
            find.descendant(
              of: find.byType(ProfileBackdrop),
              matching: find.byType(Image),
            ),
            findsWidgets,
          );
          expect(find.text('Profilgestaltung verbinden'), findsOneWidget);
          expect(find.byType(PublicGroups), findsNothing);
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
