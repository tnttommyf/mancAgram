import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/app_information.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/profile_banner.dart';
import 'package:mancagram/profile_crest.dart';
import 'package:mancagram/profile_presence.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/public21.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  test(
    'All five portraits preserve preferences and use separate palettes',
    () async {
      final colors = <int>{};
      for (final skin in specialSkins.skip(89)) {
        String json = '';
        final p = Preferences(
          (data) async {
            json = data;
          },
          {
            'options': <String, dynamic>{
              'profilePalette': 'Deep Purple',
              'roomOverrides-2': {'sent': 42},
            },
          },
        )..selectSkin(skin);
        await p.pending;
        final restored = Preferences((_) async {}, jsonDecode(json));
        expect(restored.skin, skin);
        expect(restored.options['profilePalette'], 'Deep Purple');
        expect(restored.options['roomOverrides-2']['sent'], 42);
        expect(File('assets/scenes/${skin.art}-full.jpg').existsSync(), true);
        colors.add(skin.accent);
      }
      expect(colors, hasLength(5));
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform native version, complete public text, dashboard closed to ordinary accounts',
      (t) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(infoChannel, (call) async {
              expect(call.method, 'version');
              return '7.6.5';
            });
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.light)
                .copyWith(platform: platform),
            home: const Scaffold(
              body: SingleChildScrollView(child: AppInformation()),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.textContaining('7.6.5'), findsOneWidget);
        for (final para in projectStory) {
          expect(find.text(para, findRichText: true), findsOneWidget);
        }
        await t.pumpWidget(MaterialApp(home: OwnerPanel(s)));
        await t.pumpAndSettle();
        expect(find.text('Downloads'), findsNothing);
        expect(find.textContaining('7.6.5'), findsNothing);
      },
    );
    testWidgets(
      '$platform mask timestamps immediately when rules change and honor new foreign status',
      (t) async {
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        s.api = Telegram(
          (q) async => q['@type'] == 'getUser'
              ? {
                  'id': q['user_id'],
                  'status': {
                    '@type': 'userStatusOffline',
                    'was_online': 1700000000,
                  },
                }
              : {
                  'rules': [
                    {'@type': 'userPrivacySettingRuleRestrictAll'},
                  ],
                },
        );
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: Column(
                children: [ProfilePresence(s, 1), ProfilePresence(s, 2)],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Last seen hidden'), findsOneWidget);
        expect(find.textContaining('Last seen ·'), findsOneWidget);
        void change(String rule) => s.update({
          '@type': 'updateUserPrivacySettingRules',
          'setting': {'@type': statusPrivacy},
          'rules': {
            'rules': [
              {'@type': 'userPrivacySettingRule$rule'},
            ],
          },
        });
        change('AllowAll');
        await t.pump();
        expect(find.textContaining('Last seen ·'), findsNWidgets(2));
        change('AllowContacts');
        s.update({
          '@type': 'updateUserStatus',
          'user_id': 2,
          'status': {'@type': 'userStatusRecently', 'was_online': 1234},
        });
        await t.pump();
        expect(find.textContaining('Last seen ·'), findsNothing);
        expect(find.text('Last seen recently'), findsOneWidget);
        expect(find.text('Last seen hidden'), findsOneWidget);
      },
    );
    testWidgets(
      '$platform own banner with and without art, no foreign editing',
      (t) async {
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        final data = base64Encode(
          File('assets/scenes/f85-full.jpg').readAsBytesSync(),
        );
        for (final i in [0, 1, 2]) {
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              home: Scaffold(
                body: ProfileBanner(
                  i == 2 ? 2 : 1,
                  i != 2,
                  {'banner': i == 0 ? null : data},
                  session: s,
                  key: ValueKey(i),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          await t.longPress(find.byKey(const ValueKey('profile-cover')));
          await t.pumpAndSettle();
          if (i == 2) {
            expect(find.text('Position banner'), findsNothing);
            expect(find.text('Change profile banner'), findsNothing);
            expect(find.text('Cancel'), findsNothing);
            continue;
          }
          expect(
            find.text('Position banner'),
            i == 0 ? findsNothing : findsOneWidget,
          );
          expect(
            find.text(i == 0 ? 'Add profile banner' : 'Change profile banner'),
            findsOneWidget,
          );
          expect(
            find.text('Remove profile banner'),
            i == 0 ? findsNothing : findsOneWidget,
          );
          await t.tap(find.text('Cancel'));
          await t.pumpAndSettle();
        }
      },
    );
    testWidgets('$platform long bio and theme on both profiles', (t) async {
      t.view.physicalSize = const Size(320, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      final bio =
          'Vollständig 🌈\n\n${"Wort " * 22}https://example.org/${"m" * 48}\nEnde';
      s.api = Telegram(
        (q) async => switch (q['@type']) {
          'getUser' => {
            'id': q['user_id'],
            'first_name': 'Test',
            'phone_number': '12345678901234',
          },
          'getUserFullInfo' => {
            'bio': {'text': bio, 'entities': []},
          },
          'getUserProfilePhotos' => {'photos': []},
          'searchChatMessages' => {'messages': []},
          _ => {'@type': 'ok'},
        },
      );
      final tones = <Color>{};
      for (final skin in [...specialSkins.skip(89), specialSkins[88]]) {
        s.preferences.selectSkin(skin);
        for (final uid in [1, 2]) {
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              home: Profile(s, uid, key: ValueKey((uid, skin.name))),
            ),
          );
          await t.pumpAndSettle();
          expect(
            find.text('+12345678901234'),
            uid == 1 ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('Set profile banner'),
            uid == 1 ? findsOneWidget : findsNothing,
          );
          expect(find.text(bio, findRichText: true), findsOneWidget);
          expect(
            t
                .widgetList<RichText>(find.byType(RichText))
                .firstWhere((e) => e.text.toPlainText() == bio)
                .maxLines,
            isNull,
          );
          tones.add(
            t
                .widgetList<CustomPaint>(find.byType(CustomPaint))
                .map((e) => e.painter)
                .whereType<ProfileFilaments>()
                .single
                .accent,
          );
          expect(t.takeException(), isNull);
        }
      }
      expect(tones, hasLength(6));
    });
  }
}
