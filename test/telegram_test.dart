import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final copy in [false, true]) {
    test('protected source blocks all destinations copy=$copy', () async {
      final requests = <Json>[];
      final api = Telegram((r) async {
        requests.add(r);
        return {'has_protected_content': true};
      });
      await expectLater(api.forward(1, 2, [5], copy: copy), throwsStateError);
      expect(requests.single['@type'], 'getChat');
    });
  }
  test('denied message stops whole batch', () async {
    final api = Telegram(
      (r) async => switch (r['@type']) {
        'getChat' => {'has_protected_content': false},
        'getMessageProperties' => {'can_be_forwarded': r['message_id'] == 2},
        _ => throw Exception('unexpected send'),
      },
    );
    await expectLater(api.forward(1, 2, [2, 3]), throwsStateError);
  });
  test('admin search rejects unrelated messages', () async {
    final api = Telegram(
      (r) async => switch (r['@type']) {
        'getChat' => {
          'type': {'@type': 'chatTypeBasicGroup'},
        },
        'getMe' => {'id': 7},
        'getChatMember' => {
          'status': {'@type': 'chatMemberStatusAdministrator'},
        },
        'searchChatMessages' => {
          'messages': [
            for (final id in [1, 2])
              for (final uid in [3, 4]) {'chat_id': id, 'sender_id': user(uid)},
          ],
        },
        _ => throw Exception(),
      },
    );
    final page = await api.memberMessages(1, '3');
    expect(page['messages'], [
      {'chat_id': 1, 'sender_id': user(3)},
    ]);
  });
  test('no search for members', () async {
    final api = Telegram(
      (r) async => switch (r['@type']) {
        'getChat' => {
          'type': {'@type': 'chatTypeBasicGroup'},
        },
        'getMe' => {'id': 7},
        'getChatMember' => {
          'status': {'@type': 'chatMemberStatusMember'},
        },
        _ => throw Exception(),
      },
    );
    await expectLater(api.memberMessages(1, '3'), throwsStateError);
  });

  test('Recheck administrator rights before fetching another page', () async {
    var admin = true;
    var searches = 0;
    final api = Telegram((r) async {
      switch (r['@type']) {
        case 'getChat':
          return {
            'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
          };
        case 'getMe':
          return {'id': 42};
        case 'getChatMember':
          return {
            'status': {
              '@type': admin && r['member_id']['user_id'] == 42
                  ? 'chatMemberStatusAdministrator'
                  : 'chatMemberStatusMember',
            },
          };
        case 'searchPublicChat':
          expect(r['username'], 'member');
          return {
            'type': {'@type': 'chatTypePrivate', 'user_id': 34},
          };
        case 'searchChatMessages':
          searches++;
          expect(r['chat_id'], -200);
          expect(r['sender_id'], user(34));
          return {'messages': [], 'next_from_message_id': 71};
        default:
          throw Exception('Unexpected operation');
      }
    });
    final first = await api.memberMessages(-200, '@member');
    admin = false;
    await expectLater(
      api.memberMessages(
        -200,
        '@member',
        cursor: first['next_from_message_id'],
      ),
      throwsStateError,
    );
    expect(searches, 1);
  });

  for (final type in [
    {'@type': 'chatTypePrivate'},
    {'@type': 'chatTypeSecret'},
    {'@type': 'chatTypeSupergroup', 'is_channel': true},
  ]) {
    test('Reject member search in $type', () async {
      final api = Telegram((request) async {
        expect(request['@type'], 'getChat');
        return {'type': type};
      });
      await expectLater(api.memberMessages(3, '42'), throwsStateError);
    });
  }
}
