import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';

void main() {
  testWidgets(
    'phone layout keeps folders horizontal, honors local membership and archive',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final s = Session(0)
        ..state = 'Ready'
        ..me = {'id': 7};
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      for (final id in [1, 2, 3]) {
        s.chats[id] = {
          'id': id,
          'title': 'Entry $id',
          'unread_count': id,
          'positions': [
            {
              'list': {'@type': id == 3 ? 'chatListArchive' : 'chatListMain'},
              'order': '100',
            },
          ],
          'last_message': {
            'date': id,
            'content': {
              '@type': 'messageText',
              'text': {'text': 'Message $id'},
            },
          },
        };
      }
      s.preferences.folders[1].toggleMember(1);
      s.preferences.add('User folder');
      await tester.pumpWidget(
        MaterialApp(
          theme: s.preferences.theme(Brightness.light),
          home: const app.Home(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Entry 1'), findsOneWidget);
      expect(find.text('Entry 2'), findsOneWidget);
      expect(find.text('Entry 3'), findsNothing);
      final rowY = tester.getCenter(find.text('All · 3')).dy;
      expect(tester.getCenter(find.text('Private · 1')).dy, rowY);
      await tester.longPress(find.text('Private · 1'));
      await tester.pumpAndSettle();
      expect(find.text('Mark all as read'), findsOneWidget);
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Private · 1'));
      await tester.pumpAndSettle();
      expect(find.text('Entry 2'), findsNothing);
      await tester.drag(
        find.byType(ReorderableListView).first,
        const Offset(-1200, 0),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('Archived · 3')).dy, rowY);
      await tester.ensureVisible(find.text('Archived · 3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archived · 3'));
      await tester.pumpAndSettle();
      expect(find.text('Entry 3'), findsOneWidget);
      expect(find.text('Entry 1'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
