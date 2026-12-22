import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/android_login.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('International phone input preserves significant zeros', () {
    expect(internationalPhone('0049 (0) 151-1234567'), '+491511234567');
    expect(internationalPhone('+39 06 123456'), '+3906123456');
    for (final n in [
      '0151',
      '01511234567',
      '+0000000',
      '+1x234567',
      '+1234567890123456',
    ]) {
      expect(internationalPhone(n), isNull);
    }
  });
  test('Resend requires next_type and elapsed Telegram timeout', () async {
    final auth = AndroidLogin();
    final calls = <Json>[];
    Future<Json> send(Json r) async {
      calls.add(r);
      return {'@type': 'ok'};
    }

    await auth.request(send, {}, true, resend: true);
    final next = {'@type': 'authenticationCodeTypeSms'};
    auth.observe({'next_type': next, 'timeout': 20});
    await auth.request(send, {}, true, resend: true);
    expect(calls, isEmpty);
    auth.observe({'next_type': next, 'timeout': 0});
    await auth.request(send, {}, true, resend: true);
    expect(calls.single['@type'], 'resendAuthenticationCode');
    expect(calls.single['reason']['@type'], 'resendCodeReasonUserRequest');
  });
  test('No raw error disclosure and no requests during rate limit', () async {
    final auth = AndroidLogin();
    final message = await auth.request(
      (_) async => {
        '@type': 'error',
        'code': 429,
        'message': 'Too Many Requests: retry after 77 private',
      },
      {},
      true,
    );
    expect(message, isNot(contains('private')));
    expect(auth.limit, greaterThan(70));
    var requested = false;
    await auth.request(
      (_) async {
        requested = true;
        return {};
      },
      {},
      true,
    );
    expect(requested, isFalse);
  });
}
