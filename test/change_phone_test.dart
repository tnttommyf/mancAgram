import 'package:mancagram/main.dart' show accountMenu, accounts;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/accounts.dart';
import 'package:mancagram/change_phone.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';

void main() {
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$os settings account menu shows the active number only after selection',
      (tester) async {
        final s = Session(0)
          ..state = 'Ready'
          ..me = {
            'id': 42,
            'first_name': 'Test',
            'phone_number': '12025550123',
          };
        accounts.sessions[0] = s;
        addTearDown(() => accounts.sessions.remove(0));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () => accountMenu(c, settings: true),
                  child: const Text('Accounts'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Accounts'));
        await tester.pumpAndSettle();
        expect(find.textContaining('12025550123'), findsNothing);
        expect(find.text('Change phone number'), findsNothing);
        Navigator.pop(tester.element(find.byIcon(Icons.logout)));
        await tester.pumpAndSettle();
        await tester.pumpWidget(MaterialApp(home: OwnPhone(accounts)));
        await tester.pumpAndSettle();
        expect(find.text('+12025550123'), findsOneWidget);
        expect(find.byTooltip('Copy'), findsOneWidget);
        await tester.tap(find.text('Change phone number'));
        await tester.pumpAndSettle();
        expect(find.textContaining('+12025550123'), findsNWidgets(2));
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('+12025550123'), findsOneWidget);
        expect(accounts.current, same(s));
      },
      variant: TargetPlatformVariant.only(os),
    );
    for (final scenario in [
      'confirmed',
      'unavailable',
      'expired',
      'switched',
      'signed out',
    ]) {
      testWidgets('$os number change $scenario', (tester) async {
        final a = Accounts();
        final calls = <String>[];
        final links = <Uri>[];
        final s = Session(0)
          ..state = scenario == 'signed out' ? 'WaitPhoneNumber' : 'Ready'
          ..me = {'id': 42, 'phone_number': '12025550123'};
        a.sessions[0] = s;
        s.addListener(a.notifyListeners);
        s.api = Telegram((query) async {
          calls.add(query['@type']);
          if (scenario == 'switched') {
            a.sessions[1] = Session(1)
              ..state = 'Ready'
              ..me = {'id': 99, 'phone_number': '12025550125'};
            a.active = 1;
          }
          return {
            '@type': scenario == 'expired'
                ? 'authorizationStateWaitPhoneNumber'
                : 'authorizationStateReady',
          };
        });
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ChangePhone(
                a,
                open: (uri) async {
                  links.add(uri);
                  return scenario != 'unavailable';
                },
              ),
            ),
          ),
        );
        final button = find.text('Confirm number and open Telegram');
        if (scenario == 'signed out') {
          expect(button, findsNothing);
          expect(find.textContaining('12025550123'), findsNothing);
          expect(calls, isEmpty);
          return;
        }
        expect(find.textContaining('+12025550123'), findsOneWidget);
        expect(links, isEmpty);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(calls, ['getAuthorizationState']);
        expect(find.textContaining('updated this account'), findsNothing);
        if (['switched', 'expired'].contains(scenario)) {
          expect(links, isEmpty);
          return;
        }
        expect(links.single.toString(), 'tg://settings/change_number');
        if (scenario == 'unavailable') {
          expect(find.textContaining('Could not open'), findsOneWidget);
          return;
        }
        s.update({
          '@type': 'updateUser',
          'user': {'id': 42, 'phone_number': '12025550124'},
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('updated this account'), findsOneWidget);
        expect(find.textContaining('+12025550124'), findsOneWidget);
        expect(button, findsNothing);
        expect(a.current, same(s));
      }, variant: TargetPlatformVariant.only(os));
    }
  }
}
