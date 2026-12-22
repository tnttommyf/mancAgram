import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/admins.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  late TestSession s;
  late Json actor, role;
  late List<Json> writes;
  setUp(() {
    s = TestSession()
      ..me = {'id': 1}
      ..state = 'Ready';
    s.chats[-7] = {
      'id': -7,
      'title': 'Test',
      'type': {'@type': 'chatTypeSupergroup'},
    };
    s.users[1] = {'id': 1, 'first_name': 'OwnerTest'};
    s.users[2] = {'id': 2, 'first_name': 'AdminTest'};
    actor = {'@type': 'chatMemberStatusCreator'};
    role = {
      '@type': 'chatMemberStatusAdministrator',
      'can_be_edited': true,
      'rights': {'can_delete_messages': true, 'can_manage_chat': true},
    };
    writes = [];
    s.api = Telegram((r) async {
      switch (r['@type']) {
        case 'getChatMember':
          return {
            'status': r['member_id']['user_id'] == 1 ? actor : role,
            'tag': 'Team',
          };
        case 'getChatAdministrators':
          return {
            'administrators': <Json>[
              {'user_id': 2, 'custom_title': 'Team'},
              {'user_id': 1, 'is_owner': true},
            ],
          };
        case 'setChatMemberStatus':
          writes.add(r);
          role = r['status'];
          return {'@type': 'ok'};
        case 'setChatMemberTag':
          writes.add(r);
          return {'@type': 'ok'};
        default:
          throw StateError('unexpected');
      }
    });
  });
  tearDown(() async {
    await s.events.close();
  });
  testWidgets('Owner opens actual admin list and demotes without removal', (
    t,
  ) async {
    await t.pumpWidget(MaterialApp(home: Admins(s, -7, true)));
    await t.pumpAndSettle();
    expect(find.text('OwnerTest'), findsOneWidget);
    expect(find.textContaining('Team'), findsOneWidget);
    await t.tap(find.text('AdminTest'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Dismiss administrator'),
      350,
      scrollable: find
          .descendant(
            of: find.byType(AdminEditor),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Dismiss administrator'));
    await t.pumpAndSettle();
    expect(writes, isEmpty);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(writes.single['status']['@type'], 'chatMemberStatusMember');
  });
  test(
    'Promotion, editing and custom title use Telegram status and tag',
    () async {
      final a = AdminService(s, -7);
      role = {'@type': 'chatMemberStatusMember'};
      await a.apply(2, role, {
        'can_manage_chat': true,
        'can_invite_users': true,
      });
      expect(role['@type'], 'chatMemberStatusAdministrator');
      await a.apply(2, role, {
        'can_manage_chat': true,
        'can_invite_users': false,
      });
      expect(role['rights']['can_invite_users'], false);
      await a.title(2, 'Test');
      expect(writes.last['tag'], 'Test');
    },
  );
  test('Cannot edit owner, grant rights not held, overwrite concurrent edits or act after revocation', () async {
    final a = AdminService(s, -7);
    actor = {
      '@type': 'chatMemberStatusAdministrator',
      'rights': {'can_promote_members': true},
    };
    await expectLater(
      a.apply(2, role, {'can_invite_users': true}),
      throwsStateError,
    );
    await expectLater(
      a.apply(2, {...role, 'rights': <String, dynamic>{}}, null),
      throwsStateError,
    );
    final admin = role;
    role = {'@type': 'chatMemberStatusCreator'};
    await expectLater(a.apply(2, role, null), throwsStateError);
    role = admin;
    actor = {'@type': 'chatMemberStatusMember'};
    await expectLater(a.apply(2, role, null), throwsStateError);
    expect(writes, isEmpty);
  });
}
