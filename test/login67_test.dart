import 'package:mancagram/main.dart' show accounts;

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/accounts.dart';
import 'package:mancagram/android_login.dart';
import 'package:mancagram/login.dart';
import 'package:mancagram/login_passkey.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';

class FakeAccounts extends Accounts {
  @override
  void open(int slot) {
    sessions[slot] = Session(slot)..state = 'WaitPhoneNumber';
  }
}

void main() {
  test(
    'QR back clears only the pending login, once, without requesting a code',
    () async {
      final a = FakeAccounts();
      final pending = Session(1)..state = 'WaitOtherDeviceConfirmation';
      final other = Session(0)
        ..state = 'Ready'
        ..identified = true;
      a.sessions.addAll({0: other, 1: pending});
      final calls = <String>[];
      pending.api = Telegram((r) async {
        calls.add(r['@type']);
        if (r['@type'] == 'getAuthorizationState') {
          return {'@type': 'authorizationStateWaitOtherDeviceConfirmation'};
        }
        pending.update({
          '@type': 'updateAuthorizationState',
          'authorization_state': {'@type': 'authorizationStateClosed'},
        });
        return {'@type': 'ok'};
      });
      await Future.wait([
        a.cancelQr(pending),
        a.cancelQr(pending),
        a.cancelQr(other),
      ]);
      expect(calls, ['getAuthorizationState', 'logOut']);
      expect(a.sessions[0], same(other));
      expect(a.sessions[1]!.state, 'WaitPhoneNumber');
    },
  );
  test(
    'QR approval racing cancellation protects the authorized session',
    () async {
      final a = FakeAccounts();
      final s = Session(0)..state = 'WaitOtherDeviceConfirmation';
      a.sessions[0] = s;
      s.api = Telegram((r) async {
        expect(r['@type'], 'getAuthorizationState');
        s.state = 'Ready';
        return {'@type': 'authorizationStateReady'};
      });
      await a.cancelQr(s);
      expect(a.current, same(s));
      expect(s.ready, isTrue);
    },
  );
  test(
    'missing response releases UI and never retries automatically',
    () async {
      final auth = AndroidLogin();
      final reply = Completer<Json>();
      final first = auth.request((_) => reply.future, {}, true);
      expect(auth.pending, isTrue);
      reply.completeError(TimeoutException('redacted'));
      expect(await first, contains('Keine Bestätigung'));
      expect(auth.pending, isFalse);
      expect(auth.limit, greaterThan(0));
    },
  );
  test('WebAuthn challenge and account checked before TDLib proof', () {
    String encode(String v) =>
        base64Url.encode(utf8.encode(v)).replaceAll('=', '');
    final proof = <String, dynamic>{
      'id': 'id',
      'type': 'public-key',
      'response': {
        'clientDataJSON': encode(
          '{"type":"webauthn.get","challenge":"challenge"}',
        ),
        'authenticatorData': encode('auth'),
        'signature': encode('sig'),
        'userHandle': encode('2:42'),
      },
    };
    expect(
      passkeyProof(proof, 'challenge', [])['user_handle'],
      base64Encode(utf8.encode('2:42')),
    );
    expect(() => passkeyProof(proof, 'wrong', []), throwsFormatException);
    expect(() => passkeyProof(proof, 'challenge', [42]), throwsFormatException);
  });
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$os QR button works after stale status without requesting a phone code',
      (tester) async {
        final s = Session(5)..state = 'WaitOtherDeviceConfirmation';
        accounts.sessions[5] = s;
        addTearDown(() => accounts.sessions.remove(5));
        final calls = <String>[];
        s.api = Telegram((r) async {
          calls.add(r['@type']);
          return {'@type': 'authorizationStateWaitPassword'};
        });
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: Login(s))));
        final back = find.text('Back to phone number');
        for (var i = 0; i < 2; i++) {
          await tester.tap(back);
          await tester.pump();
        }
        expect(calls, ['getAuthorizationState', 'getAuthorizationState']);
        expect(find.textContaining('Please retry'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(os),
    );
    for (final light in Brightness.values) {
      testWidgets('$os $light email, resend and two-step verification', (
        tester,
      ) async {
        final s = Session(0)..state = 'WaitEmailAddress';
        final calls = <Json>[];
        var next = 'WaitEmailCode';
        s.api = Telegram((r) async {
          calls.add(r);
          if (r['@type'] == 'getAuthorizationState') {
            return {
              '@type': 'authorizationState$next',
              'code_info': {'email_address_pattern': 'a***@example.org'},
            };
          }
          return {'@type': 'ok'};
        });
        Future<void> render() => tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: light),
            home: Scaffold(body: Login(s, key: ValueKey(s.state))),
          ),
        );
        Future<void> enter(String text) async {
          await tester.enterText(find.byType(TextField), text);
          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
        }

        await render();
        await enter('a@example.org');
        expect(calls.first['@type'], 'setAuthenticationEmailAddress');
        await render();
        expect(find.textContaining('a***'), findsOneWidget);
        final retry = find.text('Request another email code');
        await tester.ensureVisible(retry);
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(calls[2]['@type'], 'resendAuthenticationCode');
        next = 'WaitPassword';
        await enter('12345');
        expect(calls[4]['code']['@type'], 'emailAddressAuthenticationCode');
        await render();
        await enter(' test ');
        expect(calls[6]['password'], ' test ');
        expect(calls[6]['@type'], 'checkAuthenticationPassword');
      }, variant: TargetPlatformVariant.only(os));
    }
  }
}
