import 'package:mancagram/alerts.dart' show messageDetails;
import 'package:mancagram/composer.dart' show Picker;
import 'package:mancagram/gif_search.dart' show MediaPanel;
import 'package:mancagram/timeline.dart' show Quote;
import 'package:mancagram/motif.dart' show Motif;
import 'package:mancagram/finish.dart' show DisplayScale;
import 'package:mancagram/glass.dart'
    show DualAvatar, Glass, Avatar, Bubble, bubbleColor;
import 'package:mancagram/chat_dimensions.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/layers.dart' show cacheGroupLayers;
import 'package:flutter/services.dart';
import 'package:mancagram/chat_guard.dart';
import 'package:mancagram/gallery.dart';
import 'package:mancagram/hub_topics.dart';
import 'package:mancagram/sports.dart'
    show sportNames, FighterComparison, SportImage;
import 'package:mancagram/hub.dart';
import 'package:mancagram/chat_row.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/telegram.dart';
import 'package:flutter/foundation.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/rotation.dart';
import 'package:mancagram/skins.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Chat banners only in background, push channel remains unchanged', () {
    for (final active in [true, false]) {
      final details = messageDetails(
        {}, category: 'groups', id: -7, slot: 0, foreground: active,
        admin: false, silentMessage: false, soundId: null,
      );
      expect(details.iOS!.presentBanner, !active);
      expect(details.iOS!.presentAlert, !active);
      expect(details.android!.channelId.startsWith('msg-'), !active);
      expect(details.android!.importance.name, active ? 'defaultImportance' : 'high');
    }
  });

  testWidgets('TDLib typing is isolated and clears on send, cancel and timeout', (t) async {
    final s = TestSession()
      ..me = {'id': 1}
      ..state = 'Ready';
    addTearDown(s.events.close);
    void action(int id, [String type = 'chatActionTyping']) => s.update({
      '@type': 'updateChatAction',
      'chat_id': -7,
      'sender_id': user(id),
      'action': {'@type': type},
    });
    action(1);
    action(2);
    action(3);
    expect(s.typingUsers(-7), [2, 3]);
    expect(s.typingUsers(-8), isEmpty);
    action(2, 'chatActionCancel');
    expect(s.typingUsers(-7), [3]);
    s.update({
      '@type': 'updateNewMessage',
      'message': {'chat_id': -7, 'sender_id': user(3)},
    });
    expect(s.typingUsers(-7), isEmpty);
    action(3);
    await t.pump(const Duration(seconds: 4));
    action(3);
    await t.pump(const Duration(seconds: 3));
    expect(s.typingUsers(-7), [3]);
    await t.pump(const Duration(seconds: 4));
    expect(s.typingUsers(-7), isEmpty);
  });

  for (final id in [-7, -1001234567890]) {
    test('Group design survives stale reads and restart $id', () async {
      final s = TestSession();
      addTearDown(s.events.close);
      s.chats[id] = {
        'type': {
          '@type': id == -7 ? 'chatTypeBasicGroup' : 'chatTypeSupergroup',
          'is_channel': false,
        },
      };
      final p = s.preferences;
      final skin = specialSkins.firstWhere((v) => v.art == 'f87');
      p.options.addAll({'wallpaper': 'solid', 'wallpaperAuto': false});
      final Json old = {'revision': 'old', 'layers': <String, dynamic>{}};
      final Json saved = {
        'revision': 'new',
        'layers': <String, dynamic>{
          'special': {
            'locked': false,
            'value': {'key': skin.key},
          },
        },
      };
      cacheGroupLayers(p, id, null, saved);
      expect(cacheGroupLayers(p, id, null, old), same(saved));
      expect(assigned(s, id)?.key, skin.key);
      expect(roomBackdrop(s, id).options['wallpaperAuto'], true);
      expect(p.options['wallpaperAuto'], false);
      expect(roomBackdrop(s, id - 1).options['wallpaperAuto'], false);
      await p.pending;
      final other = TestSession();
      addTearDown(other.events.close);
      other.preferences.options.addAll(jsonDecode(jsonEncode(p.options)));
      expect(assigned(other, id)?.key, skin.key);
      p.options['roomOverrides-$id'] = <String, dynamic>{
        'wallpaper': 'solid',
        'wallpaperAuto': false,
      };
      expect(roomBackdrop(s, id).options['wallpaperAuto'], false);
    });
  }
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Compact media picker keeps tabs and actions $platform', (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      s.api = Telegram((r) async => {
        'sets': <Json>[],
        'animations': <Json>[],
        'stickers': <Json>[],
      });
      var expanded = false;
      String? query;
      for (final brightness in Brightness.values) {
        await t.pumpWidget(MaterialApp(
          theme: s.preferences.theme(brightness).copyWith(platform: platform),
          home: Scaffold(body: SizedBox(
            width: 320,
            height: 190,
            child: Picker(s, 4, true, (_) {}, (_) {}, () => expanded = true,
                false, search: (value) => query = value),
          )),
        ));
        await t.pumpAndSettle();
        expect(find.byType(MediaPanel), findsOneWidget);
        expect(t.getSize(find.widgetWithText(TextButton, 'GIFs')).height,
            lessThanOrEqualTo(40));
        await t.tap(find.text('GIFs'));
        await t.pumpAndSettle();
        expect(find.text('GIF erstellen'), findsOneWidget);
        await t.tap(find.byIcon(Icons.search));
        expect(query, '');
        await t.tap(find.text('Stickers'));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.star_outline), findsOneWidget);
        expect(find.byIcon(Icons.history), findsOneWidget);
        await t.tap(find.text('Emoji'));
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.backspace_outlined), findsOneWidget);
        await t.tap(find.byIcon(Icons.expand_less));
        expect(expanded, isTrue);
        expect(t.takeException(), isNull);
      }
    });
    testWidgets('Chat card inset keeps avatar size and text origin $platform', (
      t,
    ) async {
      final s = TestSession();
      addTearDown(s.events.close);
      final p = s.preferences;
      for (final scale in [65, 100, 130]) {
        for (final group in [false, true]) {
          p.options.addAll({
            'cardAvatar': scale,
            'cardRadius': 100,
            'cardRimWidth': 4,
          });
          final Json chat = {
            'id': group ? -17 : 17,
            'type': group
                ? {'@type': 'chatTypeSupergroup', 'is_channel': false}
                : {'@type': 'chatTypePrivate', 'user_id': 17},
            'title': 'Testchat',
          };
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(
                body: Center(
                  child: ChatDimensions(
                    p,
                    child: Glass(
                      ChatRow(s, chat, Colors.black, false, () {}, null),
                      chatCard: p,
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final rect = t.getRect(find.byType(ChatRow));
          final pic = find.byType(DualAvatar);
          final x = t.getTopLeft(pic).dx - rect.left;
          expect(x, closeTo(10, .1));
          expect(
            t.getTopRight(pic).dx - t.getTopLeft(pic).dx,
            closeTo(46 * scale / 100, .1),
          );
          expect(rect.height, 70);
          expect(
            t.getTopLeft(find.text('Testchat')).dx - rect.left,
            closeTo(19 + 60 * scale / 100, .1),
          );
          expect(t.takeException(), isNull);
        }
      }
    });
    testWidgets('Aligned biographies and image rights $platform', (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 320,
                child: FighterComparison(
                  const ['Tommy Fury', 'Unknown'],
                  const {
                    'Tommy Fury': 'Alter 27\nSiege · 12\nhttps://en.wikipedia.org/wiki/Tommy_Fury',
                    'Unknown': 'W 7 · L 0 · KO 4',
                  },
                  const {
                    'Unknown': {'image': 'https://example.org/blocked.jpg'},
                  },
                  (n) => const Icon(Icons.star),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(SportImage), findsNWidgets(2));
      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(find.text('Source'), findsOneWidget);
      expect(find.textContaining('https://'), findsNothing);
      expect(find.text('–'), findsNWidgets(3));
      expect(t.getCenter(find.text('12')).dy, t.getCenter(find.text('7')).dy);
      expect(t.getCenter(find.text('Wins')).dx, 160);
      expect(t.takeException(), isNull);
    });
    testWidgets('Group protection refresh and media route $platform', (
      t,
    ) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      final Json chat = {'id': -60, 'has_protected_content': false};
      s.chats[-60] = chat;
      const channel = MethodChannel('com.mancagram.app/story-protection');
      final messenger = t.binding.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      var server = true, offline = false;
      s.api = Telegram((r) async {
        expect(r['@type'], 'getChat');
        expect(r['chat_id'], -60);
        if (offline) throw StateError('offline');
        return {'id': -60, 'has_protected_content': server};
      });
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: ChatGuard(s, chat, const Text('chat'), forceNative: true),
        ),
      );
      await t.pumpAndSettle();
      expect(calls, ['enter']);
      expect(s.contentProtected(-60), isTrue);
      Future<void> resume() async {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
      }

      offline = true;
      await resume();
      expect(calls, ['enter']);
      offline = false;
      server = false;
      await resume();
      expect(calls, ['enter', 'leave']);
      expect(s.contentProtected(-60), isFalse);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: Portraits(
            s,
            [
              {
                'sourceChat': -60,
                'chatVideo': {
                  'video': {'id': 7},
                },
              },
            ],
            0,
            false,
            null,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(ChatGuard), findsOneWidget);
      expect(t.widget<ChatGuard>(find.byType(ChatGuard)).chat['id'], -60);
    });
    testWidgets('Direct design from restored standard $platform', (t) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      t.view.physicalSize = const Size(390, 830);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      String saved = '';
      final s = TestSession()
        ..me = {'id': 1}
        ..preferences = Preferences((v) async {
          saved = v;
        }, {});
      addTearDown(s.events.close);
      final p = s.preferences;
      p.options.addAll({
        'skin': 'Galaxy Moon',
        'cardHeight': 103,
        'privateSkin-5': 'Galaxy Moon',
        'rotation': {'mode': 2, 'week': List.filled(7, 'Galaxy Moon')},
      });
      await t.pumpWidget(
        ListenableBuilder(
          listenable: p,
          builder: (c, _) =>
              MaterialApp(theme: p.theme(Brightness.dark), home: DesignMenu(s)),
        ),
      );
      Future<void> tap(String label) async {
        final item=find.text(label).first;
        await Scrollable.ensureVisible(t.element(item),alignment:.5);
        await t.pumpAndSettle();
        await t.tap(item);
        await t.pumpAndSettle();
      }

      await t.pumpAndSettle();
      expect(find.text('Standarddesign'), findsNothing);
      await tap('App designs');
      expect(find.text('Standarddesign'), findsNothing);
      expect(find.text('Set standard designs'), findsOneWidget);
      expect(find.text('Reset to default design'), findsOneWidget);
      await tap('Set standard designs');
      await tap('Standarddesign');
      expect(find.text('Standarddesign wiederherstellen?'), findsOneWidget);
      await tap('Nein');
      expect(p.classic, false);
      await t.pageBack();
      await t.pumpAndSettle();
      for (final special in [true, false]) {
        await tap('Set standard designs');
        await tap('Standarddesign');
        await tap('Ja');
        expect(p.classic, true);
        await tap(special ? 'Special Designs' : 'Set standard designs');
        final tile = find.byWidgetPredicate(
          (w) => w is GalleryTile && w.name == standardSkins.first.name,
        );
        if (!special) {
          await t.scrollUntilVisible(
            tile,
            230,
            scrollable: find.byType(Scrollable).first,
          );
          await t.pumpAndSettle();
        }
        final selected = special
            ? 'Sunflower'
            : t.widget<GalleryTile>(tile).name;
        await tap(selected);
        if (special) {
          await t.tap(find.byKey(const ValueKey('gallery.apply')));
          await t.pumpAndSettle();
          expect(find.text('Passende Animationen übernehmen?'), findsOneWidget);
          await tap('Nein, ohne Animationen übernehmen');
        } else {
          expect(find.text('Design übernehmen und speichern?'), findsOneWidget);
          await tap('Ja');
        }
        expect(p.classic, false);
        expect(p.skin.name, selected);
        final q = Preferences((_) async {}, jsonDecode(saved));
        activateScheduled(q, DateTime.now());
        expect(q.classic, false);
        expect(q.skin.name, selected);
        expect(q.options['cardHeight'], 103);
        expect(q.options['privateSkin-5'], 'Galaxy Moon');
        expect(find.text('App designs'), findsOneWidget);
      }
    });

    testWidgets('Manual choice survives resume and restart $platform', (t) async {
      String saved = '';
      final s = TestSession()
        ..me = {'id': 1}
        ..preferences = Preferences((v) async {
          saved = v;
        }, {});
      addTearDown(s.events.close);
      final p = s.preferences;
      p.options.addAll({
        'skin': 'Galaxy Moon',
        'rotationApplied': 'Galaxy Moon',
        'rotation': {'mode': 2, 'week': List.filled(7, 'Galaxy Moon')},
        'publicLook39': {'skin': 'Rustic Wood'},
      });
      await t.pumpWidget(MaterialApp(
        theme: ThemeData(platform: platform),
        home: DesignMenu(s, sectionId: 1),
      ));
      Future<void> tap(String label) async {
        final item=find.text(label).first;
        await Scrollable.ensureVisible(t.element(item),alignment:.5);
        await t.pumpAndSettle();
        await t.tap(item);
        await t.pumpAndSettle();
      }
      await tap('Special Designs');
      await tap('Sunflower');
      await t.tap(find.byKey(const ValueKey('gallery.apply')));
      await t.pumpAndSettle();
      await tap('Komplettes Design übernehmen');
      await tap('Ja, Animationen aktivieren');
      await p.pending;
      final now = DateTime.now();
      activateScheduled(p, now);
      expect(p.skin.name, 'Sunflower');
      final restored = Preferences((_) async {}, jsonDecode(saved));
      activateScheduled(restored, now);
      expect(restored.skin.name, 'Sunflower');
      expect(restored.options['coverMotion']['enabled'], true);
      expect(restored.options['publicLook39']['skin'], 'Rustic Wood');
      restored.options['rotation']['week'][now.weekday % 7] = 'Pink Neon Love';
      activateScheduled(restored, now.add(const Duration(days: 1)));
      expect(restored.skin.name, 'Pink Neon Love');
    });

    testWidgets('Hub cards and shared calendar $platform', (t) async {
      final s = TestSession();
      addTearDown(s.events.close);
      final p = s.preferences;
      p.options.addAll({
        'hub/mancBox': true,
        'hub/mancMMA': true,
        'sports': ['MMA & UFC'],
      });
      t.view.physicalSize = const Size(390, 830);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: p.theme(Brightness.dark).copyWith(platform: platform),
          home: HubSettings(s, () {}),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Allgemeine Einstellungen'), findsOneWidget);
      expect(find.text('Meine Bereiche'), findsOneWidget);
      expect(find.text('Unterkategorien'), findsNothing);
      expect(find.text('mancBall konfigurieren'), findsNothing);
      await t.tap(find.text('mancBox konfigurieren'));
      await t.pumpAndSettle();
      expect(find.text('Kalender'), findsOneWidget);
      await t.ensureVisible(find.text('Show in calendar'));
      await t.pumpAndSettle();
      await t.tap(find.text('Show in calendar'));
      await t.pumpAndSettle();
      expect(p.options['sports'], ['MMA & UFC', 'Boxen']);
      expect(visibleHub(p).map((e) => e.key), [
        'mancBox',
        'mancMMA',
        'mancCalendar',
      ]);
      expect(find.text('Matchroom'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('Fightcards').hitTestable(),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('Fightcards'));
      await t.pumpAndSettle();
      expect(p.options['hubParts/mancBox'], ['Fightcards']);
    });
    testWidgets('Only existing settings in each Hub section $platform', (
      t,
    ) async {
      final s = TestSession();
      addTearDown(s.events.close);
      t.view.physicalSize = const Size(375, 4600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final area in [
        'audio',
        ...hubAreas.keys.where((v) => sectionsFor(v).isNotEmpty),
      ]) {
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.light)
                .copyWith(platform: platform),
            home: HubSections(s, area, key: ValueKey(area)),
          ),
        );
        await t.pumpAndSettle();
        expect(
          find.text('Kalender'),
          sportNames.containsKey(area) ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Inhalte & Funktionen'),
          area == 'audio' ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('Radioländer'),
          area == 'audio' ? findsOneWidget : findsNothing,
        );
        expect(t.takeException(), isNull);
      }
    });
    testWidgets('Incoming bubble and reply track the room palette $platform', (
      t,
    ) async {
      final s = TestSession();
      addTearDown(s.events.close);
      s.api = Telegram(
        (r) async => {
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Zitat', 'entities': []},
          },
        },
      );
      final p = s.preferences;
      p.options.addAll({'sent': 0xff246abc, 'receivedOpacity': .64});
      const Json reply = {
        'chat_id': -78,
        'is_outgoing': false,
        'reply_to': {'message_id': 7, 'chat_id': -78},
      };
      final fills = <Color>{};
      for (final art in ['f42', 'f87']) {
        final skin = specialSkins.firstWhere((v) => v.art == art);
        p.options['blitzLayers--78'] = <String, dynamic>{
          'layers': <String, dynamic>{
            'special': {
              'locked': false,
              'value': {'key': skin.key},
            },
          },
        };
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: Scaffold(
              body: GroupSurface(
                s,
                -78,
                Center(child: Bubble(p, false, Quote(s, reply), message: true)),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final c = t.element(find.byType(Quote));
        // Both covers have a different secondary illustration colour.
        // The group bubble and its quote must share the assigned fill.
        final expected = Color(skin.surface);
        expect(expected, isNot(Motif.of(skin, true)!.received));
        expect(bubbleColor(c, p, false), expected);
        expect(bubbleColor(c, p, true), const Color(0xff246abc));
        fills.add(expected);
        final quote = t
            .widgetList<Container>(
              find.descendant(
                of: find.byType(Quote),
                matching: find.byType(Container),
              ),
            )
            .firstWhere(
              (w) =>
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).gradient != null,
            );
        final colors = (quote.decoration as BoxDecoration).gradient!.colors;
        expect(colors.first.a, closeTo(.64 * .86, .01));
        expect(
          colors.first,
          Color.lerp(
            expected,
            Theme.of(c).colorScheme.outline,
            .24,
          )!.withValues(alpha: .64 * .86),
        );
        p.options['received'] = 0xffabcdef;
        expect(bubbleColor(c, p, false), const Color(0xffabcdef));
        p.options.remove('received');
        expect(t.takeException(), isNull);
      }
      expect(fills, hasLength(2));
    });
    for (final group in [true, false]) {
      testWidgets(
        'Pin bar stays at system scale while message text scales $platform group=$group',
        (t) async {
          final s = TestSession()
            ..me = {'id': 1}
            ..state = 'Ready';
          addTearDown(s.events.close);
          t.view.physicalSize = const Size(390, 844);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final Json chat = {
            'id': group ? -77 : 77,
            'title': group ? 'Gruppe' : 'Kontakt',
            'type': !group
                ? {'@type': 'chatTypePrivate', 'user_id': 77}
                : {
                    '@type': 'chatTypeSupergroup',
                    'supergroup_id': 77,
                    'is_channel': false,
                  },
          };
          s.chats[chat['id']] = chat;
          s.users[77] = {'id': 77, 'first_name': 'Kontakt'};
          final Json msg = {
            'id': 11,
            'date': 1700000000,
            'chat_id': chat['id'],
            'is_outgoing': false,
            'sender_id': user(3),
            'content': {
              '@type': 'messageText',
              'text': {'text': 'Testnachricht', 'entities': []},
            },
          };
          s.api = Telegram((r) async {
            switch (r['@type']) {
              case 'getChatPinnedMessage':
                return {
                  ...msg,
                  'content': {
                    '@type': 'messagePhoto',
                    'photo': {
                      'sizes': [
                        {
                          'photo': {'id': 888},
                        },
                      ],
                    },
                  },
                };
              case 'getSupergroup':
                return {'member_count': 42};
              case 'getChatMessageCount':
                return {'count': 3};
              case 'getChatHistory':
                return {
                  'messages': [msg],
                };
            }
            return {};
          });
          final p = s.preferences;
          if (!group) {
            p.options.addAll({
              'headerWidth': 85,
              'headerHeight': 125,
              'header': 'Compact',
            });
          }
          List<Rect>? headerGeometry;
          Rect? pin;
          Size? button;
          for (final n in [100, 65, 180]) {
            p.options['personalFontPercent'] = n;
            await t.pumpWidget(
              MaterialApp(
                theme: p.theme(Brightness.dark).copyWith(platform: platform),
                builder: (c, w) => MediaQuery(
                  data: MediaQuery.of(c)
                      .copyWith(textScaler: TextScaler.linear(1.15)),
                  child: DisplayScale(p, w!),
                ),
                home: Scaffold(
                  body: Column(
                    children: [
                      FilledButton(
                        onPressed: () {},
                        child: const Text('Button'),
                      ),
                      Expanded(child: app.Room(s, chat)),
                    ],
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
            final bar = find.byWidgetPredicate(
              (w) => w is ChatDimensions && w.header,
            );
            final geometry = [
              t.getRect(bar),
              for (final element in [
                find.text(chat['title']),
                find.byType(Avatar),
                find.byIcon(Icons.arrow_back_ios_new),
                find.byIcon(Icons.more_vert),
                if (group) find.textContaining('42 '),
              ])
                t.getRect(find.descendant(of: bar, matching: element).first),
            ];
            headerGeometry ??= geometry;
            expect(geometry, headerGeometry);
            expect(
              MediaQuery.textScalerOf(t.element(bar)).scale(15),
              closeTo(15 * 1.15, .01),
            );
            final title = find.textContaining('1/3');
            expect(title, findsOneWidget);
            final rect = t.getRect(find.byKey(const ValueKey('pinned-list')));
            pin ??= rect;
            expect(rect, pin);
            button ??= t.getSize(find.byType(FilledButton).first);
            expect(t.getSize(find.byType(FilledButton).first), button);
            expect(t.widget<Text>(title).style?.fontWeight, FontWeight.bold);
            expect(
              MediaQuery.textScalerOf(t.element(title)).scale(13),
              closeTo(13 * 1.15, .01),
            );
            final text = find.text('Testnachricht', findRichText: true).last;
            expect(
              MediaQuery.textScalerOf(t.element(text)).scale(14),
              closeTo(14 * 1.15 * n / 100, .01),
            );
            expect(t.takeException(), isNull);
          }
        },
      );
    }
    for (final count in [0, 20, 500]) {
      testWidgets('Protected group opens at unread boundary $count $platform', (t) async {
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        final basic = count == 20;
        Json msg(int n) => {
          'id': n,
          'chat_id': -12,
          'date': 1700000000 + n,
          'is_outgoing': false,
          'sender_id': {'@type': 'messageSenderUser', 'user_id': 3},
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Message $n 🐝', 'entities': []},
          },
        };
        final Json chat = {
          'id': -12,
          'title': 'Test',
          'unread_count': count,
          'last_read_inbox_message_id': 501 - count,
          'has_protected_content': true,
          'last_message': msg(501),
          'type': basic
              ? {'@type': 'chatTypeBasicGroup', 'basic_group_id': 12}
              : {
                  '@type': 'chatTypeSupergroup',
                  'supergroup_id': 12,
                  'is_channel': false,
                },
        };
        s.users[3] = {'id': 3, 'first_name': 'Lisa'};
        s.chats[-12] = chat;
        final groups = basic ? s.basicGroups : s.supergroups;
        Future<void> preview(String status) async {
          groups[12] = {
            'status': {'@type': status},
          };
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(
                body: ChatRow(s, chat, Colors.black, false, () {}, null),
              ),
            ),
          );
          await t.pumpAndSettle();
        }

        await preview('chatMemberStatusLeft');
        expect(find.text('Message 501 🐝'), findsNothing);
        await preview('chatMemberStatusMember');
        expect(find.text('Message 501 🐝'), findsOneWidget);
        expect(chat['has_protected_content'], true);
        chat['last_message'] = {
          'content': {'@type': 'messageAnimation'},
        };
        await preview('chatMemberStatusMember');
        expect(find.text('GIF'), findsOneWidget);
        chat['last_message'] = msg(501);
        final read = <int>[];
        s.api = Telegram((r) async {
          if (r['@type'] == 'getChatHistory') {
            final int start = r['from_message_id'] == 0
                ? 501
                : r['offset'] < 0
                    ? r['from_message_id'] - r['offset']
                    : r['from_message_id'] - 1;
            return {
              'messages': [
                for (int i = start; i > 0 && i > start - 50; i--) msg(i),
              ],
            };
          }
          if (r['@type'] == 'viewMessages') read.addAll((r['message_ids'] as List).cast<int>());
          return {};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: app.Room(s, chat),
          ),
        );
        await t.pumpAndSettle();
        final view = find.byWidgetPredicate((w) => w is ListView && w.reverse);
        final controller = t.widget<ListView>(view).controller!;
        if (count == 0) {
          expect(controller.offset, 0);
        } else {
          expect(find.text('Unread messages').hitTestable(), findsOneWidget);
          expect(read, isNot(contains(501)));
        }
        expect(controller.keepScrollOffset, false);
        expect(
          find.text('Message ${count == 0 ? 501 : 502 - count} 🐝', findRichText: true).hitTestable(),
          findsOneWidget,
        );
        await t.drag(view, const Offset(0, 490));
        await t.pumpAndSettle();
        expect(controller.offset, greaterThan(100));
        s.events.add({'@type': 'updateNewMessage', 'message': msg(502)});
        await t.pumpAndSettle();
        expect(controller.offset, greaterThan(100));
        if (count == 500) {
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: app.Room(
                s,
                chat,
                key: const ValueKey('linked'),
                highlight: 474,
              ),
            ),
          );
          await t.pumpAndSettle();
          expect(
            find.text('Message 474 🐝', findRichText: true).hitTestable(),
            findsOneWidget,
          );
        }
      });
    }
  }
}
