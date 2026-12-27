import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/chat_row.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final group in [false, true]) {
      testWidgets('List typing and restored preview $platform group=$group', (t) async {
        final s = TestSession()
          ..me = {'id': 1}
          ..state = 'Ready';
        addTearDown(s.events.close);
        final id = group ? -7 : 2;
        s.users[2] = {'id': 2, 'first_name': 'Lisa', 'last_name': 'H.'};
        s.users[3] = {'id': 3, 'first_name': 'Max'};
        Json message(String body) => {
          'id': 5,
          'chat_id': id,
          'date': 1700000000,
          'sender_id': user(2),
          'content': {
            '@type': 'messageText',
            'text': {'text': body, 'entities': []},
          },
        };
        final Json chat = {
          'id': id, 'title': 'Testchat', 'last_message': message('Vorschau'),
          'type': group
              ? {'@type': 'chatTypeBasicGroup', 'basic_group_id': 7}
              : {'@type': 'chatTypePrivate', 'user_id': 2},
        };
        s.chats[id] = chat;
        void action(int sender, [String type = 'chatActionTyping']) => s.update({
          '@type': 'updateChatAction',
          'chat_id': id,
          'sender_id': user(sender),
          'action': {'@type': type},
        });
        await t.pumpWidget(MaterialApp(
          locale: const Locale('de'),
          supportedLocales: const [Locale('de')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(platform: platform),
          home: Scaffold(
            body: SizedBox(
              width: 340,
              height: 80,
              child: ListenableBuilder(
                listenable: s,
                builder: (_, _) => ChatRow(s, chat, Colors.black, false, () {}, null),
              ),
            ),
          ),
        ));
        await t.pumpAndSettle();
        final title = t.getRect(find.text('Testchat'));
        final card = t.getRect(find.byType(ChatRow));
        expect(find.text('Vorschau'), findsOneWidget);
        action(2);
        await t.pump();
        final label = find.text(group ? 'Lisa H. schreibt' : 'schreibt');
        expect(label, findsOneWidget);
        expect(find.text('Vorschau'), findsNothing);
        expect(t.getRect(find.byType(ChatRow)), card);
        expect(t.getRect(find.text('Testchat')), title);
        final dots = find.text(' ...', findRichText: true);
        expect(dots, findsOneWidget);
        if (group) {
          action(3);
          await t.pump();
          expect(find.text('2 Personen schreiben'), findsOneWidget);
          action(3, 'chatActionCancel');
          await t.pump();
          expect(label, findsOneWidget);
        }
        action(2, 'chatActionCancel');
        await t.pump();
        expect(find.text('Vorschau'), findsOneWidget);
        expect(dots, findsNothing);
        action(2);
        await t.pump();
        await t.pump(const Duration(seconds: 7));
        expect(find.text('Vorschau'), findsOneWidget);
        action(2);
        await t.pump();
        s.update({'@type': 'updateNewMessage', 'message': message('Neu')});
        await t.pumpAndSettle();
        expect(find.text('Neu'), findsOneWidget);
        expect(label, findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  }
}
