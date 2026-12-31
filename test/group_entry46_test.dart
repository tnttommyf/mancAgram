import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/group.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final scenario in [
      'confirmed',
      'denied',
      'revoked',
      'unconfirmed',
      'cancel',
    ]) {
      testWidgets('Members and nonmember ban $platform $scenario', (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final s = TestSession()..me = {'id': 1};
        addTearDown(s.events.close);
        final chat = <String, dynamic>{
          'id': -10,
          'title': 'Test Group',
          'type': {'@type': 'chatTypeSupergroup', 'supergroup_id': 10},
          'permissions': <String, dynamic>{},
        };
        final status = <String, dynamic>{
          '@type': 'chatMemberStatusAdministrator',
          'rights': {
            'can_invite_users': true,
            'can_restrict_members': scenario != 'denied',
          },
        };
        var writes = 0, checks = 0;
        bool unbanned = false;
        s.api = Telegram((r) async {
          switch (r['@type']) {
            case 'getChat':
              return chat;
            case 'getChatMessageCounts':
              return {
                'counts': [0, 0, 0, 0, 0, 0],
              };
            case 'getSupergroup':
              return {'status': status, 'member_count': 50};
            case 'getSupergroupFullInfo':
              return {'description': 'About'};
            case 'searchChatMembers':
              return {'members': []};
            case 'getChatMember':
              if (r['member_id']['user_id'] == 1) {
                checks++;
                return {
                  'status': scenario == 'revoked' && checks >= 2
                      ? {'@type': 'chatMemberStatusMember'}
                      : status,
                };
              }
              return {
                'status': !unbanned && writes > 0 && scenario == 'confirmed'
                    ? {
                        '@type': 'chatMemberStatusBanned',
                        'banned_until_date': 0,
                      }
                    : {'@type': 'chatMemberStatusLeft'},
              };
            case 'searchPublicChat':
              expect(r['username'], 'Alex42');
              return {
                'type': {'@type': 'chatTypePrivate', 'user_id': 42},
              };
            case 'getUser':
              expect(r['user_id'], 42);
              return {
                'id': 42,
                'first_name': 'Alex',
                'type': {'@type': 'userTypeRegular'},
              };
            case 'getSupergroupMembers':
              expect(r['filter']['@type'], 'supergroupMembersFilterBanned');
              return {
                'total_count': unbanned ? 0 : 1,
                'members': [
                  if (!unbanned) <String, dynamic>{'member_id': user(42)},
                ],
              };
            case 'setChatMemberStatus':
              expect(r['member_id'], user(42));
              expect(r['status']['@type'], 'chatMemberStatusLeft');
              unbanned = true;
              return {'@type': 'ok'};
            case 'banChatMember':
              expect(r['chat_id'], -10);
              expect(r['member_id'], user(42));
              expect(r['banned_until_date'], 0);
              expect(r['revoke_messages'], false);
              writes++;
              return {'@type': 'ok'};
            default:
              throw StateError('unexpected');
          }
        });
        if (scenario == 'cancel') {
          s.users[42] = {'id': 42, 'first_name': 'Alex'};
        }
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: GroupProfile(s, chat, () {}),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Telegram Stories'), findsNothing);
        expect(find.byIcon(Icons.auto_stories), findsNothing);
        expect(find.textContaining('Group stories'), findsNothing);
        expect(find.text('Öffentliches Gruppendesign'), findsOneWidget);
        await t.ensureVisible(find.text('Members').first);
        await t.pumpAndSettle();
        await t.tap(find.text('Members').first);
        await t.pumpAndSettle();
        expect(find.text('Add members'), findsNWidgets(2));
        if (scenario == 'denied') {
          expect(find.text('Ban from joining'), findsNothing);
          expect(find.text('Permissions'), findsNothing);
          return;
        }
        expect(find.text('Permissions'), findsOneWidget);
        await t.tap(find.text('Ban from joining'));
        await t.pumpAndSettle();
        await t.enterText(
          find.byType(TextField).last,
          scenario == 'cancel'
              ? 'Alex'
              : scenario == 'revoked'
              ? '42'
              : '@Alex42',
        );
        await t.pumpAndSettle();
        await t.tap(
          find.text(scenario == 'cancel' ? 'ID · 42' : 'Check profile'),
        );
        await t.pumpAndSettle();
        expect(writes, 0);
        expect(find.text('Telegram-ID · 42'), findsOneWidget);
        await t.tap(find.text(scenario == 'cancel' ? 'Cancel' : 'Ban user'));
        await t.pumpAndSettle();
        expect(writes, ['confirmed', 'unconfirmed'].contains(scenario) ? 1 : 0);
        expect(
          find.text('Telegram confirmed the ban.'),
          scenario == 'confirmed' ? findsOneWidget : findsNothing,
        );
        if (scenario == 'confirmed') {
          await t.tap(find.text('Members').first);
          await t.pumpAndSettle();
          await t.tap(find.text('Permissions'));
          await t.pumpAndSettle();
          await t.tap(find.text('Removed users'));
          await t.pumpAndSettle();
          await t.tap(find.text('Unban'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          expect(unbanned, isFalse);
          await t.tap(find.text('Unban').last);
          await t.pumpAndSettle();
          expect(unbanned, isTrue);
          expect(find.text('Unban'), findsNothing);
        }
      });
    }
  }
}
