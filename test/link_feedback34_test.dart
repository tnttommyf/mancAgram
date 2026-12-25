import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/profile_parts.dart';
import 'package:mancagram/glass_sheet.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform Telegram links preserve calls and only report confirmed causes',
      (t) async {
        const neutral = 'Der Link konnte nicht geöffnet werden.';
        for (final entry in {
          'USER_NOT_PARTICIPANT': 'Du bist kein Mitglied dieser Gruppe und kannst die verlinkte Nachricht deshalb nicht öffnen.',
          'CHANNEL_PRIVATE': 'Du hast keinen Zugriff auf diese Nachricht.',
          'MESSAGE_DELETED': 'Diese Nachricht wurde gelöscht.',
          'INVITE_HASH_INVALID': 'Dieser Link ist ungültig.',
          'MESSAGE_ID_INVALID': neutral,
          'Message not found': neutral,
          'unknown': neutral,
          'empty': neutral,
        }.entries) {
          final s = TestSession();
          addTearDown(s.events.close);
          final calls = <String>[];
          s.api = Telegram((r) async {
            calls.add(r['@type']);
            if (r['@type'] == 'getInternalLinkType') {
              return {'@type': 'internalLinkTypeMessage'};
            }
            if (entry.key == 'empty') return {'message': null};
            return {'@type': 'error', 'message': entry.key, 'code': 400};
          });
          await t.pumpWidget(
            MaterialApp(
              locale: const Locale('de'),
              supportedLocales: const [Locale('de')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(
                platform: platform,
                brightness: platform == TargetPlatform.android
                    ? Brightness.light
                    : Brightness.dark,
              ),
              home: Builder(
                builder: (c) => Scaffold(
                  body: TextButton(
                    onPressed: () => followLink(c, s, 'https://t.me/c/88/1'),
                    child: const Text('Test'),
                  ),
                ),
              ),
            ),
          );
          await t.tap(find.text('Test'));
          await t.pumpAndSettle();
          expect(find.byType(GlassAlert), findsOneWidget);
          expect(find.text(entry.value), findsOneWidget);
          expect(calls, ['getInternalLinkType', 'getMessageLinkInfo']);
          await t.tap(find.text('Verstanden'));
          await t.pumpAndSettle();
          expect(find.byType(GlassAlert), findsNothing);
        }
      },
    );
  }
}
