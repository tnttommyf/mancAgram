import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/actions.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';

void main() {
  test('Only changed rights with known labels and a known baseline', () {
    expect(
      changedLogRights({
        '@type': 'chatEventMemberPromoted',
        'old_status': {'@type': 'chatMemberStatusMember'},
        'new_status': {
          'rights': {
            'can_delete_messages': true,
            'can_post_messages': false,
            'hidden_key': true,
          },
        },
      }),
      {'Nachrichten löschen': true},
    );
    expect(
      changedLogRights({
        '@type': 'chatEventMemberRestricted',
        'old_status': {'@type': 'chatMemberStatusMember'},
        'new_status': {
          'permissions': {'can_send_photos': false},
        },
      }),
      isEmpty,
    );
    expect(inLogWindow({'date': 1}, 172801), isFalse);
    expect(inLogWindow({'date': 2}, 172801), isTrue);
  });
  for (final os in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('Real event fields, no raw data, expiry and no delete $os', (
      t,
    ) async {
      final s = Session(0);
      s.users[9] = {'id': 9, 'first_name': 'Admin'};
      s.users[8] = {'id': 8, 'first_name': 'Member'};
      int now = 172900;
      s.api = Telegram((r) async {
        expect(r['@type'], 'getChatEventLog');
        return {
          'events': [
            for (final id in [103, 102, 102, 100])
              {
                'id': '$id',
                'date': id,
                'member_id': user(9),
                'action': id == 102
                    ? {
                        '@type': 'chatEventMemberRestricted',
                        'member_id': user(8),
                        'old_status': {
                          'permissions': {
                            'can_send_photos': true,
                            'can_send_videos': false,
                            'can_send_polls': true,
                          },
                        },
                        'new_status': {
                          'restricted_until_date': 3702,
                          'permissions': {
                            'can_send_photos': false,
                            'can_send_videos': true,
                            'can_send_polls': true,
                          },
                        },
                      }
                    : {
                        '@type': 'chatEventTitleChanged',
                        'new_title': 'Event $id',
                      },
              },
          ],
        };
      });
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: os),
          home: EventLog(s, 1, now: () => now),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Event 100'), findsNothing);
      expect(find.text('Fotos senden'), findsOneWidget);
      expect(find.text('Videos senden'), findsOneWidget);
      expect(find.text('Umfragen senden'), findsNothing);
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.textContaining('can_send', findRichText: true), findsNothing);
      expect(find.textContaining('1 Std.'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Fotos senden')).dy,
        lessThan(t.getTopLeft(find.text('Event 103')).dy),
      );
      now += 2;
      await t.pump(const Duration(seconds: 2));
      expect(find.text('Fotos senden'), findsNothing);
      expect(find.text('Event 103'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }, variant: TargetPlatformVariant.only(os));
    testWidgets('Stable reader position, older pages and live delivery $os', (
      t,
    ) async {
      final s = Session(0);
      s.users[9] = {'id': 9, 'first_name': 'Admin'};
      var latest = 130;
      final cursors = <int>[];
      s.api = Telegram((r) async {
        expect(r['@type'], 'getChatEventLog');
        final from = int.parse(r['from_event_id']);
        cursors.add(from);
        final top = from == 0 ? latest : from;
        return {
          'events': [
            for (int i = top; i > 0 && i > top - 100; i--)
              {
                'id': '$i',
                'date': 10000 + i,
                'member_id': user(9),
                'action': {
                  '@type': 'chatEventTitleChanged',
                  'new_title': 'Event $i',
                },
              },
          ],
        };
      });
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: os),
          home: EventLog(s, 1, now: () => 10500),
        ),
      );
      await t.pumpAndSettle();
      final controller = t
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      expect(find.text('Event 130').hitTestable(), findsOneWidget);
      latest++;
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      expect(find.text('Event 131').hitTestable(), findsOneWidget);
      controller.jumpTo(-1300);
      await t.pumpAndSettle();
      final item = find.textContaining('Event ').hitTestable().first;
      final label = t.widget<Text>(item).data!;
      final pos = t.getTopLeft(item);
      latest += 3;
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      expect(t.getTopLeft(find.text(label)), pos);
      for (int i = 0; i < 5 && !cursors.contains(31); i++) {
        controller.jumpTo(controller.position.minScrollExtent);
        await t.pumpAndSettle();
      }
      expect(cursors, contains(31));
      for (int i = 0; i < 4; i++) {
        controller.jumpTo(controller.position.minScrollExtent);
        await t.pumpAndSettle();
      }
      expect(find.text('Event 1'), findsOneWidget);
      controller.jumpTo(controller.position.maxScrollExtent);
      await t.pumpAndSettle();
      expect(find.text('Event 134'), findsOneWidget);
      expect(find.text('Event 131'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }, variant: TargetPlatformVariant.only(os));
  }
}
