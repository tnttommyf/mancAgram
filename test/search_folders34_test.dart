import "dart:async";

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
    testWidgets('$platform local first, deduplicate and drop stale replies', (
      t,
    ) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      final slow = Completer<Json>();
      for (final id in [2, 3, 4]) {
        s.users[id] = {
          'id': id,
          'usernames': {
            'active_usernames': ['rose$id'],
          },
          'type': {'@type': 'userTypeRegular'},
        };
        s.chats[id] = {
          'id': id,
          'title': 'Entry $id',
          'type': {'@type': 'chatTypePrivate', 'user_id': id},
          'positions': [
            if (id == 2)
              {
                'list': {'@type': 'chatListArchive'},
                'order': '42',
              },
          ],
        };
      }
      s.api = Telegram((r) async {
        if (r['@type'] == 'searchPublicChats') {
          if (r['query'] == 'ro') return slow.future;
          return {
            'chat_ids': [3, 2, 2],
          };
        }
        return {};
      });
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: platform),
          home: GlobalLookup(s, initial: 'ro'),
        ),
      );
      await t.pump();
      expect(find.text('MY CHATS'), findsOneWidget);
      expect(find.text('Entry 2'), findsOneWidget);
      expect(find.text('Entry 3'), findsNothing);
      await t.enterText(find.byType(TextField).first, '@Rose');
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      slow.complete({
        'chat_ids': [4],
      });
      await t.pumpAndSettle();
      expect(find.text('Entry 2'), findsOneWidget);
      expect(find.text('Entry 4'), findsNothing);
      expect(
        t.getTopLeft(find.text('Entry 2')).dy,
        lessThan(t.getTopLeft(find.text('GLOBAL SEARCH')).dy),
      );
      expect(find.text('Entry 3'), findsOneWidget);
      await t.longPress(find.text('Entry 2'));
      await t.pumpAndSettle();
      expect(find.text('Add to folder'), findsOneWidget);
    });
  }
}
