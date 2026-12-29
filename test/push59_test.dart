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
    expect(chats.length, 4);
    expect(chats[pushHash('$r:chat:-12')], isPositive);
    expect(chats[pushHash('$r:chat:21')]! & 2, 2);
    expect(chats[pushHash('$r:chat:-15')]! & 2, 0);
    expect(chats[pushHash('$r:chat:-16')]! & 4, 0);
    s.preferences.options['notifications'] = false;
    expect(webPolicy(s, r, {})['chats'], isEmpty);
  });
  test('Category defaults cover new chats, direct mutes survive beyond 800 and old overrides are ignored', () {
    final s = TestSession()
      ..me = {'id': 222}
      ..state = 'Ready';
    final scopes = {
      for (final key in ['private', 'groups', 'channels'])
        key: <String, dynamic>{
          'mute_for': 0,
          'show_preview': true,
          'sound_id': '-1',
        },
    };
    final prefs = s.preferences.options;
    prefs.addAll({
      'alerts-1': false,
      'alerts-2': true,
      'channels': false,
      'groups': true,
      'private': true,
    });
    for (int id = 1; id <= 901; id++) {
      s.chats[id] = {
        'type': {'@type': 'chatTypePrivate'},
        'notification_settings': {
          'mute_for': id == 901 ? 60 : 0,
          'sound_id': '-1',
          'show_preview': true,
        },
      };
    }
    const route = 'fixture';
    final policy = webPolicy(s, route, scopes);
    expect(policy['defaults']['private'], isPositive);
    expect(policy['defaults']['groups'], isPositive);
    expect(policy['defaults']['channels'], 0);
    expect(policy['chats'], {pushHash('$route:chat:901'): 0});
    prefs['private'] = false;
    expect(webPolicy(s, route, scopes)['defaults']['private'], 0);
    prefs['groups'] = false;
    expect(pushEnabled(prefs), false);
    expect(webPolicy(s, route, scopes)['defaults'].values, everyElement(0));
  });
}
