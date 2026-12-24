import 'dart:convert';

import 'package:mancagram/preferences.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/actions.dart' show eventText;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/mentions.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Hide, reorder, restore without deleting folders', () async {
    String saved = '';
    final prefs = Preferences((json) async {
      saved = json;
    }, {});
    prefs.set('hiddenTabs', ['boxing', 'football']);
    prefs.moveVisible(prefs.visibleStrip.indexOf('archive'), 0);
    await prefs.pending;
    final again = Preferences((_) async {}, jsonDecode(saved));
    expect(again.visibleStrip.first, 'archive');
    for (final name in ['boxing', 'football']) {
      expect(again.visibleStrip, isNot(contains(name)));
      expect(again.strip, contains(name));
    }
    again.set('hiddenTabs', []);
    expect(again.visibleStrip, again.strip);
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'Private chat removal explicit per side, cancel, saved chat and membership log $platform',
      (t) async {
        final chat = <String, dynamic>{
          'title': 'Test',
          'type': {'@type': 'chatTypePrivate', 'user_id': 2},
          'can_be_deleted_only_for_self': true,
          'can_be_deleted_for_all_users': true,
        };
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: const Scaffold(body: Text('start')),
          ),
        );
        final c = t.element(find.text('start'));
        expect(
          eventText(c, {
            '@type': 'chatEventMemberJoinedByInviteLink',
            'invite_link': {
              'name': 'Web',
              'invite_link': 'https://t.me/+example',
            },
          }),
          contains('Web · https://t.me/+example'),
        );
        expect(app.canRemoveChat(chat, true, 2), isFalse);
        expect(
          app.canRemoveChat(
            {...chat, 'can_be_deleted_for_all_users': false},
            true,
            1,
          ),
          isFalse,
        );
        for (final choice in <bool?>[true, false, null]) {
          final result = app.chooseRemoval(c, chat, 1);
          await t.pumpAndSettle();
          for (final both in [true, false]) {
            final tile = t.widget<ListTile>(
              find.byKey(ValueKey('delete-chat-$both')),
            );
            expect((tile.title as Text).style!.color, Colors.redAccent);
          }
          if (choice == null) {
            await t.binding.handlePopRoute();
          } else {
            await t.tap(find.byKey(ValueKey('delete-chat-$choice')));
          }
          await t.pumpAndSettle();
          expect(await result, choice);
        }
      },
    );
    testWidgets(
      'Mention list, 161 members, shorter first page and search $platform',
      (t) async {
        final s = TestSession()..me = {'id': 1};
        addTearDown(s.events.close);
        final offsets = <int>[];
        for (int i = 1; i <= 161; i++) {
          s.users[i] = {
            'id': i,
            'first_name': 'Name $i',
            'usernames': {
              'active_usernames': ['member$i'],
            },
          };
        }
        s.api = Telegram((r) async {
          if (r['@type'] != 'getSupergroupMembers') throw StateError('type');
          final start = r['offset'] as int;
          offsets.add(start);
          final search = r['filter']['query'] == 'member161';
          return {
            'total_count': search ? 1 : 161,
            'members': [
              for (
                int i = search ? 161 : start + 1;
                i <= (start == 0 && !search ? 10 : 161);
                i++
              )
                {
                  'member_id': {'user_id': i},
                },
            ],
          };
        });
        final input = EntityInput();
        addTearDown(input.dispose);
        void type(String v) => input.value = TextEditingValue(
          text: v,
          selection: TextSelection.collapsed(offset: v.length),
        );
        type('@');
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(body: Suggestions(s, -3, input, supergroup: 3)),
          ),
        );
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.text('Name 161'), 300, maxScrolls: 60);
        await t.pumpAndSettle();
        expect(offsets, [0, 10]);
        await t.tap(find.text('Name 161'));
        expect(input.text, '@member161 ');
        await t.pumpAndSettle();
        type('@member161');
        await t.pump(const Duration(milliseconds: 200));
        await t.pumpAndSettle();
        expect(offsets, [0, 10, 0]);
        expect(find.text('Name 161'), findsOneWidget);
        expect(find.text('Name 2'), findsNothing);
      },
    );
  }
}
