import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final key in ['all', 'archive', 'private', 'telegram-15', 'custom']) {
    for (final id in [42, -23, -1001234567890]) {
      test(
        'Remove pin $id in $key and preserve unrelated pins and membership',
        () async {
          final session = TestSession();
          addTearDown(session.events.close);
          String data = '';
          final prefs = session.preferences = Preferences((json) async {
            data = json;
          }, {});
          final f =
              prefs.folders.where((e) => e.key == key).firstOrNull ??
              Folder(key, 'Test');
          if (!prefs.folders.contains(f)) prefs.folders.add(f);
          f.pins.addAll([4, id, 7]);
          f.members.addAll([4, id, 7, 9]);
          final other = prefs.add('Other')..pins.add(id);
          final server = [4, 55, id, 7];
          final list = switch (key) {
            'all' => {'@type': 'chatListMain'},
            'archive' => {'@type': 'chatListArchive'},
            'telegram-15' => {'@type': 'chatListFolder', 'chat_folder_id': 15},
            _ => null,
          };
          session.api = Telegram((r) async {
            if (list == null) fail('Local folders must remain local');
            switch (r['@type']) {
              case 'getChatFolder':
                expect(r['chat_folder_id'], 15);
                return {
                  'pinned_chat_ids': [...server],
                };
              case 'getChat':
                expect(r['chat_id'], id);
                return {
                  'positions': [
                    {'list': list, 'is_pinned': server.contains(id)},
                  ],
                };
              case 'toggleChatIsPinned':
                expect(r['chat_list'], list);
                expect(r['is_pinned'], isFalse);
                expect(r['chat_id'], id);
                server.remove(id);
                return {'@type': 'ok'};
              default:
                fail('Unexpected request');
            }
          });
          await session.chatFolders.unpin(f, id);
          expect(server, list == null ? [4, 55, id, 7] : [4, 55, 7]);
          expect(other.pins, [id]);
          final restored = Preferences(
            (_) async {},
            jsonDecode(data),
          ).folders.firstWhere((e) => e.key == key);
          expect(restored.pins, [4, 7]);
          expect(restored.members, [4, id, 7, 9]);
          expect(
            restored
                .collect([
                  for (final n in [id, 4, 7, 9])
                    {
                      'id': n,
                      'last_message': {'date': n == 9 ? 3 : 1},
                    },
                ], preselected: true)
                .map((e) => e['id']),
            [4, 7, 9, id],
          );
        },
      );
    }
  }
  test(
    'Build 52 pin stored only locally is removable without a remote write',
    () async {
      final s = TestSession();
      addTearDown(s.events.close);
      final f = s.preferences.folders.first..pins.add(42);
      s.api = Telegram((r) async {
        expect(r['@type'], 'getChat');
        return {
          'positions': [
            {
              'list': {'@type': 'chatListMain'},
              'is_pinned': false,
            },
            {
              'list': {'@type': 'chatListFolder', 'chat_folder_id': 7},
              'is_pinned': true,
            },
          ],
        };
      });
      await s.chatFolders.unpin(f, 42);
      expect(f.pins, isEmpty);
    },
  );
  for (final reject in [false, true]) {
    test(
      'Unconfirmed or rejected Telegram unpin preserves state $reject',
      () async {
        final s = TestSession();
        addTearDown(s.events.close);
        final f = Folder('telegram-5', 'Group', pins: [-7, 1]);
        s.preferences.folders.add(f);
        s.api = Telegram(
          (r) async => r['@type'] == 'getChatFolder'
              ? {
                  'pinned_chat_ids': [-7, 1],
                }
              : {
                  '@type': reject ? 'error' : 'ok',
                  if (reject) 'message': 'DENIED',
                },
        );
        await expectLater(s.chatFolders.unpin(f, -7), throwsStateError);
        expect(f.pins, [-7, 1]);
        expect(s.chatFolders.sorting(f), false);
      },
    );
  }
}
