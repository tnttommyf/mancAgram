import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/requests.dart';
import 'package:mancagram/invites.dart';
import 'package:mancagram/mentions.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/moderation.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/designs.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Join update handles new, duplicate and cleared states', () {
    final s = TestSession()
      ..me = {'id': 1}
      ..state = 'Ready';
    s.chats[-2] = {'id': -2};
    final events = <int>[];
    Session.onRequest = (s, id, ids) => events.addAll(ids);
    addTearDown(() => Session.onRequest = null);
    final event = {
      '@type': 'updateChatPendingJoinRequests',
      'chat_id': -2,
      'pending_join_requests': {
        'total_count': 2,
        'user_ids': [7, 8],
      },
    };
    s.update(event);
    s.update(event);
    expect(events, [7, 8]);
    s.update({...event, 'pending_join_requests': null});
    expect(s.chats[-2]!['pending_join_requests'], isNull);
    expect(linkOptions('A', true, 5, 15, 100)['member_limit'], 0);
    expect(linkOptions('A', false, 5, 30, 100)['expiration_date'], 1900);
  });
  for (final role in ['Creator', 'Administrator', 'Member']) {
    testWidgets('Join requests by permission $role', (t) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      s.chats[-2] = {'id': -2, 'title': 'Test'};
      final pending = [7, 8];
      final calls = <Json>[];
      for (final id in pending) {
        s.users[id] = {
          'id': id,
          'first_name': 'Test$id',
          'usernames': {
            'active_usernames': ['member$id'],
          },
        };
      }
      s.api = Telegram((r) async {
        calls.add(r);
        switch (r['@type']) {
          case 'getChatMember':
            return {
              'status': {
                '@type': 'chatMemberStatus$role',
                'rights': {'can_invite_users': true},
              },
            };
          case 'getChatJoinRequests':
            return {
              'total_count': pending.length,
              'requests': <Json>[
                for (final uid in pending) {'user_id': uid, 'date': 1700000000},
              ],
            };
          case 'processChatJoinRequest':
            pending.remove(r['user_id']);
            return {'@type': 'ok'};
          default:
            throw StateError('Unexpected');
        }
      });
      await t.pumpWidget(MaterialApp(home: Requests(s, -2, '')));
      await t.pumpAndSettle();
      if (role == 'Member') {
        expect(calls.length, 1);
        expect(find.byType(Checkbox), findsNothing);
        return;
      }
      expect(find.text('Test7'), findsOneWidget);
      expect(find.textContaining('@member8'), findsOneWidget);
      await t.tap(find.byType(Checkbox).first);
      await t.pumpAndSettle();
      await t.tap(find.byType(Checkbox).last);
      await t.pumpAndSettle();
      await t.tap(find.text(role == 'Creator' ? 'Approve' : 'Decline').first);
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(pending, isEmpty);
      expect(
        calls
            .where((r) => r['@type'] == 'processChatJoinRequest')
            .map((r) => r['approve']),
        [role == 'Creator', role == 'Creator'],
      );
      expect(s.chats[-2]!['pending_join_requests']['total_count'], 0);
    });
  }
  testWidgets('Delete alone never kicks, reports or blocks', (t) async {
    final s = TestSession()..me = {'id': 1};
    final calls = <String>[];
    s.api = Telegram((r) async {
      calls.add(r['@type']);
      return {
        'can_be_deleted_for_all_users': true,
        'can_report_supergroup_spam': true,
        'status': {
          '@type': r['member_id']?['user_id'] == 1
              ? 'chatMemberStatusCreator'
              : 'chatMemberStatusMember',
        },
      };
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => removeMessages(
                c,
                s,
                {
                  'id': -1,
                  'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 5},
                },
                [
                  {'id': 1, 'sender_id': user(7), 'is_outgoing': false},
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    expect(t.widgetList<Checkbox>(find.byType(Checkbox)).map((v) => v.value), [
      false,
      false,
      false,
    ]);
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(calls, [
      'getMessageProperties',
      'getChatMember',
      'getChatMember',
      'deleteMessages',
    ]);
  });
  test('Unambiguous mentions, including UTF16, and no plain name matching', () {
    final c = EntityInput()..text = '🔥 /bot @to';
    c.insertMember(8, 11, {'id': 7, 'first_name': 'Example'});
    expect(c.text, '🔥 /bot Example ');
    expect(
      mentioned(
        {
          'content': {
            'text': {'text': c.text, 'entities': c.entities},
          },
        },
        {'id': 7},
      ),
      true,
    );
    c.text = '🔥 /bot Changed ';
    expect(c.entities, isEmpty);
    expect(
      mentioned(
        {
          'content': {
            'text': {'text': 'Example'},
          },
        },
        {'id': 7},
      ),
      false,
    );
  });
  test('Room overrides stay local and reset without global change', () {
    final p = Preferences((_) async {}, {});
    p.set('wallpaper', 'A');
    p.forChat(3).set('wallpaper', 'B');
    p.forChat(3).set('bubble', 'Classic');
    expect(p.forChat(3).options['wallpaper'], 'B');
    expect(p.forChat(4).options['wallpaper'], 'A');
    p.resetChat(3);
    expect(p.options['wallpaper'], 'A');
    expect(p.forChat(3).options['bubble'], isNull);
  });
  testWidgets(
    'All supplied portraits and controls in both finishes and scales',
    (t) async {
      final s = TestSession()..me = {'id': 1, 'first_name': 'Test'};
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final p = s.preferences;
      for (final size in [const Size(320, 640), const Size(430, 932)]) {
        t.view.physicalSize = size;
        for (final soft in [true, false]) {
          p.options['soft'] = soft;
          for (final percent in [80, 100, 150]) {
            p.options['displayScale'] = percent;
            await t.pumpWidget(
              MaterialApp(
                theme: p.theme(Brightness.dark),
                builder: (_, child) => DisplayScale(p, Finish.from(p, child!)),
                home: DisplayOptions(s),
              ),
            );
            await t.pumpAndSettle();
            expect(t.takeException(), isNull);
          }
          for (final skin in specialSkins.where((skin) => skin.portrait)) {
            await t.pumpWidget(
              MaterialApp(home: Finish.from(p, SceneArt(skin, p))),
            );
            await t.pumpAndSettle();
            expect(t.getSize(find.byType(SceneArt)), size);
            expect(t.takeException(), isNull);
          }
        }
      }
    },
  );
}
