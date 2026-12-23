import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_draft.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/profile_content.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';

void main() {
  final chats = <int, Json>{
    2: {
      'id': 2,
      'title': 'Peer',
      'type': {'@type': 'chatTypePrivate', 'user_id': 2},
    },
    -3: {
      'id': -3,
      'title': 'Group',
      'type': {'@type': 'chatTypeBasicGroup'},
    },
    -4: {
      'id': -4,
      'title': 'Second',
      'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
    },
  };
  final old = standardSkins.first,
      other = standardSkins[1],
      next = standardSkins.last;
  for (final target in CoverTarget.values) {
    test('Persistent cover assignment ${target.name}', () async {
      String disk = '';
      final s = Session(0)
        ..me = {'id': 1}
        ..preferences = Preferences((json) async {
          disk = json;
        }, {})
        ..api = Telegram((r) async => fail('No Telegram writes'));
      s.chats.addAll(chats);
      final o = s.preferences.options;
      o.addAll({
        'skin': old.name,
        'privateSkin-2': other.name,
        'privateSkin-88': other.name,
        'groupSkin--3': other.name,
        'groupSkin--77': other.name,
        'roomOverrides-2': <String, dynamic>{
          'followApp': false,
          'sent': 233,
          'wallpaper': 'Winter_Crystal',
        },
        'publicProfile--3': {'owner': true},
        'savedDesigns': [
          {'name': 'Personal'},
        ],
      });
      final untouched = cloneOptions(o);
      final second = Preferences((_) async {}, {'options': cloneOptions(o)});
      applyCover(o, target, next.name, chats, picked: {2});
      s.preferences.changed();
      await s.preferences.pending;
      final priv = [
            CoverTarget.all,
            CoverTarget.private,
            CoverTarget.pick,
          ].contains(target),
          group = [CoverTarget.all, CoverTarget.groups].contains(target);
      for (int i = 0; i < 2; i++) {
        expect(assigned(s, 2) ?? s.preferences.skin, priv ? next : other);
        expect(assigned(s, -3) ?? s.preferences.skin, group ? next : other);
        expect(assigned(s, -4) ?? s.preferences.skin, group ? next : old);
        if (group) {
          expect(individualDesign(s, -3), isNull);
          expect(s.preferences.options.containsKey('groupSkin--77'), isFalse);
        }
        if (priv && target != CoverTarget.pick) {
          expect(individualDesign(s, 2), isNull);
          expect(s.preferences.options.containsKey('privateSkin-88'), isFalse);
        }
        for (final key in [
          'roomOverrides-2',
          'publicProfile--3',
          'savedDesigns',
        ]) {
          expect(s.preferences.options[key], untouched[key]);
        }
        if (target == CoverTarget.keep) {
          expect(s.preferences.options, untouched);
        }
        expect(second.options, untouched);
        s.preferences = Preferences((_) async {}, jsonDecode(disk));
      }
    });
  }
  testWidgets(
    'Save all clears both assignment lists and keeps separately confirmed overrides',
    (t) async {
      final s = Session(0)
        ..me = {'id': 1}
        ..state = 'Ready';
      s.chats.addAll(chats);
      s.preferences.options.addAll({
        'skin': old.name,
        'privateSkin-2': other.name,
        'groupSkin--3': other.name,
        'sent': 32,
        'wallpaper': 'Winter_Crystal',
      });
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => designEdit(
                c,
                s,
                (d) => TextButton(
                  onPressed: () => d.preferences.selectSkin(next),
                  child: const Text('pick'),
                ),
                cover: true,
              ),
              child: const Text('edit'),
            ),
          ),
        ),
      );
      for (final label in [
        'edit',
        'pick',
        'Save',
        'Apply to all chats',
        'Keep current settings',
        'Apply to all',
      ]) {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }
      expect(s.preferences.skin, next);
      expect(individualDesign(s, 2), isNull);
      expect(individualDesign(s, -3), isNull);
      expect(s.preferences.options['sent'], 32);
      expect(s.preferences.options.containsKey('wallpaper'), isFalse);
    },
  );
  test('A first individual selection survives auto background in the same transaction', () {
    final s = Session(0)..chats.addAll(chats);
    applyCover(
      s.preferences.options,
      CoverTarget.pick,
      next.name,
      chats,
      picked: {2},
    );
    applyScope(s.preferences.options, paperKeys, {}, {2});
    expect(assigned(s, 2), next);
  });
  test('iOS push entitlements and Telegram tap routing', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    expect(
      'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements'
          .allMatches(project)
          .length,
      3,
    );
    expect(
      File('ios/Runner/Runner.entitlements').readAsStringSync(),
      contains('aps-environment'),
    );
    expect(
      appleRoute({
        'custom': {'msg_id': '5', 'from_id': '8'},
      }),
      (8, 5 << 20),
    );
    expect(
      appleRoute({
        'custom': {'msg_id': 7, 'from_id': 8, 'chat_id': 11},
      }),
      (-11, 7 << 20),
    );
    expect(
      appleRoute({
        'custom': {'msg_id': 9, 'channel_id': 21},
      }),
      (-1000000000021, 9 << 20),
    );
    expect(
      appleRoute({
        'custom': {'from_id': 8},
      }),
      isNull,
    );
    expect(appleRoute({'p': 'opaque'}), isNull);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Inline tabs and menu · $platform', (t) async {
      final s = Session(0)
        ..me = {'id': 1}
        ..state = 'Ready';
      final filters = <String>[];
      s.chats.addAll(chats);
      s.api = Telegram(
        (r) async => switch (r['@type']) {
          'getUser' => {
            'id': 2,
            'first_name': 'Test',
            'usernames': {
              'active_usernames': ['example'],
            },
            'type': {'@type': 'userTypeRegular'},
            'status': {'@type': 'userStatusOnline'},
          },
          'getUserFullInfo' => {
            'bio': {'text': 'https://example.org', 'entities': []},
          },
          'getGroupsInCommon' => {
            'chat_ids': r['offset_chat_id'] == 0 ? [-3] : [],
          },
          'getUserProfilePhotos' => {'photos': []},
          'searchChatMessages' => () {
            filters.add(r['filter']['@type']);
            return <String, dynamic>{
              'messages': filters.length == 1
                  ? [
                      for (int i = 0; i < 3; i++)
                        {
                          'id': i + 1,
                          'chat_id': 2,
                          'content': {
                            '@type': 'messagePhoto',
                            'photo': {'sizes': []},
                          },
                        },
                    ]
                  : [],
            };
          }(),
          _ => throw StateError('Unexpected request'),
        },
      );
      t.view.physicalSize = const Size(390, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: Profile(s, 2),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Bio'), findsOneWidget);
      expect(find.text('Write message'), findsOneWidget);
      expect(find.text('Shared media'), findsNothing);
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(find.byIcon(Icons.image_outlined), findsNWidgets(3));
      for (final label in ['Files', 'Links', 'Music', 'Groups in common']) {
        final f = find.descendant(
          of: find.byType(ProfileContent),
          matching: find.text(label),
        );
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
        expect(find.byType(Profile), findsOneWidget);
      }
      expect(filters, [
        'searchMessagesFilterPhotoAndVideo',
        'searchMessagesFilterDocument',
        'searchMessagesFilterUrl',
        'searchMessagesFilterAudio',
      ]);
      expect(find.text('Group'), findsOneWidget);
      await t.tap(find.byIcon(Icons.more_vert));
      await t.pumpAndSettle();
      expect(find.text('Report user'), findsOneWidget);
      expect(find.text('Block user'), findsOneWidget);
    });
  }
  testWidgets(
    'Photo text preserves UTF16 offsets, paragraphs, nested styles and link target',
    (t) async {
      const text = '🎬 Bold\n\nhttps://example.org';
      final s = Session(0);
      for (final theme in Brightness.values) {
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences.theme(theme),
            home: Scaffold(
              body: RichMessage(
                {
                  'text': text,
                  'entities': <Json>[
                    for (final type in ['Bold', 'Italic', 'Underline'])
                      {
                        'offset': 3,
                        'length': 4,
                        'type': {'@type': 'textEntityType$type'},
                      },
                    {
                      'offset': 9,
                      'length': 19,
                      'type': {'@type': 'textEntityTypeUrl'},
                    },
                  ],
                },
                session: s,
                photoChat: 2,
              ),
            ),
          ),
        );
        final label = t.widget<Text>(
          find.descendant(
            of: find.byType(RichMessage),
            matching: find.byType(Text),
          ),
        );
        expect(label.textSpan!.toPlainText(), text);
        final spans = (label.textSpan as TextSpan).children!.cast<TextSpan>();
        expect(spans[1].style!.fontWeight, FontWeight.w800);
        expect(spans[1].style!.fontStyle, FontStyle.italic);
        expect(
          spans[1].style!.decoration!.contains(TextDecoration.underline),
          isTrue,
        );
        expect(spans.last.recognizer, isNotNull);
        expect(label.style!.color, isNotNull);
      }
    },
  );
}
