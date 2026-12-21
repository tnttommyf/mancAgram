import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('forward unprotected batch to the chosen chat once, sorted and de-duplicated', () async {
    final requests = <Json>[];
    final client = Telegram((req) async {
      requests.add(req);
      return switch (req['@type']) {
        'getChat' => {'has_protected_content': false},
        'getMessageProperties' => {
          'can_be_forwarded': true,
          'can_be_copied': false,
        },
        'forwardMessages' => {
          'messages': [
            {'id': 99},
            {'id': 100},
          ],
        },
        _ => throw ArgumentError(),
      };
    });
    await client.forward(1, 111, [26, 21, 26]);
    expect(requests.last, {
      '@type': 'forwardMessages',
      'chat_id': 111,
      'from_chat_id': 1,
      'message_ids': [21, 26],
      'send_copy': false,
      'remove_caption': false,
    });
    expect(requests.length, 4);
  });
  test(
    'no fallback to ordinary forwarding if Telegram disallows copying',
    () async {
      final client = Telegram(
        (req) async => switch (req['@type']) {
          'getChat' => {'has_protected_content': false},
          'getMessageProperties' => {
            'can_be_forwarded': true,
            'can_be_copied': false,
          },
          _ => throw ArgumentError(),
        },
      );
      await expectLater(
        client.forward(1, 111, [26], copy: true),
        throwsStateError,
      );
    },
  );
  test('rejected approval references exact service message and never toggles protection locally', () async {
    final requests = <Json>[];
    final client = Telegram((r) async {
      requests.add(r);
      return {'@type': 'ok'};
    });
    await client.decide(7, 22, false);
    expect(requests.single, {
      '@type': 'processChatHasProtectedContentDisableRequest',
      'chat_id': 7,
      'request_message_id': 22,
      'approve': false,
    });
  });
  test('a partial Telegram batch is not reported as complete or automatically retried', () async {
    int calls = 0;
    final client = Telegram((req) async {
      if (req['@type'] == 'getChat') return {'has_protected_content': false};
      if (req['@type'] == 'getMessageProperties') {
        return {'can_be_forwarded': true, 'can_be_copied': true};
      }
      calls++;
      return {
        'messages': [
          {'id': 22},
          null,
        ],
      };
    });
    await expectLater(
      client.forward(1, 111, [1, 2], copy: true),
      throwsStateError,
    );
    expect(calls, 1);
  });
}
