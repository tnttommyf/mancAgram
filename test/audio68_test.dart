import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/group_audio.dart';
import 'package:mancagram/push_relay.dart';
import 'package:mancagram/sounds.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Group voice: Opus offer to Telegram, signed SSRC, encrypted audio-only answer', () {
    const s =
        'm=audio 9 UDP/TLS/RTP/SAVPF 111\r\na=mid:0\r\na=ice-ufrag:test\r\na=ice-pwd:fixture\r\na=fingerprint:sha-256 01:AB\r\na=rtpmap:111 opus/48000/2\r\na=ssrc:4294967294 cname:tester\r\n';
    final offer = ConferenceSdp(s);
    expect(offer.join(offer.localSource!)['ssrc'], -2);
    final t = {
      'ufrag': 'remote',
      'pwd': 'example',
      'fingerprints': [
        {'hash': 'sha-256', 'fingerprint': 'AB:00'},
      ],
      'candidates': [
        {
          'foundation': '1',
          'protocol': 'udp',
          'priority': 1,
          'ip': '192.0.2.1',
          'port': '4030',
          'type': 'host',
        },
      ],
    };
    final answer = offer.answer(t, [], 1);
    expect(answer, contains('a=recvonly'));
    expect(answer, contains('a=fingerprint:sha-256 AB:00'));
    expect(answer, isNot(contains('video')));
    final mixed = ConferenceSdp(
      '${s}m=audio 9 UDP/TLS/RTP/SAVPF 111\r\na=mid:1\r\n',
    ).answer(t, [19], 2);
    expect(mixed, contains('a=ssrc:19 cname:voice19'));
    expect(
      () => ConferenceSdp('${s}m=video 9 RTP/SAVPF 100'),
      throwsFormatException,
    );
    expect(
      () => offer.answer({...t, 'pwd': 'bad\r\nm=video'}, [], 3),
      throwsFormatException,
    );
  });
  test(
    'All 32 normal and mention tone choices preserve double vibration and mute',
    () {
      final s = TestSession()
        ..me = {'id': 222}
        ..state = 'Ready';
      final p = s.preferences.options;
      final scopes = {
        'groups': <String, dynamic>{
          'mute_for': 0,
          'sound_id': '-1',
          'show_preview': true,
        },
      };
      for (final (i, a) in selectableTones.indexed) {
        for (final (j, b) in selectableTones.indexed) {
          p.addAll({
            'groups': true,
            'tone:groups': a,
            'tone:mentions': b,
            'doubleBuzz': true,
          });
          final int rule = webPolicy(
            s,
            'fixture',
            scopes,
          )['defaults']['groups'];
          expect(((rule >> 5) & 15) | (((rule >> 20) & 1) << 4), i);
          expect(((rule >> 15) & 15) | (((rule >> 21) & 1) << 4), j);
          expect(rule & 512, 512);
          expect((rule >> 10) & 512, 512);
          if (i < 12 && j < 12) expect(rule >> 20, 0);
        }
      }
      scopes['groups']!['mute_for'] = 60;
      expect(webPolicy(s, 'fixture', scopes)['defaults']['groups'], 0);
    },
  );
}
