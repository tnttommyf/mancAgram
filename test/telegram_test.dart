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
}
