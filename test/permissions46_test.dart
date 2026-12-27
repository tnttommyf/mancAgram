import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/security_settings.dart';

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'Only a tap requests access, denied opens system, resume reloads $platform',
      (t) async {
        final messenger = t.binding.defaultBinaryMessenger;
        final states = {
          'Mikrofon': 'Nicht erteilt',
          'Kamera': 'Verweigert',
          'Fotos und Videos': 'Eingeschränkter Zugriff',
          'Benachrichtigungen': 'Erlaubt',
        };
        final actions = <String>[];
        messenger.setMockMethodCallHandler(systemPermissions, (call) async {
          if (call.method == 'status') return Map.of(states);
          actions.add('${call.method}/${call.arguments}');
          if (call.method == 'request') states['Mikrofon'] = 'Verweigert';
          return true;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(systemPermissions, null),
        );
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: const PermissionsPage(),
          ),
        );
        await t.pumpAndSettle();
        expect(actions, isEmpty);
        expect(find.text('Eingeschränkter Zugriff'), findsOneWidget);
        for (final key in [
          'Mikrofon',
          'Mikrofon',
          'Kamera',
          'Fotos und Videos',
          'Benachrichtigungen',
        ]) {
          await t.tap(find.text(key));
          await t.pumpAndSettle();
        }
        expect(actions, [
          'request/Mikrofon',
          'open/Mikrofon',
          'open/Kamera',
          'open/Fotos und Videos',
          'open/Benachrichtigungen',
        ]);
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        states['Mikrofon'] = 'Erlaubt';
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expect(find.text('Erlaubt'), findsNWidgets(2));
      },
    );
  }
}
