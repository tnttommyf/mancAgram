import 'package:mancagram/appearance.dart';
import 'package:mancagram/group.dart' show GroupProfile;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/chat_options.dart';
import 'package:mancagram/composer.dart' show Picker;
import 'package:mancagram/main.dart' show MemberSearch;
import 'package:mancagram/media_lock.dart';
import 'package:mancagram/media_selection.dart';
import 'package:mancagram/people.dart';
import 'package:mancagram/profile_rules.dart';
import 'package:mancagram/portrait_swipe.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart' show StickerTile;

import 'room_test.dart' show TestSession;

void main() {
  test('Telegram invitation limits keep all unique IDs in selection order', () {
    final ids = List.generate(103, (i) => i + 1).toSet();
    for (final channel in [false, true]) {
      final batches = invitationBatches(ids, channel: channel);
      expect(
        batches.map((e) => e.length),
        channel ? [100, 3] : [20, 20, 20, 20, 20, 3],
      );
      expect(batches.expand((e) => e), orderedEquals(ids));
    }
  });
  test('Group permission log restores only previously allowed media', () async {
    final s = TestSession();
    addTearDown(s.events.close);
    final old = <String, dynamic>{
      'can_send_basic_messages': true,
      'can_send_photos': true,
      'can_send_other_messages': false,
      'can_send_videos': true,
    };
    final current = {...old, 'can_send_photos': false};
    s.api = Telegram((r) async {
      expect(r['chat_id'], -2);
      return {
        'events': [
          {
            'action': {
              '@type': 'chatEventPermissionsChanged',
              'old_permissions': old,
              'new_permissions': current,
            },
          },
        ],
      };
    });
    expect(mediaClosed(current), true);
    final restore = await previousMedia(s, -2);
    expect(restore, {
      'can_send_photos': true,
      'can_send_other_messages': false,
    });
    expect({...current, ...restore!}, old);
  });
  test('Bio excludes chat members before allow-all, birthday denies all other users', () {
    expect(visibilityRules(true, {-1, -2}), [
      {
        '@type': 'userPrivacySettingRuleRestrictChatMembers',
        'chat_ids': [-1, -2],
      },
      {'@type': 'userPrivacySettingRuleAllowAll'},
    ]);
    expect(visibilityRules(false, {42}), [
      {
        '@type': 'userPrivacySettingRuleAllowUsers',
        'user_ids': [42],
      },
      {'@type': 'userPrivacySettingRuleRestrictAll'},
    ]);
  });
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    Widget app(Widget body) => MaterialApp(
      theme: ThemeData(platform: os),
      home: Scaffold(body: SafeArea(child: body)),
    );
    TestSession session() {
      final s = TestSession()
        ..me = {'id': 1}
        ..identified = true;
      addTearDown(s.events.close);
      s.chats[-2] = {
        'id': -2,
        'title': 'Test',
        'type': {'@type': 'chatTypeBasicGroup'},
      };
      s.users[2] = {
        'id': 2,
        'first_name': 'Alina',
        'usernames': {
          'active_usernames': ['example'],
        },
      };
      s.users[3] = {'id': 3, 'first_name': 'Ben'};
      return s;
    }

    for (final bio in [true, false]) {
      testWidgets('$os privacy rule roundtrip bio=$bio', (t) async {
        final s = session();
        var rules = visibilityRules(bio, {});
        var writes = 0, reads = 0;
        s.api = Telegram((r) async {
          switch (r['@type']) {
            case 'getContacts':
              return {
                'user_ids': [2],
              };
            case 'getUserPrivacySettingRules':
              reads++;
              return {'rules': rules};
            case 'setUserPrivacySettingRules':
              expect(
                r['setting']['@type'],
                bio
                    ? 'userPrivacySettingShowBio'
                    : 'userPrivacySettingShowBirthdate',
              );
              writes++;
              rules = (r['rules']['rules'] as List).cast<Json>();
              return {};
            default:
              throw StateError(r['@type']);
          }
        });
        await t.pumpWidget(
          app(
            Builder(
              builder: (c) => TextButton(
                onPressed: () => profileRules(c, s, bio),
                child: const Text('Rules'),
              ),
            ),
          ),
        );
        await t.tap(find.text('Rules'));
        await t.pumpAndSettle();
        await t.tap(find.text(bio ? 'Exclude groups' : 'Selected people'));
        await t.pumpAndSettle();
        await t.tap(find.text(bio ? 'Test' : 'Alina'));
        await t.pumpAndSettle();
        await t.tap(find.byIcon(Icons.check));
        await t.pumpAndSettle();
        expect(writes, 0);
        await t.tap(find.text('Save'));
        await t.pumpAndSettle();
        expect(writes, 1);
        expect(reads, 3);
        expect(rules, visibilityRules(bio, {bio ? -2 : 2}));
      });
    }
    testWidgets('$os group media lock saves and restores mixed permissions', (
      t,
    ) async {
      final s = session();
      final chat = s.chats[-2]!;
      final status = {'@type': 'chatMemberStatusCreator'};
      final original = <String, dynamic>{
        '@type': 'chatPermissions',
        'can_send_basic_messages': true,
        'can_send_photos': true,
        'can_send_other_messages': false,
        'can_send_videos': true,
      };
      chat['permissions'] = original;
      chat['type'] = {'@type': 'chatTypeSupergroup', 'supergroup_id': 1};
      var writes = 0;
      s.api = Telegram((r) async {
        switch (r['@type']) {
          case 'getChat':
            return chat;
          case 'getChatMessageCounts':
            return {
              'counts': [0, 0, 0, 0, 0, 0],
            };
          case 'getSupergroup':
          case 'getChatMember':
            return {'status': status, 'member_count': 3};
          case 'getSupergroupFullInfo':
            return {'description': 'About'};
          case 'searchChatMembers':
            return {'members': []};
          case 'getChatEventLog':
            return {'events': []};
          case 'setChatPermissions':
            expect(r['chat_id'], -2);
            chat['permissions'] = r['permissions'];
            writes++;
            return {};
          default:
            throw StateError(r['@type']);
        }
      });
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.dark).copyWith(platform: os),
          home: GroupProfile(s, chat, () {}),
        ),
      );
      await t.pumpAndSettle();
      for (final lock in [true, false]) {
        await t.ensureVisible(find.text('Members').first);
        await t.pumpAndSettle();
        await t.tap(find.text('Members').first);
        await t.pumpAndSettle();
        await t.tap(find.text('Permissions'));
        await t.pumpAndSettle();
        await t.tap(find.text('Temporary media lock'));
        await t.pumpAndSettle();
        await t.drag(find.text('Temporary media lock'), const Offset(0, -320));
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Save').last);
        await t.pumpAndSettle();
        await t.tap(find.text('Save').last);
        await t.pumpAndSettle();
        expect(chat['permissions'], {...original, 'can_send_photos': !lock});
      }
      expect(writes, 2);
    });
    testWidgets('$os group members select by ID and query older messages', (
      t,
    ) async {
      final s = session();
      final requests = <String>[];
      s.api = Telegram((r) async {
        requests.add(r['@type']);
        switch (r['@type']) {
          case 'getMe':
            return s.me!;
          case 'getChat':
            return s.chats[-2]!;
          case 'getChatMember':
            return {
              'status': {'@type': 'chatMemberStatusAdministrator'},
            };
          case 'searchChatMembers':
            return {
              'members': [
                for (final n in [3, 2, 2]) {'member_id': user(n)},
              ],
            };
          case 'searchChatMessages':
            expect(r['sender_id'], user(2));
            expect(r['chat_id'], -2);
            return {
              'messages': <Json>[],
              'next_from_message_id': r['from_message_id'] == 0 ? 11 : 0,
            };
          default:
            throw StateError('unexpected');
        }
      });
      await t.pumpWidget(app(MemberSearch(s, -2)));
      await t.pumpAndSettle();
      expect(find.text('Alina'), findsOneWidget);
      expect(find.text('@example'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Ben')).dy,
        greaterThan(t.getTopLeft(find.text('Alina')).dy),
      );
      await t.tap(find.text('Alina'));
      await t.pumpAndSettle();
      await t.tap(find.text('More results'));
      await t.pumpAndSettle();
      expect(requests.where((e) => e == 'searchChatMessages'), hasLength(2));
      expect(requests.contains('searchPublicChat'), false);
    });
    testWidgets('$os private chats and contacts deduplicate, multi selection', (
      t,
    ) async {
      final s = session();
      s.chats[2] = {
        'id': 2,
        'type': {'@type': 'chatTypePrivate', 'user_id': 2},
      };
      s.api = Telegram(
        (r) async => {
          'user_ids': [2, 3],
        },
      );
      Set<int>? chosen;
      await t.pumpWidget(
        app(
          Builder(
            builder: (c) => TextButton(
              onPressed: () async {
                chosen = await people(c, s, 'People');
              },
              child: const Text('Choose'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Choose'));
      await t.pumpAndSettle();
      expect(find.text('Alina'), findsOneWidget);
      await t.tap(find.text('Ben'));
      await t.tap(find.text('Private chats'));
      await t.pumpAndSettle();
      expect(find.text('Ben'), findsNothing);
      await t.tap(find.text('Alina'));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.check));
      await t.pumpAndSettle();
      expect(chosen, {2, 3});
    });
    testWidgets('$os group menu only offers chat actions', (t) async {
      final s = session();
      s.api = Telegram((r) async => {});
      await t.pumpWidget(app(const Text('Anchor')));
      chatDropdown(
        t.element(find.text('Anchor')),
        s,
        s.chats[-2]!,
        true,
        translation: () {},
        searchChat: () {},
      );
      await t.pumpAndSettle();
      for (final name in [
        'Search members',
        'Search chat',
        'Translation',
        'Sprachchat starten',
        'Mute',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      for (final name in [
        'Design',
        'Change chat design',
        'Chat bubbles',
        'Notification sound',
        'Reset to defaults',
      ]) {
        expect(find.text(name), findsNothing);
      }
      await t.tapAt(const Offset(700, 500));
      await t.pumpAndSettle();
    });
    testWidgets(
      '$os all pages, counts, mixed permissions and explicit cancellation',
      (t) async {
        final s = session();
        int deletes = 0, reads = 0;
        s.api = Telegram((r) async {
          switch (r['@type']) {
            case 'getChatMessageCounts':
              reads++;
              return {
                'counts': [54, 0, 1, 2, -1, 7],
              };
            case 'searchChatMessages':
              return {
                'messages': [
                  for (final n
                      in r['from_message_id'] == 0 ? [55, 54] : [54, 2])
                    {'chat_id': -2, 'id': n},
                ],
                'next_from_message_id': r['from_message_id'] == 0 ? 54 : 0,
              };
            case 'getMessageProperties':
              return {
                'can_be_deleted_only_for_self': true,
                'can_be_deleted_for_all_users': r['message_id'] != 2,
              };
            case 'deleteMessages':
              expect(r['revoke'], false);
              expect(r['message_ids'], [55, 54, 2]);
              deletes++;
              return {};
            default:
              throw StateError('unexpected');
          }
        });
        late StateSetter draw;
        final m = MediaSelection(s, groupFilters, () => draw(() {}), () {});
        addTearDown(m.dispose);
        await t.pumpWidget(
          app(
            StatefulBuilder(
              builder: (c, redraw) {
                draw = redraw;
                return Column(
                  children: [
                    m.bar(c, 'PhotoAndVideo'),
                    m.item({'id': 55}, const Text('media')),
                  ],
                );
              },
            ),
          ),
        );
        m.attach(-2);
        await t.pumpAndSettle();
        expect(m.counts['PhotoAndVideo'], '≈54');
        expect(m.counts['Url'], '–');
        s.events.add({
          '@type': 'updateNewMessage',
          'message': {'chat_id': -2},
        });
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(reads, 2);
        await t.longPress(find.text('media'));
        await t.pumpAndSettle();
        await t.tap(find.text('Select all'));
        await t.pumpAndSettle();
        expect(m.selected, {55, 54, 2});
        for (final name in ['Cancel', 'Only for me']) {
          await t.tap(find.byIcon(Icons.delete_outline));
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
          expect(deletes, 0);
          expect(find.text('For everyone'), findsNothing);
          await t.tap(find.text(name));
          await t.pumpAndSettle();
        }
        expect(deletes, 1);
      },
    );
    testWidgets('$os swipe header expands and collapses without phone number', (
      t,
    ) async {
      final s = session();
      s.api = Telegram((r) async => {});
      await t.pumpWidget(
        app(
          ListView(
            children: [
              PortraitSwipe(
                s,
                s.users[2]!,
                'example',
                const SizedBox(height: 150, child: Text('portrait')),
              ),
            ],
          ),
        ),
      );
      await t.drag(find.text('portrait'), const Offset(0, 100));
      await t.pumpAndSettle();
      expect(find.text('ID: 2'), findsOneWidget);
      expect(find.text('@example'), findsOneWidget);
      expect(find.text('Public photo'), findsNothing);
      await t.dragFrom(const Offset(220, 280), const Offset(0, -120));
      await t.pumpAndSettle();
      expect(find.text('portrait'), findsOneWidget);
    });
    testWidgets('$os five sticker columns across full width', (t) async {
      final s = session();
      s.preferences.options['lastMediaTab'] = 1;
      s.api = Telegram(
        (r) async => {
          'sets': <Json>[],
          'stickers': <Json>[
            if (r['@type'] == 'getFavoriteStickers')
              for (int i = 1; i <= 10; i++)
                {
                  'sticker': {'id': i},
                  'format': {'@type': 'stickerFormatWebp'},
                  'width': 200,
                  'height': 100,
                },
          ],
        },
      );
      await t.pumpWidget(
        app(Picker(s, 1, true, (_) {}, (_) {}, () {}, false, search: (_) {})),
      );
      await t.pumpAndSettle();
      final tiles = find.byType(StickerTile);
      expect(tiles.evaluate().length, greaterThanOrEqualTo(5));
      expect(t.getCenter(tiles.at(0)).dy, t.getCenter(tiles.at(4)).dy);
      expect(
        t.getCenter(tiles.at(5)).dy,
        greaterThan(t.getCenter(tiles.at(0)).dy),
      );
    });
  }
}
