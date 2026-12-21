import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/profile_edit.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/main.dart' as app;

void main() {
  test('Birthday preserves hidden year, leap dates and explicit removal', () {
    expect(birthdayValue('29.02')!['year'], 0);
    expect(birthdayValue(''), isNull);
    expect(birthdayLabel(birthdayValue('1.12.1998')), '1.12.1998');
    expect(() => birthdayValue('29.2.2023'), throwsFormatException);
    expect(() => birthdayValue('31.4'), throwsFormatException);
  });
  testWidgets(
    'Fourth destination opens active profile and sends only edited fields',
    (t) async {
      t.view.physicalSize = const Size(375, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = Session(0)
        ..me = {
          'id': 42,
          'first_name': 'Alex',
          'last_name': '',
          'phone_number': '',
          'status': {'@type': 'userStatusOnline'},
        }
        ..state = 'Ready';
      final writes = <Json>[];
      s.api = Telegram((req) async {
        switch (req['@type']) {
          case 'getUser':
            return s.me!;
          case 'getUserFullInfo':
            return {
              'bio': {'text': ''},
            };
          case 'getUserProfilePhotos':
            return {'photos': []};
          case 'setBio':
          case 'setUsername':
          case 'setBirthdate':
            writes.add(req);
            return {'@type': 'ok'};
          default:
            throw StateError('Unexpected operation');
        }
      });
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.light),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(NavigationDestination), findsNWidgets(4));
      await t.tap(find.text('My Profile'));
      await t.pumpAndSettle();
      expect(t.widget<Profile>(find.byType(Profile)).uid, 42);
      await t.tap(find.byTooltip('Edit'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('username')), '@example');
      await t.enterText(find.byKey(const ValueKey('bio')), 'About');
      await t.enterText(find.byKey(const ValueKey('date')), '9.8');
      await t.tap(find.byTooltip('Save'));
      await t.pumpAndSettle();
      expect(writes.map((e) => e['@type']), [
        'setUsername',
        'setBio',
        'setBirthdate',
      ]);
      expect(writes.first['username'], 'example');
      expect(writes.last['birthdate']['year'], 0);
      expect(find.byType(EditProfile), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
