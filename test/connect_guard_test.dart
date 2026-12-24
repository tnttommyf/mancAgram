import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/profile_share.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final scenario in [
    'no consent',
    'other bot',
    'restricted',
    'wrong origin',
  ]) {
    test('Connect rejects $scenario before exchanging any proof', () async {
      final calls = <String>[];
      final s = Session(0)
        ..me = {'id': 1}
        ..api = Telegram((r) async {
          calls.add(r['@type']);
          switch (r['@type']) {
            case 'searchPublicChat':
              expect(r['username'], 'mancAgramConnectBot');
              return {
                'type': {
                  '@type': 'chatTypePrivate',
                  'user_id': scenario == 'other bot' ? bot + 1 : bot,
                },
              };
            case 'getUser':
              return {
                'id': bot,
                'type': {'@type': 'userTypeBot', 'has_main_web_app': true},
                if (scenario == 'restricted')
                  'restriction_info': {'restriction_reason': 'restricted'},
              };
            case 'getMainWebApp':
              return {
                'url': {'url': 'https://example.invalid/#tgWebAppData=invalid'},
              };
            default:
              fail('Unexpected TDLib call');
          }
        });
      s.preferences.options['profileAccess'] = scenario != 'no consent';
      await expectLater(ProfileShare(s).request(1), throwsStateError);
      expect(calls, [
        if (scenario != 'no consent') 'searchPublicChat',
        if (scenario == 'restricted' || scenario == 'wrong origin') 'getUser',
        if (scenario == 'wrong origin') 'getMainWebApp',
      ]);
    });
  }
}
