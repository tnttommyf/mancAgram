import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/composer.dart' show Picker;
import 'package:mancagram/concealed_photo.dart';
import 'package:mancagram/cover_motion.dart';
import 'package:mancagram/gallery.dart' show Portraits;
import 'package:mancagram/images.dart' show ChatPhotoView;
import 'package:mancagram/layers.dart' show SchemeEditor;
import 'package:mancagram/papers.dart';
import 'package:mancagram/power_mode.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/requests.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/standard_banner.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart' show MediaPart;

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    Widget app(Widget child) => MaterialApp(
      theme: ThemeData(platform: platform),
      home: Scaffold(body: child),
    );
    testWidgets(
      '$platform concealed spoiler requires tap before file access, then opens',
      (t) async {
        int files = 0, opens = 0;
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final api = Telegram((r) async {
          files++;
          return {
            'local': {
              'path': 'assets/world.png',
              'is_downloading_completed': true,
            },
          };
        });
        Widget photo(int id) => app(
          Center(
            child: ChatPhotoView(
              {
                'has_spoiler': true,
                'photo': {
                  'sizes': [
                    {
                      'width': 800,
                      'height': 600,
                      'photo': {'id': id},
                    },
                  ],
                },
              },
              api,
              open: () => opens++,
            ),
          ),
        );
        await t.pumpWidget(photo(10));
        expect(files, 0);
        final size = t.getSize(find.byType(ConcealedPhoto));
        expect(size.width / size.height, closeTo(4 / 3, .001));
        await t.tap(find.byType(ConcealedPhoto));
        await t.pump();
        await t.pump();
        expect(files, 1);
        expect(opens, 0);
        final image = find.byType(RawImage);
        for (
          int i = 0;
          i < 80 &&
              (image.evaluate().isEmpty ||
                  t.widget<RawImage>(image.first).image == null);
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await t.pump(const Duration(milliseconds: 10));
        }
        expect(t.getSize(image.first).height, closeTo(size.height, 1));
        await t.tap(image.first);
        expect(opens, 1);
        t.view.physicalSize = const Size(800, 600);
        await t.pumpWidget(photo(11));
        final landscape = t.getSize(find.byType(ConcealedPhoto));
        expect(landscape.aspectRatio, closeTo(4 / 3, .001));
        expect(find.byType(ConcealedPhoto), findsOneWidget);
        expect(files, 1);
      },
    );
    testWidgets('$platform GIF opens the zoom gallery', (t) async {
      final s = TestSession()
        ..api = Telegram(
          (r) async => {
            'local': {
              'path': 'assets/world.png',
              'is_downloading_completed': true,
            },
          },
        );
      addTearDown(s.events.close);
      await t.pumpWidget(
        app(
          Center(
            child: MediaPart(
              s,
              {
                '@type': 'messageAnimation',
                'animation': {
                  'width': 300,
                  'height': 140,
                  'mime_type': 'image/gif',
                  'animation': {'id': 1},
                },
              },
              message: {'chat_id': 2},
            ),
          ),
        ),
      );
      await t.tap(find.byType(MediaPart));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(Portraits), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
    });
    testWidgets('$platform requests keep close left and refresh right', (
      t,
    ) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..api = Telegram(
          (r) async => {
            'status': {'@type': 'chatMemberStatusCreator'},
            'requests': [],
            'total_count': 0,
          },
        );
      addTearDown(s.events.close);
      await t.pumpWidget(app(Requests(s, -3, '')));
      await t.pumpAndSettle();
      expect(
        t.getCenter(find.byIcon(Icons.close)).dx,
        lessThan(t.getCenter(find.byIcon(Icons.refresh)).dx),
      );
    });
    testWidgets(
      '$platform standard wordmark and background effect persistence',
      (t) async {
        String stored = '';
        final s = TestSession();
        addTearDown(s.events.close);
        final p = s.preferences = Preferences(
          (json) async {
            stored = json;
          },
          {
            'options': <String, dynamic>{
              'skin': 'Graphite',
              'coverMotion': <String, dynamic>{
                'auto': false,
                'ids': [1],
                'enabled': true,
              },
            },
          },
        );
        await t.pumpWidget(app(SchemeEditor(p, appSession: s, direct: true)));
        expect(find.byType(StandardBanner), findsOneWidget);
        await t.tap(find.byType(SwitchListTile).first);
        await t.pump();
        expect(find.byType(StandardBanner), findsNothing);
        expect(stored,isEmpty);
        final confirm = find.text('Speichern');
        await Scrollable.ensureVisible(t.element(confirm),alignment:.5);
        await t.ensureVisible(confirm);
        // The pinned preview keeps the active background effect running.
        await t.pump(const Duration(milliseconds:400));
        expect(confirm.hitTestable(),findsOneWidget);
        await t.tap(confirm);
        await t.pump();
        await p.pending;
        expect(jsonDecode(stored)['options']['standardWordmark'], false);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpWidget(app(MotionSettings(p)));
        await t.tap(find.text('Animationen aktivieren'));
        await t.pump();
        expect(motionEnabled(p.options), true);
        expect(find.byType(CoverMotion),findsNothing);
        expect(p.options['coverMotion']['ids'], [1]);
        await t.tap(find.text('Animationen aktivieren'));
        await t.pump();
        final save=find.text('Speichern');
        await t.scrollUntilVisible(save,180,scrollable:find.descendant(of:find.byType(ListView).last,matching:find.byType(Scrollable)).first);
        await Scrollable.ensureVisible(t.element(save),alignment:.5);
        await t.pump(const Duration(milliseconds:400));
        await t.tap(save);
        await t.pump();
        await p.pending;
        expect(jsonDecode(stored)['options']['coverMotion']['enabled'], true);
        for (final skin in [
          p.skin,
          specialSkins.firstWhere((v) => v.art != null),
        ]) {
          for (final saving in [false, true]) {
            await t.pumpWidget(
              app(
                Energy(
                  saving,
                  child: BackdropScene(p, skin, area: PaperArea.list),
                ),
              ),
            );
            expect(
              find.byType(CoverMotion),
              saving ? findsNothing : findsOneWidget,
            );
          }
        }
      },
    );
    testWidgets('$platform three full-width GIFs without gaps', (t) async {
      final s = TestSession()
        ..api = Telegram(
          (r) async => {
            'animations': <Json>[
              for (int i = 1; i <= 6; i++)
                {
                  'width': 300,
                  'height': 100,
                  'animation': {
                    'id': i,
                    'remote': {'id': 'gif-$i'},
                  },
                },
            ],
          },
        );
      addTearDown(s.events.close);
      s.preferences.options['lastMediaTab'] = 0;
      addTearDown(t.view.reset);
      t.view.devicePixelRatio = 1;
      for (final width in [320.0, 390.0, 540.0]) {
        t.view.physicalSize = Size(width, 550);
        await t.pumpWidget(
          app(
            Energy(
              true,
              child: Picker(
                s,
                4,
                true,
                (_) {},
                (_) {},
                () {},
                false,
                search: (_) {},
                key: ValueKey(width),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        Rect cell(int i) =>
            t.getRect(find.byKey(ValueKey('media-$i-${i - 1}')));
        expect(cell(1).left, 0);
        expect(cell(1).right, closeTo(cell(2).left, .001));
        expect(cell(2).right, closeTo(cell(3).left, .001));
        expect(cell(3).right, closeTo(width, .001));
        expect(cell(1).bottom, cell(4).top);
      }
    });
    testWidgets('$platform restore media tabs across rooms and restart', (
      t,
    ) async {
      String stored = '';
      final s = TestSession()
        ..api = Telegram(
          (r) async => {
            'sets': <Json>[],
            'animations': <Json>[],
            'stickers': <Json>[],
          },
        );
      addTearDown(s.events.close);
      s.preferences = Preferences((v) async {
        stored = v;
      }, {});
      Widget picker(int id) => app(
        Picker(
          s,
          id,
          true,
          (_) {},
          (_) {},
          () {},
          false,
          search: (_) {},
          key: ValueKey(id),
        ),
      );
      await t.pumpWidget(picker(4));
      await t.pumpAndSettle();
      for (final label in ['GIFs', 'Stickers', 'Emoji']) {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
        await s.preferences.pending;
        await t.pumpWidget(const SizedBox());
        s.preferences = Preferences((v) async {
          stored = v;
        }, jsonDecode(stored));
        await t.pumpWidget(picker(-8));
        await t.pumpAndSettle();
        expect(
          t.widget<Text>(find.text(label).last).style?.fontWeight,
          FontWeight.bold,
        );
      }
    });
  }
}
