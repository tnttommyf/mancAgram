import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/folder_picker.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform persists explicit membership outside the main chat list',
      (t) async {
        String disk = '';
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready'
          ..preferences = Preferences((json) async {
            disk = json;
          }, {});
        addTearDown(s.events.close);
        final folder = s.preferences.add('Favourites');
        final order = s.preferences.strip;
        final items = <Json>[
          for (final id in [2, 3, -4, -5])
            {
              'id': id,
              'unread_count': 3,
              'title': 'Entry $id',
              'type': id > 0
                  ? {'@type': 'chatTypePrivate', 'user_id': id}
                  : {
                      '@type': 'chatTypeSupergroup',
                      'is_channel': id == -5,
                      'supergroup_id': -id,
                    },
              'positions': [
                if (id == 2)
                  {
                    'list': {'@type': 'chatListArchive'},
                    'order': '42',
                  },
              ],
            },
        ];
        s.users[3] = {
          'id': 3,
          'type': {'@type': 'userTypeBot'},
        };
        for (final chat in items) {
          await t.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Builder(
                builder: (c) => Scaffold(
                  body: TextButton(
                    onPressed: () => showFolderPicker(c, s, chat),
                    child: const Text('Choose'),
                  ),
                ),
              ),
            ),
          );
          await t.tap(find.text('Choose'));
          await t.pumpAndSettle();
          await t.tap(find.text('Favourites'));
          await t.pumpAndSettle();
          expect(find.byIcon(Icons.check_circle), findsOneWidget);
          expect(
            s.chatFolders.entries(folder).map((c) => c['id']),
            contains(chat['id']),
          );
          await t.tap(find.text('Done'));
          await t.pumpAndSettle();
        }
        folder.togglePin(-4);
        s.preferences.changed();
        await s.chatFolders.setMembership(folder, items.first, false);
        expect(s.chatFolders.entries(folder).length, 3);
        await s.chatFolders.setMembership(folder, items.first, true);
        await s.preferences.pending;
        s.preferences = Preferences((_) async {}, jsonDecode(disk));
        final restored = s.preferences.folders.singleWhere(
          (f) => f.title == 'Favourites',
        );
        expect(s.preferences.strip, order);
        expect(s.chatFolders.entries(restored).first['id'], -4);
        expect(
          s.chatFolders
              .entries(restored)
              .fold<int>(0, (n, c) => n + (c['unread_count'] as int)),
          12,
        );
        expect(s.visible(false, ''), isEmpty);
        expect(s.visible(true, '').single['id'], 2);
      },
    );
  }
  test(
    'TDLib folder uses server IDs, confirmed add, denial and selective removal',
    () async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready'
        ..identified = true;
      addTearDown(s.events.close);
      final Json chat = {
        'id': 8,
        'title': 'Sample',
        'positions': [],
        'type': {'@type': 'chatTypePrivate', 'user_id': 8},
      };
      s.chats[8] = chat;
      var allowed = false;
      Json state = {
        'name': {
          'text': {'text': 'Existing'},
        },
        'included_chat_ids': [7],
        'pinned_chat_ids': [9],
        'include_bots': true,
        'excluded_chat_ids': [4],
      };
      s.api = Telegram((r) async {
        switch (r['@type']) {
          case 'getChatFolder':
            return state;
          case 'getChatListsToAddChat':
            return {
              'chat_lists': [
                if (allowed)
                  <String, dynamic>{
                    '@type': 'chatListFolder',
                    'chat_folder_id': 11,
                  },
              ],
            };
          case 'addChatToList':
            expect(r['chat_list']['chat_folder_id'], 11);
            state['included_chat_ids'] = [7, 8];
            return {'@type': 'ok'};
          case 'editChatFolder':
            state = r['folder'];
            return {'id': 11};
          default:
            return {};
        }
      });
      s.update({
        '@type': 'updateChatFolders',
        'chat_folders': [
          <String, dynamic>{'id': 11, 'name': state['name']},
        ],
      });
      await Future<void>.delayed(Duration.zero);
      final f = s.preferences.folders.singleWhere((f) => f.telegramId == 11);
      await expectLater(
        s.chatFolders.setMembership(f, chat, true),
        throwsStateError,
      );
      expect(f.members, isNot(contains(8)));
      allowed = true;
      await s.chatFolders.setMembership(f, chat, true);
      expect(s.chatFolders.entries(f).single['id'], 8);
      await s.chatFolders.setMembership(f, chat, false);
      expect(state['excluded_chat_ids'], [4, 8]);
      expect(state['included_chat_ids'], [7]);
      expect(state['pinned_chat_ids'], [9]);
      expect(s.chatFolders.entries(f), isEmpty);
    },
  );
}
