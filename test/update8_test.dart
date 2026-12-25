import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/group_design.dart';
import 'package:mancagram/composer.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/telegram.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/skins.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Only whole words, not sentence suffixes or partial keywords', () {
    for (final w in [
      'Deine Augen',
      'ein Herz',
      'Aug',
      'Feue',
      'Cloc',
      'Eyes!',
    ]) {
      expect(suggestions(w), isEmpty);
    }
    expect(suggestions('Augen').first, '👀');
  });
  test('Prevent duplicate submission and recover late failures independently of navigation', () async {
    final s = TestSession()..state = 'Ready';
    final Json chat = {'id': 8};
    s.chats[8] = chat;
    final wait = Completer<Json>();
    var count = 0;
    s.api = Telegram((r) {
      if (++count > 1) {
        return Future.value({"@type": "error", "message": "offline"});
      }
      return wait.future;
    });
    final box = s.outbox;
    box.write(chat, 'draft');
    final first = box.submit(chat, 'draft', 'draft', null);
    expect(await box.submit(chat, 'draft', 'draft', null), isNull);
    expect(count, 1);
    wait.complete({
      'id': 5,
      'sending_state': {'@type': 'messageSendingStatePending'},
    });
    await first;
    expect(box.draft(chat), '');
    expect(chat['draft_message'], isNull);
    s.update({
      '@type': 'updateMessageSendFailed',
      'old_message_id': 5,
      'message': {'chat_id': 8},
    });
    expect(box.draft(chat), 'draft');

    await expectLater(
      box.submit(chat, 'draft', 'draft', null),
      throwsStateError,
    );
    expect(box.draft(chat), 'draft');
  });
  test(
    'Admin alert checks membership and exact mention even for muted groups',
    () async {
      final s = TestSession()..me = {'id': 42};
      final Json chat = {
        'id': -1,
        'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
        'notification_settings': {'mute_for': 86400},
      };
      s.preferences.options['groups'] = false;
      Json mention(String v) => {
        'content': {
          'text': {'text': v},
        },
      };
      String status = '';
      s.api = Telegram((r) async {
        expect(r['@type'], 'getChatMember');
        expect(r['member_id']['user_id'], 42);
        return {
          'status': {'@type': 'chatMemberStatus$status'},
        };
      });
      for (final role in ['Creator', 'Administrator', 'Member']) {
        status = role;
        expect(
          await isAlarm(s, chat, mention('Bitte @AdMiN!')),
          status != 'Member',
        );
        expect(await isAlarm(s, chat, mention('@admin_bot')), false);
      }
    },
  );
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final group in [false, true]) {
      testWidgets(
        '$platform group=$group Send acknowledgment cannot erase new typing, errors keep text, reopen after success',
        (t) async {
          final s = TestSession()
            ..me = {'id': 1}
            ..state = 'Ready';
          final id = group ? -5 : 5;
          final Json chat = {
            'id': id,
            'title': 'T',
            'unread_count': 0,
            'type': group
                ? {
                    '@type': 'chatTypeSupergroup',
                    'supergroup_id': 5,
                    'is_channel': false,
                  }
                : {'@type': 'chatTypePrivate', 'user_id': 5},
            'permissions': {
              'can_send_basic_messages': true,
              'can_send_voice_notes': true,
            },
          };
          s.chats[id] = chat;
          final wait = Completer<Json>();
          int calls = 0;
          s.api = Telegram((r) async {
            if (r['@type'] == 'getChatHistory') return {'messages': []};
            if (r['@type'] == 'sendMessage') {
              calls++;
              if (calls == 1) return wait.future;
              if (calls == 2) throw StateError('offline');
              return {
                'id': calls,
                'date': 1700000000,
                'chat_id': id,
                'is_outgoing': true,
                'content': {
                  '@type': 'messageText',
                  'text': r['input_message_content']['text'],
                },
              };
            }
            return {};
          });
          final field = find.byType(TextField);
          Future<void> room() async {
            await t.pumpWidget(
              MaterialApp(
                theme: ThemeData(platform: platform),
                home: app.Room(s, chat),
              ),
            );
            await t.pumpAndSettle();
          }

          await room();
          await t.enterText(field, 'First');
          await t.pump();
          await t.tap(find.byIcon(Icons.send_rounded));
          await t.pump();
          await t.enterText(field, 'Next');
          wait.complete({
            'id': 1,
            'date': 1700000000,
            'chat_id': id,
            'is_outgoing': true,
            'content': {
              '@type': 'messageText',
              'text': {'text': 'First'},
            },
          });
          await t.pumpAndSettle();
          expect(t.widget<TextField>(field).controller!.text, 'Next');
          await t.tap(find.byIcon(Icons.send_rounded));
          await t.pumpAndSettle();
          expect(t.widget<TextField>(field).controller!.text, 'Next');
          await t.tap(find.byIcon(Icons.send_rounded));
          await t.pumpAndSettle();
          expect(t.widget<TextField>(field).controller!.text, isEmpty);
          expect(t.widget<TextField>(field).focusNode!.hasFocus, isTrue);
          expect(t.testTextInput.isVisible, isTrue);
          expect(calls, 3);
          await t.pumpWidget(const SizedBox());
          await room();
          expect(t.widget<TextField>(field).controller!.text, isEmpty);
        },
      );
    }
  }
  test(
    'Seven wallpapers and private design assignments do not modify app theme',
    () {
      final s = TestSession();
      final p = s.preferences;
      for (final name in papers) {
        expect(File('assets/papers/$name.jpg').existsSync(), true);
        p.set('wallpaper', name);
        expect(paper(p, 'wallpaper'), isNotNull);
      }
      p.set('privateSkin-5', specialSkins.last.name);
      expect(assigned(s, 5), specialSkins.last);
      expect(assigned(s, 6), isNull);
      expect(p.skin, standardSkins.first);
    },
  );
}
