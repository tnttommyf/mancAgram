import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/login.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/skins.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  test('pasted phone numbers preserve meaningful leading zeroes', () {
    expect(loginNumber('\u200e0049 (0) 123-45'), '+4912345');
    expect(loginNumber('+39 (02) 123'), '+3902123');
  });
  test('iPhone visual parameters for every shared motif and finish', () {
    final p = Session(0).preferences;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final skin in [...standardSkins, ...specialSkins]) {
      if (skin.local) continue;
      p.options['skin'] = skin.name;
      for (final soft in [true, false]) {
        p.options['soft'] = soft;
        for (final brightness in Brightness.values) {
          debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
          final reference = p.theme(brightness);
          debugDefaultTargetPlatformOverride = TargetPlatform.android;
          final actual = p.theme(brightness);
          expect(actual.platform, TargetPlatform.iOS);
          expect(actual.textTheme, reference.textTheme);
          expect(actual.colorScheme, reference.colorScheme);
          expect(actual.pageTransitionsTheme, reference.pageTransitionsTheme);
          expect(actual.iconTheme, reference.iconTheme);
          expect(actual.navigationBarTheme, reference.navigationBarTheme);
        }
      }
    }
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform code wait, retry, correction and rotating login QR',
      (tester) async {
        final calls = <Json>[];
        final s = Session(0)
          ..state = 'WaitCode'
          ..api = Telegram((r) async {
            calls.add(r);
            return {'@type': 'ok'};
          });
        final code = {
          'type': {'@type': 'authenticationCodeTypeTelegramMessage'},
          'timeout': 2,
        };
        s.authorization = {'code_info': code};
        Future<void> render() => tester.pumpWidget(
          MaterialApp(
            theme: s.preferences.theme(Brightness.light),
            home: Scaffold(body: Login(s, key: ValueKey(s.state))),
          ),
        );
        await render();
        expect(find.textContaining('no other delivery'), findsOneWidget);
        expect(find.textContaining('Request another'), findsNothing);
        s.authorization = {
          'code_info': {
            ...code,
            'next_type': {'@type': 'authenticationCodeTypeSms'},
          },
        };
        await render();
        expect(find.textContaining('SMS · 2s'), findsOneWidget);
        await tester.tap(find.textContaining('Request another'));
        expect(calls, isEmpty);
        await tester.pump(const Duration(seconds: 2));
        await tester.tap(find.textContaining('Request another'));
        await tester.pumpAndSettle();
        expect(calls.single['@type'], 'resendAuthenticationCode');
        await tester.tap(find.text('Correct phone number'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '0049 (0) 123');
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        expect(calls.last['phone_number'], '+49123');
        await tester.tap(find.text('Sign in with another device'));
        await tester.pumpAndSettle();
        expect(calls.last['@type'], 'requestQrCodeAuthentication');
        s.state = 'WaitOtherDeviceConfirmation';
        for (final token in ['first', 'second']) {
          s.authorization = {'link': 'tg://login?token=$token'};
          await render();
          expect(find.byType(QrImageView), findsOneWidget);
          expect(find.byType(TextField), findsNothing);
        }
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}
