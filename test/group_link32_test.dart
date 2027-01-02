import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/actions.dart';
import 'package:mancagram/group.dart';
import 'package:mancagram/invites.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final role in [
      'Creator',
      'Administrator',
      'RestrictedAdmin',
      'Member',
    ]) {
      testWidgets(
        'Group link visibility, lifetime, user limit and current rights $role $platform',
        (t) async {
          t.view.physicalSize = const Size(375, 812);
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.reset);
          final s = TestSession()..me = {'id': 1};
          addTearDown(s.events.close);
          final chat = <String, dynamic>{
            'id': -10,
            'title': 'Test Group',
            'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 10},
            'permissions': {'can_invite_users': true},
          };
          final status = <String, dynamic>{
            '@type':
                'chatMemberStatus${role == "RestrictedAdmin" ? "Administrator" : role}',
            'rights': {'can_invite_users': role != 'RestrictedAdmin'},
          };
          final created = <Json>[];
          bool revoked = false;
          s.api = Telegram((r) async {
            switch (r['@type']) {
              case 'getChatInviteLinks':
                return {'invite_links': <Json>[], 'total_count': 0};
              case 'getSupergroup':
                return {'status': status, 'member_count': 50};
              case 'getSupergroupFullInfo':
                return {'description': 'Test'};
              case 'searchChatMembers':
                return {'members': []};
              case 'getChatMember':
                return {
                  'status': revoked
                      ? {'@type': 'chatMemberStatusMember'}
                      : status,
                };
              case 'createChatInviteLink':
                created.add(r);
                return {'invite_link': 'https://t.me/+example'};
              default:
                throw StateError('unexpected');
            }
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              home: GroupProfile(s, chat, () {}),
            ),
          );
          await t.pumpAndSettle();
          if (role == 'Member') {
            expect(find.byIcon(Icons.edit_outlined), findsNothing);
            expect(find.text('Create link'), findsNothing);
            return;
          }
          await t.tap(find.byIcon(Icons.edit_outlined));
          await t.pumpAndSettle();
          if (role == 'RestrictedAdmin') {
            expect(find.text('Create link'), findsNothing);
            return;
          }
          expect(find.text('Create link'), findsNothing);
          await t.ensureVisible(find.text('Invite links'));
          await t.pumpAndSettle();
          await t.tap(find.text('Invite links'));
          await t.pumpAndSettle();
          for (final minutes in [30, 60, 300, 0, -1]) {
            await t.ensureVisible(find.text('Create new link'));
            await t.pumpAndSettle();
            await t.tap(find.text('Create new link'));
            await t.pumpAndSettle();
            expect(find.byType(CreateGroupLink), findsOneWidget);
            await t.enterText(find.byType(TextFormField), ' Cinema ');
            if (minutes > 0) {
              await t.tap(find.byKey(const ValueKey('single-invite')));
              await t.pumpAndSettle();
              final choice = find.byKey(ValueKey('expiry-$minutes'));
              await t.ensureVisible(choice);
              await t.pumpAndSettle();
              await t.tap(choice);
              await t.pumpAndSettle();
            }
            revoked = minutes == -1;
            final before = DateTime.now().millisecondsSinceEpoch ~/ 1000;
            await t.tap(find.byKey(const ValueKey('create-invite')));
            await t.pumpAndSettle();
            if (revoked) {
              expect(created.length, 4);
              expect(find.text('Invite permission required'), findsOneWidget);
              break;
            }
            expect(created.last['member_limit'], minutes > 0 ? 1 : 0);
            expect(created.last['chat_id'], -10);
            expect(created.last['name'], 'Cinema');
            expect(
              created.last['expiration_date'],
              minutes == 0
                  ? equals(0)
                  : inInclusiveRange(
                      before + minutes * 60,
                      before + minutes * 60 + 2,
                    ),
            );
            expect(find.text('https://t.me/+example'), findsOneWidget);
            await t.tap(find.text('Done'));
            await t.pumpAndSettle();
          }
        },
      );
    }
  }
  testWidgets(
    'Log resolves missing name once per link, respecting Telegram denial',
    (t) async {
      final s = TestSession()..me = {'id': 1};
      addTearDown(s.events.close);
      final calls = <String>[];
      s.users[2] = {'id': 2, 'first_name': 'Alex'};
      s.api = Telegram((r) async {
        if (r['@type'] == 'getChatEventLog') {
          return {
            'events': [
              for (int i = 1; i <= 3; i++)
                {
                  'id': '$i',
                  'date': 100,
                  'member_id': user(2),
                  'action': {
                    '@type': 'chatEventMemberJoinedByInviteLink',
                    'invite_link': {
                      'invite_link': i == 3 ? 'private' : 'example',
                    },
                  },
                },
            ],
          };
        }
        calls.add(r['invite_link']);
        if (r['invite_link'] == 'private') throw StateError('denied');
        return {'name': 'Cinema', 'invite_link': 'example'};
      });
      await t.pumpWidget(MaterialApp(home: EventLog(s, -10,now:()=>110)));
      await t.pumpAndSettle();
      expect(calls, ['private', 'example']);
      expect(t.getTopLeft(find.textContaining('joined · private',findRichText:true)).dy,
        greaterThan(t.getTopLeft(find.textContaining('Cinema · example',findRichText:true).first).dy));
      expect(
        find.textContaining('Cinema · example', findRichText: true),
        findsNWidgets(2),
      );
      expect(
        find.textContaining('joined · private', findRichText: true),
        findsOneWidget,
      );
    },
  );
}
