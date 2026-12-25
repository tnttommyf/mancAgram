import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/global_search.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform assign bot directly in search', (t) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready'
        ..preferences = Preferences((_) async {}, {});
      addTearDown(s.events.close);
      final f = s.preferences.add('Favourites');
      final calls = <String>[];
      s.users[7] = {
        'id': 7,
        'first_name': 'RoseBot',
        'type': {'@type': 'userTypeBot'},
        'usernames': {
          'active_usernames': ['RoseBot'],
        },
      };
      s.api = Telegram((r) async {
        calls.add(r['@type']);
        switch (r['@type']) {
          case 'searchPublicChats':
            return {
              'chat_ids': [7],
            };
          case 'getChat':
            return {
              'id': 7,
              'title': 'RoseBot',
              'positions': [],
              'type': {'@type': 'chatTypePrivate', 'user_id': 7},
            };
          default:
            return {};
        }
      });
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: GlobalLookup(s, initial: 'RoseBot'),
        ),
      );
      await t.pumpAndSettle();
      await t.longPress(find.text('RoseBot').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Add to folder'));
      await t.pumpAndSettle();
      await t.tap(find.text('Favourites'));
      await t.pumpAndSettle();
      expect(s.chatFolders.entries(f).single['id'], 7);
      expect(
        calls.where(
          {'sendMessage', 'openChat', 'addRecentlyFoundChat'}.contains,
        ),
        isEmpty,
      );
    });
  }
}
