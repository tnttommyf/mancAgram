import 'package:mancagram/pinned_cards.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  test(
    'Only visible slots move, hidden ids and other folders remain unchanged',
    () {
      expect(ChatFolders.ordered([1, 2, 3, 4], [1, 3, 4], 2, 0), [4, 2, 1, 3]);
      expect(() => ChatFolders.ordered([1, 2], [1, 3], 0, 1), throwsStateError);
    },
  );
  test(
    'Folder order readback, rollback on rejection and local-only persistence',
    () async {
      final s = TestSession();
      addTearDown(s.events.close);
      String disk = '';
      final p = s.preferences = Preferences((json) async {
        disk = json;
      }, {});
      final f = Folder('telegram-12', 'TG', pins: [1, 2]);
      p.folders.add(f);
      var remote = [1, 33, 2];
      bool reject = false;
      s.api = Telegram((r) async {
        if (r['@type'] == 'getChatFolder') {
          expect(r['chat_folder_id'], 12);
          return {'pinned_chat_ids': remote};
        }
        expect(r['@type'], 'setPinnedChats');
        expect(r['chat_list'], {
          '@type': 'chatListFolder',
          'chat_folder_id': 12,
        });
        if (reject) return {'@type': 'error', 'message': 'DENIED'};
        remote = List<int>.from(r['chat_ids']);
        return {'@type': 'ok'};
      });
      expect(await s.chatFolders.reorderPins(f, [1, 2], 0, 1), true);
      expect(remote, [2, 33, 1]);
      expect(f.pins, [2, 1]);
      reject = true;
      await expectLater(
        s.chatFolders.reorderPins(f, [2, 1], 1, 0),
        throwsStateError,
      );
      expect(f.pins, [2, 1]);
      final local = p.add('My');
      local.pins.addAll([1, 2]);
      expect(await s.chatFolders.reorderPins(local, [1, 2], 1, 0), false);
      expect(
        Preferences(
          (_) async {},
          jsonDecode(disk),
        ).folders.firstWhere((v) => v.key == local.key).pins,
        [2, 1],
      );
    },
  );
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'Edges scroll both ways and nonpins remain outside sorting $platform',
      (t) async {
        final s = TestSession();
        addTearDown(s.events.close);
        final f = s.preferences.add('Local');
        f.pins.addAll(List.generate(20, (i) => i));
        final rows = <Json>[
          for (var i = 0; i < 24; i++) {'id': i},
        ];
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: Scaffold(
              body: SizedBox(
                height: 320,
                child: PinnedCards(
                  s,
                  f,
                  rows,
                  EdgeInsets.zero,
                  (c, a, drag) => SizedBox(
                    height: 60,
                    child: ColoredBox(
                      color: Colors.blue,
                      child: Text("Row ${a['id']}"),
                    ),
                  ),
                  (_) {
                    fail('No accidental menu');
                  },
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final g = await t.startGesture(const Offset(90, 80));
        await t.pump(const Duration(milliseconds: 620));
        await t.pump();
        await g.moveTo(const Offset(90, 319));
        for (var j = 0; j < 20; j++) {
          await t.pump(const Duration(milliseconds: 40));
        }
        final scroll = t
            .state<ScrollableState>(find.byType(Scrollable))
            .position;
        expect(scroll.pixels, greaterThan(0));
        final peak = scroll.pixels;
        await g.moveTo(const Offset(90, 1));
        for (var j = 0; j < 20; j++) {
          await t.pump(const Duration(milliseconds: 40));
        }
        expect(scroll.pixels, lessThan(peak));
        await g.up();
        await t.pumpAndSettle();
        expect(f.pins.toSet(), List.generate(20, (i) => i).toSet());
      },
    );
    testWidgets('Drag actual pinned cards and hold to access menu $platform', (
      t,
    ) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      var pins = [2, 3, 4];
      final f = s.preferences.folders.first;
      f.pins.addAll(pins);
      for (final id in [2, 3, 4, 5]) {
        s.chats[id] = {
          'id': id,
          'title': 'Entry $id',
          'type': {'@type': 'chatTypePrivate', 'user_id': id},
          'positions': [
            {
              'list': {'@type': 'chatListMain'},
              'order': '42',
            },
          ],
        };
      }
      s.api = Telegram((r) async {
        switch (r['@type']) {
          case 'getChats':
            return {
              'chat_ids': [...pins, 5],
            };
          case 'getChat':
            return {
              'positions': [
                {
                  'list': {'@type': 'chatListMain'},
                  'is_pinned': pins.contains(r['chat_id']),
                },
              ],
            };
          case 'toggleChatIsPinned':
            expect(r['chat_list'], {'@type': 'chatListMain'});
            expect(r['is_pinned'], isFalse);
            pins.remove(r['chat_id']);
          case 'setPinnedChats':
            expect(r['chat_list']['@type'], 'chatListMain');
            pins = List<int>.from(r['chat_ids']);
        }
        return {'@type': 'ok'};
      });
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(Brightness.dark)
              .copyWith(platform: platform),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      final g = await t.startGesture(t.getCenter(find.text('Entry 2')));
      await t.pump(const Duration(milliseconds: 620));
      await t.pump();
      final bottom = t.getCenter(find.text('Entry 5'));
      for (var i = 1; i <= 8; i++) {
        await g.moveTo(
          Offset.lerp(t.getCenter(find.text('Entry 3')), bottom, i / 8)!,
        );
        await t.pump(const Duration(milliseconds: 35));
      }
      await t.pump(const Duration(milliseconds: 300));
      await g.up();
      await t.pumpAndSettle();
      expect(f.pins, [3, 4, 2]);
      expect(pins, [3, 4, 2]);
      expect(
        t.getTopLeft(find.text('Entry 2')).dy,
        lessThan(t.getTopLeft(find.text('Entry 5')).dy),
      );
      await t.longPress(find.text('Entry 3'));
      await t.pumpAndSettle();
      expect(find.textContaining('Unpin'), findsOneWidget);
      Navigator.of(t.element(find.textContaining('Unpin'))).pop();
      await t.pumpAndSettle();
      final hold = await t.startGesture(t.getCenter(find.text('Entry 3')));
      await t.pump(const Duration(milliseconds: 600));
      await hold.moveBy(const Offset(11, 6));
      await t.pump(const Duration(milliseconds: 650));
      await t.pumpAndSettle();
      expect(find.textContaining('Unpin'), findsOneWidget);
      await hold.up();
      await t.pumpAndSettle();
      expect(find.textContaining('3/20'), findsOneWidget);
      await t.tap(find.textContaining('3/20'));
      await t.pumpAndSettle();
      expect(f.pins, [4, 2]);
      expect(pins, [4, 2]);
      expect(find.byType(SnackBar), findsNothing);
      await t.longPress(find.text('Entry 5'));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('2/20'));
      await t.pump();
      await t.pump(const Duration(milliseconds:500));
      await t.pump(const Duration(milliseconds:500));
      expect(find.byType(PinPulse),findsOneWidget);
      expect(f.pins, [4, 2, 5]);
      expect(find.textContaining('Chat pinned.'), findsOneWidget);
      await t.pump(const Duration(seconds: 9));
      await t.pumpAndSettle();
      expect(find.byType(PinPulse),findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });
  }
}
