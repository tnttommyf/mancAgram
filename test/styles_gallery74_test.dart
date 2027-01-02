import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_style.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/personal_design.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/preview_identity.dart';
import 'package:mancagram/profile_crop.dart';
import 'package:mancagram/profile_glass.dart';
import 'package:mancagram/profile_style.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/stories.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('Menu choice survives account preference storage independently of cover and palette', () async {
    String saved = '';
    final p = Preferences((json) async {
      saved = json;
    }, {});
    expect(AppStyle.selected(p), AppStyle.luxury);
    expect(AppStyle.choices.length, 24);
    expect(AppStyle.values.length, 45);
    for (final style in AppStyle.values) {
      style.apply(p);
      p.set('accent', 0xff449955);
      p.set('skin', 'Graphite');
      await p.pending;
      expect(
        AppStyle.selected(Preferences((_) async {}, jsonDecode(saved))),
        style,
      );
    }
    expect(AppStyle.selected(Preferences((_) async {}, {})), AppStyle.luxury);
  });
  test('Personal designs do not enter the public profile', () {
    final s = Session(0)..me = {'id': 88};
    s.preferences.options.addAll({
      'localDesign74': 'design-0-123-personal.jpg',
      'localDesignLibrary74': ['design-0-123-personal.jpg'],
    });
    expect(
      jsonEncode(profileStyle(s.preferences, Brightness.dark)),
      isNot(contains('personal.jpg')),
    );
    expect(PersonalArt(s, const SizedBox()).keyName, isNull);
  });
  test(
    'Story gallery choice keeps audience, period and content protection',
    () async {
      for (final video in [true, false]) {
        for (final save in [true, false]) {
          final a = audience(false, {4, 5});
          final api = Telegram((r) async {
            expect(r['@type'], 'postStory');
            expect(r['protect_content'], isTrue);
            expect(r['privacy_settings'], a);
            expect(r['is_posted_to_chat_page'], save);
            expect(r['active_period'], 86400);
            return {'@type': 'story'};
          });
          await publishTelegramStory(
            api,
            42,
            a,
            'caption',
            'local',
            video: video,
            seconds: video ? 12 : 0,
            saveToProfile: save,
          );
        }
      }
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '$platform $brightness menu panels and compact profile buttons',
        (t) async {
          t.view.physicalSize = const Size(320, 680);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = Session(0)..me = {'id': 41};
          for (final style in AppStyle.values) {
            await t.pumpWidget(
              MaterialApp(
                theme: s.preferences
                    .theme(brightness)
                    .copyWith(platform: platform),
                home: MenuScope(
                  style,
                  Scaffold(
                    body: Column(
                      children: [
                        const MenuPanel(ListTile(title: Text('Designs'))),
                        ProfileSetting('Privatsphäre', Icons.lock, () {}),
                        ActionPair(
                          (
                            label: 'Profil bearbeiten',
                            icon: Icons.edit,
                            tap: () {},
                          ),
                          (
                            label: 'Profilbilder',
                            icon: Icons.photo,
                            tap: () {},
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
            if (style == AppStyle.luxury) {
              expect(find.byType(Glass), findsAtLeastNWidgets(4));
            }
            expect(t.takeException(), isNull, reason: style.title);
          }
        },
      );
    }
    testWidgets('$platform style selector and restricted import', (t) async {
      final s = Session(0)..me = {'id': 99};
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: DesignMenu(s),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(PersonalDesigns), findsNothing);
      expect(find.text('Personal designs'), findsNothing);
      await t.tap(find.text('App style'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Rose Garden 3D'),
        260,
        scrollable: find
            .descendant(
              of: find.byType(AppStylePicker),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      await Scrollable.ensureVisible(
        t.element(find.text('Rose Garden 3D')),
        alignment: .5,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Rose Garden 3D'));
      await t.pumpAndSettle();
      expect(find.byType(StylePreview), findsOneWidget);
      expect(AppStyle.selected(s.preferences), AppStyle.luxury);
      final avatar = find.byType(PreviewAvatar).at(1);
      final row = find.ancestor(of: avatar, matching: find.byType(InkWell)).hitTestable();
      expect(row, findsOneWidget);
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.byType(Bubble), findsNWidgets(2));
      await t.tap(find.byTooltip('Cancel'));
      await t.pumpAndSettle();
      expect(AppStyle.selected(s.preferences), AppStyle.luxury);
      await Scrollable.ensureVisible(
        t.element(find.text('Rose Garden 3D')),
        alignment: .5,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Rose Garden 3D'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Apply'));
      await t.pumpAndSettle();
      expect(AppStyle.selected(s.preferences), AppStyle.roses);
      expect(t.takeException(), isNull);
    });
    testWidgets('$platform profile gallery without archive', (t) async {
      final calls = <Json>[];
      final s = Session(0)..me = {'id': 42};
      s.api = Telegram((r) async {
        calls.add(r);
        return {
          '@type': 'stories',
          'stories': [
            if (r['from_story_id'] == 0)
              {
                'poster_chat_id': r['chat_id'],
                'id': 5,
                'date': 600,
                'content': <String, dynamic>{},
                'is_posted_to_chat_page': false,
              },
            if (r['from_story_id'] == 0)
              {
                'poster_chat_id': r['chat_id'],
                'date': 500,
                'id': 3,
                'content': <String, dynamic>{},
                'can_be_deleted': true,
                'can_toggle_is_posted_to_chat_page': true,
                'is_posted_to_chat_page': true,
              },
          ],
        };
      });
      for (final id in [15, 42]) {
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Scaffold(
              body: ListView(
                children: [StoryGallery(s, id, key: ValueKey(id))],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(calls.last['@type'], 'getChatPostedToChatPageStories');
        expect(calls.last['chat_id'], id);
        expect(find.byType(GridView), findsOneWidget);
        expect(
          t
              .widget<GridView>(find.byType(GridView))
              .childrenDelegate
              .estimatedChildCount,
          1,
        );
        expect(
          find.byIcon(Icons.more_horiz),
          id == 42 ? findsOneWidget : findsNothing,
        );
        expect(find.byIcon(Icons.history), findsNothing);
        if (id == 42) {
          await t.tap(find.byIcon(Icons.more_horiz));
          await t.pumpAndSettle();
          await t.tap(find.text('Delete story'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 450));
          expect(find.text('Permanently delete story?'), findsOneWidget);
          expect(calls.where((r) => r['@type'] == 'deleteStory'), isEmpty);
          await t.tap(find.text('Cancel'));
          await t.pumpAndSettle();
          expect(calls.where((r) => r['@type'] == 'deleteStory'), isEmpty);
          await t.tap(find.byIcon(Icons.more_horiz));
          await t.pumpAndSettle();
          await t.tap(find.text('Remove from gallery'));
          await t.pumpAndSettle();
          final toggle = calls.singleWhere(
            (r) => r['@type'] == 'toggleStoryIsPostedToChatPage',
          );
          expect(toggle['is_posted_to_chat_page'], isFalse);
          expect(toggle['story_id'], 3);
          expect(toggle['story_poster_chat_id'], 42);
          expect(calls.where((r) => r['@type'] == 'deleteStory'), isEmpty);
          expect(
            calls.where((r) => r['@type'] == 'getChatArchivedStories'),
            isEmpty,
          );
        }
      }
      expect(t.takeException(), isNull);
    });
    testWidgets('$platform public and private photo gesture and bold hint', (
      t,
    ) async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
      final image = recorder.endRecording().toImageSync(320, 240);
      addTearDown(image.dispose);
      for (final public in [true, false]) {
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: PortraitCrop(image, public),
          ),
        );
        await t.pump();
        final hint = t.widget<Text>(
          find.descendant(
            of: find.byType(CropHint),
            matching: find.byType(Text),
          ),
        );
        expect(hint.style?.fontWeight, FontWeight.bold);
        final center = t.getCenter(find.byType(ClipOval));
        final left = await t.startGesture(center - const Offset(24, 0));
        final right = await t.startGesture(center + const Offset(24, 0));
        await left.moveBy(const Offset(-64, 0));
        await right.moveBy(const Offset(64, 0));
        await t.pump();
        await left.up();
        await right.up();
        await t.drag(find.byType(ClipOval), const Offset(25, 60));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    });
  }
}
