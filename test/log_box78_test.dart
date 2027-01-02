import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/sports.dart';
import 'package:mancagram/actions.dart';

Json deletion(int i, {int who = 9, int time = 105}) => {
  'id': '$i',
  'date': time,
  'member_id': user(who),
  'action': {
    '@type': 'chatEventMessageDeleted',
    'message': {
      'id': i,
      'date': 102,
      'chat_id': 1,
      'sender_id': user(8),
      'content': {
        '@type': 'messageText',
        'text': {'text': 'Message $i', 'entities': []},
      },
    },
  },
};

void main() {
  test('Only adjacent deletes by same actor and second are grouped', () {
    expect(
      logGroups([
        deletion(5),
        deletion(4),
        deletion(3, who: 7),
        deletion(2),
        deletion(1, time: 104),
      ]).map((g) => g.length),
      [2, 1, 1, 1],
    );
  });
  testWidgets(
    'Real event IDs across pages, expanding 100 deletes, refresh, rights loss',
    (t) async {
      final s = Session(0);
      s.users[9] = {'id': 9, 'first_name': 'Cherry'};
      s.users[8] = {'id': 8, 'first_name': 'Sender'};
      var latest = 100, denied = false;
      s.api = Telegram((r) async {
        expect(r['@type'], 'getChatEventLog');
        if (denied) throw StateError('CHAT_ADMIN_REQUIRED');
        final top = int.parse(r['from_event_id']);
        return {
          'events': [
            for (
              int i = top == 0 ? latest : top;
              i > 0 && i > (top == 0 ? latest : top) - 100;
              i--
            )
              deletion(i, time: i > 100 ? 108 : 105),
          ],
        };
      });
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(MaterialApp(home: EventLog(s, 1,now:()=>110)));
      await t.pumpAndSettle();
      expect(find.text('Cherry deleted 100 messages.'), findsOneWidget);
      expect(find.text('Message 1'), findsOneWidget);
      expect(find.text('Message 2'), findsNothing);
      await t.tap(find.text('Show 99 more messages'));
      await t.pumpAndSettle();
      expect(find.text('Message 2'), findsOneWidget);
      final before=t.getTopLeft(find.text('Message 2'));
      latest++;
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      // A refresh must not pull the reader out of an expanded deletion.
      expect(t.getTopLeft(find.text('Message 2')),before);
      final scroll=t.widget<CustomScrollView>(find.byType(CustomScrollView)).controller!;
      for(int i=0;i<8;i++){
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await t.pumpAndSettle();
        if(scroll.position.extentAfter==0)break;
      }
      expect(find.text('Message 101'), findsOneWidget);
      denied = true;
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      expect(find.text('Message 101'), findsNothing);
    },
  );
  test(
    'January calendar, shared cards, reversed names, status, no spillover',
    () {
      final cards = calendarRows({'guide': []}, boxingSchedule: true);
      expect(cards.length, 8);
      expect(cards.expand((c) => (c['fights'] as List)).length, 10);
      expect(calendarRows({'bl1': []}, boxingSchedule: true), isEmpty);
      final updated = calendarRows(
        {
          'guide': [
            {
              'date': '2027-01-23',
              'title': 'Barboza Jr. vs Duarte',
              'status': 'postponed',
            },
          ],
        },
        boxingSchedule: true,
        includeChanges: true,
      );
      expect(updated.length, 8);
      expect(updated.where(inactiveEvent).length, 1);
      expect(cards.where((e) => e['date'] == '2027-01-30').length, 2);
    },
  );
}
