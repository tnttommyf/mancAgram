import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/papers.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/privacy.dart';
import 'package:mancagram/profile_edit.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'APNs provisioning, alert vs silent, token rotation and 406 data fetch',
    () async {
      expect(appleMode({'mode': 'development'}), 'Sandbox');
      expect(appleMode({'mode': 'production'}), 'Production');
      expect(appleMode({}), '');
      expect(
        appleBanner({
          'aps': {
            'alert': {'title': 'Test'},
          },
        }),
        true,
      );
      expect(
        appleBanner({
          'aps': {'content-available': 1},
        }),
        false,
      );
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      app.accounts.sessions[0] = s;
      addTearDown(() {
        app.accounts.sessions.clear();
        deviceReceivers.clear();
        connection.value = 'local';
      });
      final earlier = Completer<Json>();
      final ops = <String>[];
      s.api = Telegram((r) async {
        ops.add(r['@type']);
        return switch (r['@type']) {
          'registerDevice' =>
            r['device_token']['device_token'] == 'old'
                ? await earlier.future
                : {'id': '21'},
          'processPushNotification' => {'@type': 'error', 'code': 406},
          'getMessage' => {
            '@type': 'message',
            'id': r['message_id'],
            'chat_id': r['chat_id'],
            'is_outgoing': true,
          },
          _ => throw StateError('unexpected'),
        };
      });
      final pending = registerApple('old');
      await registerApple('new');
      earlier.complete({'id': '20'});
      await pending;
      expect(deviceReceivers[s], '21');
      expect(await processApple(s, '{}', (5, 2 << 20)), true);
      expect(await processApple(s, '{}', null), false);
      expect(ops.where((v) => v == 'getMessage'), hasLength(1));
    },
  );
  test('New cover IDs, restored palettes and chat-only JPGs', () async {
    final skins = specialSkins.skip(79).take(10).toList();
    expect(skins.length, 10);
    expect(specialSkins.map((e) => e.art).toSet().length, specialSkins.length);
    for (final skin in skins) {
      final p = Preferences((_) async {}, {})..selectSkin(skin);
      final scheme = p.theme(Brightness.dark).colorScheme;
      expect(readable(scheme.surface, scheme.onSurface), scheme.onSurface);
      if (skin.name == 'Broken Glass') {
        expect(scheme.primary.r, scheme.primary.b);
        expect(scheme.primaryContainer.r, scheme.primaryContainer.b);
        expect(scheme.surface.r, scheme.surface.b);
      }
      if (skin.name == 'Pastel Ink') {
        expect(scheme.brightness, Brightness.light);
        expect(scheme.onSurface.computeLuminance(), lessThan(.2));
      }
    }
    expect(chatJpegs.length, 6);
    for (final name in chatJpegs) {
      String saved = '';
      final p = Preferences((json) async {
        saved = json;
      }, {})..selectSkin(skins.first);
      p.set('wallpaper', name);
      await p.pending;
      final again = Preferences((_) async {}, jsonDecode(saved));
      expect(again.skin, skins.first);
      expect(paper(again, 'wallpaper'), AssetImage(paperFile(name)));
      expect(File(paperFile(name)).existsSync(), true);
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform profile sections, privacy locations and account bio limit',
      (t) async {
        t.view.physicalSize = const Size(375, 812);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()
          ..me = {'id': 1, 'first_name': 'Test'}
          ..state = 'Ready';
        app.accounts.sessions[0] = s;
        addTearDown(app.accounts.sessions.clear);
        s.api = Telegram(
          (r) async => switch (r['@type']) {
            'getUser' => s.me!,
            'getUserFullInfo' => {
              'bio': {
                'text': 'Test',
                'entities': [
                  {
                    'offset': 0,
                    'length': 4,
                    'type': {
                      '@type': 'textEntityTypeTextUrl',
                      'url': 'https://example.org/long/',
                    },
                  },
                ],
              },
            },
            'getUserProfilePhotos' => {'photos': []},
            'getUserPrivacySettingRules' => {
              'rules': [
                <String, dynamic>{
                  '@type': 'userPrivacySettingRuleAllowContacts',
                },
              ],
            },
            'setUserPrivacySettingRules' => fail(
              'Opening privacy must not write new rules',
            ),
            'getOption' => {
              '@type': 'optionValueInteger',
              'value': platform == TargetPlatform.iOS ? 70 : 200,
            },
            _ => {'@type': 'ok'},
          },
        );
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: const app.Home(),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.byIcon(Icons.settings_outlined));
        await t.pumpAndSettle();
        expect(
          t.widget<Text>(find.text('Designs')).style?.fontWeight,
          FontWeight.bold,
        );
        expect(
          t.getTopLeft(find.text('Designs')).dy,
          lessThan(t.getTopLeft(find.text('Konto & Profil')).dy),
        );
        for (final hidden in [
          'Visible folders',
          'Notifications & Sounds',
          'Mark all as read',
        ]) {
          await t.enterText(
            find.descendant(
              of: find.byKey(const ValueKey('settings-search')),
              matching: find.byType(EditableText),
            ),
            hidden,
          );
          await t.pumpAndSettle();
          expect(
            find
                .text(hidden)
                .evaluate()
                .any(
                  (e) => e.findAncestorWidgetOfExactType<ListTile>() != null,
                ),
            isTrue,
          );
          await t.enterText(
            find.descendant(
              of: find.byKey(const ValueKey('settings-search')),
              matching: find.byType(EditableText),
            ),
            '',
          );
          await t.pumpAndSettle();
        }
        for (final e in {
          'Online status': 'userPrivacySettingShowStatus',
          'Group invitations': 'userPrivacySettingAllowChatInvites',
          'Profile link': 'userPrivacySettingShowLinkInForwardedMessages',
          'Bio': '',
          'Birthday': '',
        }.entries) {
          final field = find.byKey(const ValueKey('settings-search'));
          await t.enterText(field, e.key);
          await t.pumpAndSettle();
          expect(find.text(e.key).hitTestable(), findsWidgets);
          final row = find.widgetWithText(ListTile, e.key);
          expect(row, findsOneWidget);
          await t.tap(row);
          await t.pumpAndSettle();
          if (e.value.isNotEmpty) {
            expect(t.widget<Privacy>(find.byType(Privacy)).setting, e.value);
          } else {
            expect(find.text('Everyone'), findsOneWidget);
          }
          Navigator.pop(t.element(e.value.isEmpty ? find.byType(SimpleDialog) : find.byType(Privacy)));
          await t.pumpAndSettle();
          await t.enterText(field, '');
          await t.pumpAndSettle();
        }
        await t.tap(find.text('My Profile').first);
        await t.pumpAndSettle();
        expect(find.byType(Profile), findsOneWidget);
        expect(find.text('Media'), findsNothing);
        expect(find.text('Files'), findsNothing);
        expect(find.text('Privacy'), findsNothing);
        for (final label in ['Bio','Profile pictures','Add Story','Group management']) {
          expect(find.text(label), findsOneWidget);
        }
        expect(
          find.textContaining('https://example.org/long/', findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Owner Dashboard'), findsNothing);
        final leading = t.getRect(
          find
              .ancestor(
                of: find.byType(BackButton),
                matching: find.byType(Glass),
              )
              .first,
        );
        expect(
          leading.height,
          t
              .getRect(
                find
                    .ancestor(
                      of: find.byTooltip('Edit'),
                      matching: find.byType(Glass),
                    )
                    .first,
              )
              .height,
        );
        await Scrollable.ensureVisible(t.element(find.text('Profile pictures')), alignment: .5);
        await t.pumpAndSettle();
        await t.tap(find.text('Profile pictures'));
        await t.pumpAndSettle();
        expect(t.widget<Privacy>(find.byType(Privacy)).setting, photoRule);
        for (final text in [
          'Private profile photo', 'Public profile photo', 'Everyone', 'Nobody',
          'Selected users only', 'Current visibility remains contacts only.',
        ]) {
          expect(find.text(text), findsOneWidget);
        }
        expect(find.text('Contacts'), findsNothing);
        Navigator.pop(t.element(find.byType(Privacy)));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Edit'));
        await t.pumpAndSettle();
        expect(find.byType(EditProfile), findsOneWidget);
        expect(
          t.widget<TextField>(find.byKey(const ValueKey('bio'))).maxLength,
          platform == TargetPlatform.iOS ? 70 : 200,
        );
      },
    );
    for (final group in [true, false]) {
      testWidgets(
        '$platform keyboard preserves scene, header alignment and admin actions group=$group',
        (t) async {
          t.view.physicalSize = const Size(320, 680);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = TestSession()
            ..me = {'id': 1, 'first_name': 'Test'}
            ..state = 'Ready';
          app.accounts.sessions[0] = s;
          addTearDown(app.accounts.sessions.clear);
          final id = group ? -4 : 4;
          const title = 'A long group or user name for a small screen';
          final chat = <String, dynamic>{
            'id': id,
            'title': title,
            'type': group
                ? {
                    '@type': 'chatTypeSupergroup',
                    'supergroup_id': 4,
                    'is_channel': false,
                  }
                : {'@type': 'chatTypePrivate', 'user_id': 4},
            'positions': [],
            'unread_count': 0,
            'permissions': {'can_send_basic_messages': true},
          };
          s.chats[id] = chat;
          s.api = Telegram(
            (r) async => switch (r['@type']) {
              'getChatHistory' => {'messages': <Json>[]},
              'getSupergroup' => {'member_count': 200},
              'getChatMember' => {
                'status': {'@type': 'chatMemberStatusAdministrator'},
              },
              'getChatPinnedMessage' => {
                '@type': 'error',
                'message': 'Not found',
              },
              _ => {'@type': 'ok'},
            },
          );
          final p = s.preferences;
          p.selectSkin(specialSkins.last);
          p.options['header'] = 'Luxury 3D';
          if (!group) p.options['wallpaper'] = chatJpegs.first;
          await t.pumpWidget(
            MaterialApp(
              theme: p.theme(Brightness.dark).copyWith(platform: platform),
              builder: (_, child) => Finish.from(p, child!),
              home: app.Room(s, chat),
            ),
          );
          await t.pumpAndSettle();
          final art = find.byType(BackdropScene);
          final before = t.getRect(art);
          final field = find.byType(TextField).last;
          final initial = t.getRect(field);
          expect(t.widget<Text>(find.text(title).first).maxLines, 1);
          Rect frame(Finder child) => t.getRect(
            find.ancestor(of: child, matching: find.byType(Glass)).first,
          );
          final back = frame(find.byIcon(Icons.arrow_back_ios_new));
          for (final target in [
            find.text(title).first,
            find.byIcon(Icons.more_vert),
            if (group) ...[
              find.byIcon(Icons.history),
              find.byIcon(Icons.person_search),
            ],
          ]) {
            expect(frame(target).top, back.top);
            expect(frame(target).height, back.height);
          }
          for (final wallpaper in [
            p.options['wallpaper'],
            if (!group) ...[
              ...chatJpegs.skip(1),
              File('assets/papers/Soft_Hearts.jpg').absolute.path,
            ],
          ]) {
            p.set('wallpaper', wallpaper);
            await t.pumpAndSettle();
            final layers = find.descendant(
              of: art,
              matching: find.byType(Image),
            );
            final rects = [
              for (int i = 0; i < layers.evaluate().length; i++)
                t.getRect(layers.at(i)),
            ];
            expect(rects, isNotEmpty);
            for (final h in [130.0, 300.0, 0.0]) {
              t.view.viewInsets = FakeViewPadding(bottom: h);
              await t.pumpAndSettle();
              expect(t.getRect(art), before);
              expect([
                for (int i = 0; i < layers.evaluate().length; i++)
                  t.getRect(layers.at(i)),
              ], rects);
              expect(t.getRect(field).bottom, closeTo(initial.bottom - h, 1));
            }
          }
        },
      );
    }
  }
}
