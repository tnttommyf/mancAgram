import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/group.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/boxing.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/actions.dart';

void main() {
  test('Read without opening, immediate count and manual flag, explicit read source', () async {
    final requests = <Json>[];
    final s = Session(0)
      ..api = Telegram((r) async {
        requests.add(r);
        return {'@type': 'ok'};
      });
    final chat = <String, dynamic>{
      'id': 44,
      'unread_count': 7,
      'is_marked_as_unread': true,
      'last_message': {'id': 86},
    };
    final a = s.preferences.add('one')..toggleMember(44);
    final b = s.preferences.add('two')..toggleMember(44);
    final task = s.mark(chat, true);
    for (final folder in [a, b, s.preferences.folders.first]) {
      expect(folder.collect([chat]).single['unread_count'], 0);
    }
    await task;
    expect(requests.map((r) => r['@type']), [
      'viewMessages',
      'toggleChatIsMarkedAsUnread',
    ]);
    expect(requests.first['message_ids'], [86]);
    expect(requests.first['force_read'], isTrue);
    expect(requests.last['is_marked_as_unread'], isFalse);
    await s.mark(chat, false);
    expect(requests.last['is_marked_as_unread'], isTrue);
  });
  test(
    'Read failure rolls back unless a newer inbox count has arrived',
    () async {
      final s = Session(0);
      final chat = s.chats[4] = {
        'id': 4,
        'unread_count': 5,
        'last_message': {'id': 9},
      };
      var gate = Completer<Json>();
      s.api = Telegram((r) => gate.future);
      final first = s.mark(chat, true);
      gate.completeError(StateError('offline'));
      await expectLater(first, throwsStateError);
      expect(chat['unread_count'], 5);
      gate = Completer<Json>();
      final second = s.mark(chat, true);
      s.update({
        '@type': 'updateChatReadInbox',
        'chat_id': 4,
        'unread_count': 8,
      });
      gate.completeError(StateError('offline'));
      await expectLater(second, throwsStateError);
      expect(chat['unread_count'], 8);
    },
  );
  test('Session photo updates and transfer coalescing', () async {
    final s = Session(0);
    int calls = 0;
    s.api = Telegram((r) async {
      calls++;
      return {
        'local': {'is_downloading_completed': true, 'path': '/local'},
      };
    });
    s.chats[1] = {'id': 1};
    s.update({
      '@type': 'updateChatPhoto',
      'chat_id': 1,
      'photo': {
        'small': {'id': 7},
      },
    });
    final f = s.chats[1]!['photo']['small'];
    await Future.wait([s.download(f), s.download(f)]);
    expect(calls, 1);
    s.update({'@type': 'updateChatPhoto', 'chat_id': 1});
    expect(s.chats[1]!['photo'], isNull);
  });
  test(
    'Restore order, independent pins and existing options from vault JSON',
    () async {
      String disk = '';
      final p = Preferences((v) async {
        disk = v;
      }, {});
      p.add('A').pins.addAll([2, 4]);
      p.add('B').pins.addAll([4, 2]);
      p.set('bubble', 'Metallic 3D');
      p.set('banner', 'keep');
      p.moveCustom(3, 2);
      p.moveCustom(2, 0);
      p.moveCustom(2, 4);
      await p.pending;
      final q = Preferences((_) async {}, jsonDecode(disk));
      expect(q.folders.map((e) => e.title), [
        'All',
        'Private',
        'B',
        'A',
        'Archived',
      ]);
      expect(q.folders[2].pins, [4, 2]);
      expect(q.folders[3].pins, [2, 4]);
      expect(q.options['bubble'], 'Metallic 3D');
      expect(q.banner, 'keep');
    },
  );
  test('Emoji keyword suggestions at caret, German and English', () {
    for (final e in {
      'Augen': '👀',
      'Herz': '❤️',
      'Lachen': '😂',
      'Film': '🎬',
      'Liebe': '🥰',
      'eyes': '👁️',
      'love': '❤️',
      'movie': '🍿',
    }.entries) {
      expect(suggestions('a ${e.key}'), isEmpty);
      expect(suggestions(e.key), contains(e.value));
    }
    expect(suggestions('film '), isEmpty);
  });
  test('Reject disguised publisher domains, deduplicate headlines and label rumours', () {
    String entry(String url) =>
        '<item><title>Rumour: fight announced</title><link>https://$url</link><pubDate>Mon, 21 Dec 2026 19:45:47 +0000</pubDate></item>';
    final data = parseFeed(
      'Boxing News',
      '<rss><channel>${entry("boxingnewsonline.net/a")}${entry("boxingnewsonline.net/b")}${entry("boxingnewsonline.net.fake/a")}</channel></rss>',
    );
    expect(data.length, 2);
    expect(sortedNews(data).single['category'], 4);
    expect(classify('Ringwalks and start time'), 2);
    expect(classify('Fight results'), 3);
  });
  test('Rights fail closed for absent role, ordinary members and limited administrators', () {
    const r = 'can_change_info';
    expect(allowed(null, r), false);
    expect(
      allowed({
        '@type': 'chatMemberStatusMember',
        'rights': {r: true},
      }, r),
      false,
    );
    final admin = <String, dynamic>{
      '@type': 'chatMemberStatusAdministrator',
      'rights': {r: true},
    };
    expect(allowed(admin, r), true);
    expect(allowed(admin, 'can_promote_members'), false);
    expect(allowed(admin, 'owner'), false);
    expect(allowed({'@type': 'chatMemberStatusCreator'}, 'owner'), true);
  });
  for (final brightness in Brightness.values) {
    testWidgets('Bubble, sender and styling $brightness', (t) async {
      final s = Session(0);
      s.users[9] = {
        'id': 9,
        'first_name': 'Alex',
        'type': {'@type': 'userTypeBot'},
      };
      final m = <String, dynamic>{
        'sender_id': user(9),
        'id': 3,
        'chat_id': 1,
        'content': {'@type': 'messageText'},
        'date': 100,
      };
      for (final style in styles) {
        s.preferences.set('bubble', style);
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences.theme(brightness),
            home: Scaffold(body: MessageRow(s, m, const Text('Hi'))),
          ),
        );
        expect(find.text('Alex'), findsOneWidget);
        expect(find.text('Alex · Bot'), findsNothing);
        expect(find.text('9'), findsNothing);
        expect(t.getSize(find.byType(Bubble)).width, lessThan(220));
        expect(t.takeException(), isNull);
      }
    });
  }
  testWidgets('Admin log only uses supplied before and after text', (t) async {
    final s = Session(0);
    s.users[9] = {'id': 9, 'first_name': 'Alex'};
    Json msg(String v) => {
      'id': 44,
      'chat_id': 1,
      'date': 102,
      'sender_id': user(9),
      'content': {'@type': 'messageText', 'text': formatted(v)},
    };
    s.api = Telegram(
      (r) async => {
        'events': [
          {
            'id': '22',
            'member_id': user(9),
            'date': 105,
            'action': {
              '@type': 'chatEventMessageEdited',
              'old_message': msg('Before edit'),
              'new_message': msg('After edit'),
            },
          },
        ],
      },
    );
    await t.pumpWidget(MaterialApp(home: EventLog(s, 1,now:()=>110)));
    await t.pumpAndSettle();
    expect(find.text('Before edit'), findsOneWidget);
    expect(find.text('After edit'), findsOneWidget);
  });
}
