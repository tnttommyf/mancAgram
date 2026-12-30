import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/login.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/telegram.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('six originals and Metallic Blue selected on first start', () async {
    await loadBanners();
    expect(banners.values, [
      'Metallic Blue',
      'Cherry Gold',
      'Black Gold',
      'Galaxy',
      'Christmas',
      'New Year',
    ]);
    final p = Session(0).preferences;
    expect(p.banner, 'assets/originals/metallic-blue.png');
    expect(p.options['wallpaper'], isNull);
    p.set('banner', null);
    expect(p.banner, isNull);
  });
  testWidgets(
    'phone submission preserves country prefix and clears phone between states',
    (tester) async {
      final requests = <Json>[];
      final s = Session(0)
        ..state = 'WaitPhoneNumber'
        ..api = Telegram((r) async {
          requests.add(r);
          return {'@type': 'ok'};
        });
      Widget screen() => MaterialApp(
        home: Scaffold(body: Login(s, key: ValueKey(s.state))),
      );
      await tester.pumpWidget(screen());
      await tester.enterText(find.byType(TextField), '+49 (0) 151-1234567');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(requests.first['@type'], 'setAuthenticationPhoneNumber');
      expect(requests.first['phone_number'], '+491511234567');
      expect(requests.last['@type'], 'getAuthorizationState');
      s.state = 'WaitCode';
      s.authorization = {
        'code_info': {
          'type': {'@type': 'authenticationCodeTypeTelegramMessage'},
        },
      };
      await tester.pumpWidget(screen());
      expect(find.textContaining('signed-in device'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
