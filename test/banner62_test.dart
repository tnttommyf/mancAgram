import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/alerts.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform banner opens only for an active account, expires, respects mute',
      (t) async {
        final s = TestSession()
          ..me = {'id': 8}
          ..state = 'Ready';
        app.accounts.sessions[0] = s;
        app.accounts.active = 0;
        addTearDown(app.accounts.sessions.clear);
        final chat = <String, dynamic>{
          'id': 4,
          'title': 'Alice',
          'type': {'@type': 'chatTypePrivate'},
          'notification_settings': {'mute_for': 0},
        };
        s.chats[4] = chat;
        final msg = <String, dynamic>{'id': 22, 'sender_id': user(4)};
        await t.pumpWidget(
          MaterialApp(
            navigatorKey: alertNav(s),
            theme: ThemeData(platform: platform),
            home: const Scaffold(),
          ),
        );
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        void show() =>
            showInAppMessage(s, chat, msg, chat, 'Hallo', '0:8:4:22');
        show();
        await t.pump();
        expect(find.text('Alice'), findsOneWidget);
        expect(find.byType(Avatar), findsOneWidget);
        expect(find.text('Hallo'), findsOneWidget);
        await t.pump(const Duration(seconds: 5));
        await t.pump();
        expect(find.text('Hallo'), findsNothing);
        chat['notification_settings']['mute_for'] = 100;
        show();
        await t.pump();
        expect(find.text('Hallo'), findsNothing);
        chat['notification_settings']['mute_for'] = 0;
        s.preferences.options['inApp'] = false;
        show();
        await t.pump();
        expect(find.text('Hallo'), findsNothing);
      },
    );
  }
}
