import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/folder_picker.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('$platform single plus, cancel and bulk add', (t) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      final f = s.preferences.add('Training');
      for (final id in [2, 3, 4]) {
        s.users[id] = {
          'id': id,
          'usernames': {
            'active_usernames': ['player$id'],
          },
          'type': {'@type': 'userTypeRegular'},
        };
        s.chats[id] = {
          'id': id,
          'title': 'Entry $id',
          'type': {'@type': 'chatTypePrivate', 'user_id': id},
          'unread_count': 0,
          'positions': [
            {
              'list': {'@type': id == 4 ? 'chatListArchive' : 'chatListMain'},
              'order': '42',
            },
          ],
        };
      }
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.light)
              .copyWith(platform: platform),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      final plus = find.byKey(const ValueKey('folder-add-chats'));
      expect(plus, findsNothing);
      Future<void> tap(Finder x) async {
        await t.ensureVisible(x);
        await t.tap(x);
        await t.pump(const Duration(milliseconds: 400));
        await t.pumpAndSettle();
      }

      await tap(find.byKey(const ValueKey('all')));
      expect(plus,findsOneWidget);
      await tap(plus);
      expect(find.text('Entry 4'),findsOneWidget);
      expect(find.text('Entry 2'),findsNothing);
      await tap(find.byType(BackButton));
      await tap(find.byKey(const ValueKey('all')));
      expect(plus,findsNothing);
      await tap(find.byKey(const ValueKey('private')));
      expect(plus,findsOneWidget);
      await tap(find.text('Training'));
      expect(plus, findsOneWidget);
      await tap(plus);
      expect(find.byType(FolderChatPicker), findsOneWidget);
      await tap(find.text('Entry 2'));
      await tap(find.byType(BackButton));
      expect(f.members, isEmpty);
      await tap(plus);
      await tap(find.text('Entry 2'));
      await t.enterText(find.byType(TextField), '@PLAYER4');
      await t.pumpAndSettle();
      expect(find.text('Entry 3'), findsNothing);
      await tap(find.text('Entry 4'));
      await tap(find.text('Add (2)'));
      expect(find.byType(FolderChatPicker), findsNothing);
      expect(f.members, [2, 4]);
      expect(find.text('Entry 4'), findsOneWidget);
      await tap(plus);
      expect(find.textContaining('Already in folder'), findsNWidgets(2));
      await tap(find.text('Entry 3'));
      await tap(find.text('Add (1)'));
      expect(f.members, [2, 4, 3]);
    });
  }
}
