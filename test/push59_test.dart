import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/push_relay.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Only eligible chats receive a push policy. Never export private identifiers or names', () {
    final s = TestSession()
      ..me = {'id': 222}
      ..state = 'Ready';
    s.preferences.options.addAll({
      'preview': true,
      'sound': false,
      'alerts--12': false,
    });
    for (final id in [21, -12, -13, -14, -15, -16]) {
      s.chats[id] = {
        'id': id,
        'title': 'NotForBlitz',
        'type': {'@type': id > 0 ? 'chatTypePrivate' : 'chatTypeSupergroup'},
        'has_protected_content': id == -15,
        'notification_settings': {
          'use_default_mute_for': id == -14,
          'mute_for': id == -13 ? 900 : 0,
          'show_preview': true,
          'sound_id': '-1',
        },
      };
    }
    final r = 'b' * 64;
    final policy = webPolicy(s, r, {});
    expect(policy.toString(), isNot(contains('NotForBlitz')));
    expect(policy['account'], pushHash('$r:user:222'));
    final chats = policy['chats'] as Map<String, int>;
    expect(chats.length, 3);
    expect(chats[pushHash('$r:chat:21')]! & 2, 2);
    expect(chats[pushHash('$r:chat:-15')]! & 2, 0);
    expect(chats[pushHash('$r:chat:-16')]! & 4, 0);
    s.preferences.options['notifications'] = false;
    expect(webPolicy(s, r, {})['chats'], isEmpty);
  });
}
