import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/appearance.dart';

class TestSession extends Session {
  TestSession() : super(0);
  final events = StreamController<Json>.broadcast();
  final dispatched = <Json>[];
  @override
  Stream<Json> get updates => events.stream;
  @override
  void dispatch(Json request) => dispatched.add(request);
}

void main() {
  for (final kind in [
    'private',
    'group',
    'bot',
    'channel',
    'saved',
    'timeout',
    'pending',
  ]) {
    testWidgets('open $kind from list, pinned photo, read and back', (t) async {
      t.view.physicalSize = const Size(375, 745);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = TestSession()
        ..me = {'id': 1, 'first_name': 'Me'}
        ..state = 'Ready';
      app.accounts.sessions[0] = s;
      addTearDown(app.accounts.sessions.clear);
      s.users[2] = {
        'id': 2,
        'first_name': 'Name',
        'type': {'@type': kind == 'bot' ? 'userTypeBot' : 'userTypeRegular'},
      };
      final channel = kind == 'channel',
          group = kind == 'group',
          saved = kind == 'saved';
      final id = channel || group
          ? -1002
          : saved
          ? 1
          : 2;
      Json message(int mid, String text) => {
        '@type': 'message',
        'id': mid,
        'date': 1700000000,
        'chat_id': id,
        'is_outgoing': mid > 10,
        'sender_id': channel
            ? {'@type': 'messageSenderChat', 'chat_id': id}
            : user(saved || mid > 10 ? 1 : 2),
        'content': {
          '@type': 'messageText',
          'text': {'text': text, 'entities': []},
        },
      };
      final chat = <String, dynamic>{
        'id': id,
        'title': 'Entry',
        'positions': [
          {
            'list': {'@type': 'chatListMain'},
            'order': '42',
          },
        ],
        'type': channel || group
            ? {
                '@type': 'chatTypeSupergroup',
                'supergroup_id': 3,
                'is_channel': channel,
              }
            : {'@type': 'chatTypePrivate', 'user_id': id},
        'permissions': {
          'can_send_basic_messages': !channel,
          'can_send_voice_notes': !channel,
        },
        'unread_count': 1,
        'last_message': message(10, 'Last'),
      };
      s.chats[id] = chat;
      if (kind == 'private') {
        s.preferences.options.addAll({
          'wallpaper': false,
          'room': 'invalid',
          'size': false,
          'blur': '4',
        });
      }
      final requests = <Json>[];
      final pending = Completer<Json>();
      s.api = Telegram((r) async {
        requests.add(r);
        switch (r['@type']) {
          case 'getChatPinnedMessage':
            return {
              'id': 10,
              'content': {
                '@type': 'messagePhoto',
                'photo': {
                  'sizes': [
                    {
                      'photo': {'id': 1},
                    },
                  ],
                },
              },
            };
          case 'getChatHistory':
            if (kind == 'pending' ||
                (kind == 'timeout' &&
                    requests
                            .where((e) => e['@type'] == 'getChatHistory')
                            .length ==
                        1)) {
              return pending.future;
            }
            return {
              'messages': [
                message(10, 'Message content'),
                if (kind == 'group') ...[
                  {
                    ...message(9, ''),
                    'content': {
                      '@type': 'messagePhoto',
                      'photo': {
                        'sizes': [
                          {
                            'photo': {'id': 888},
                          },
                        ],
                      },
                    },
                  },
                  {
                    ...message(8, ''),
                    'content': {
                      '@type': 'messageVideo',
                      'video': {
                        'video': {'id': 889},
                      },
                    },
                  },
                  {
                    ...message(7, ''),
                    'content': {
                      '@type': 'messageCustomServiceAction',
                      'text': 'Action',
                    },
                  },
                  {
                    ...message(6, ''),
                    'content': {
                      '@type': 'messagePhoto',
                      'photo': {'sizes': []},
                    },
                  },
                ],
              ],
            };
          case 'getChatMember':
            return {
              'status': {'@type': 'chatMemberStatusMember'},
            };
          case 'getChatAdministrators':
            return {'administrators': []};
          case 'sendMessage':
            return message(11, r['input_message_content']['text']['text']);
          case 'downloadFile':
            throw StateError('offline');
          default:
            return {'@type': 'ok'};
        }
      });
      await t.pumpWidget(
        MaterialApp(
          theme: s.preferences
              .theme(group ? Brightness.dark : Brightness.light)
              .copyWith(platform: TargetPlatform.iOS),
          home: const app.Home(),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text(kind == 'saved' ? 'mancSpace' : 'Entry').last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
      if (kind == 'timeout') {
        await t.pump(const Duration(seconds: 16));
        await t.pump();
        await t.tap(find.text('Retry'));
      }
      if (kind != 'pending') {
        await t.pumpAndSettle();
        expect(
          find.text('Message content', findRichText: true),
          findsOneWidget,
        );
        expect(requests.any((r) => r['@type'] == 'viewMessages'), isTrue);
        if (kind == 'group') {
          expect(find.byTooltip('Retry photo'), findsOneWidget);
          expect(find.byIcon(Icons.play_circle_fill), findsOneWidget);
          await t.tap(find.byIcon(Icons.play_circle_fill));
          await t.pump(const Duration(milliseconds: 500));
          await t.pumpAndSettle();
          expect(requests.map((r) => r['file_id']), contains(889));
          expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
        }
        if (!channel) {
          if (group || kind == 'private') {
            s.update({
              '@type': 'updateChatAction',
              'chat_id': id,
              'sender_id': user(2),
              'action': {'@type': 'chatActionTyping'},
            });
            await t.pump();
            expect(find.textContaining(RegExp(group ? 'Name (is typing|schreibt)' : '^(typing|schreibt) …')), findsOneWidget);
            s.update({
              '@type': 'updateChatAction',
              'chat_id': id,
              'sender_id': user(2),
              'action': {'@type': 'chatActionCancel'},
            });
            await t.pump();
            expect(find.textContaining(RegExp('(typing|schreibt) …')), findsNothing);
          }
          await t.enterText(find.byType(TextField), 'Outgoing');
          await t.pumpAndSettle();
          await t.tap(find.byIcon(Icons.send_rounded));
          await t.pumpAndSettle();
          final actions = s.dispatched.where((v) => v['@type'] == 'sendChatAction');
          expect(actions.map((v) => v['action']['@type']),
              saved ? isEmpty : ['chatActionTyping', 'chatActionCancel']);
          expect(find.text('Outgoing', findRichText: true), findsOneWidget);
          expect(
            t.widget<TextField>(find.byType(TextField)).controller!.text,
            isEmpty,
          );
          expect(
            t.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
            true,
          );
          expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
          expect(chat['draft_message'], isNull);
          expect(
            s.dispatched.lastWhere(
              (v) => v['@type'] == 'setChatDraftMessage',
            )['draft_message'],
            isNull,
          );

          expect(
            requests.singleWhere((r) => r['@type'] == 'sendMessage')['chat_id'],
            id,
          );
        }
      }
      await t.tap(find.byIcon(Icons.arrow_back_ios_new));
      await t.pumpAndSettle();
      expect(
        find.text(kind == 'saved' ? 'mancSpace' : 'Entry').last,
        findsOneWidget,
      );
      expect(find.byType(app.Room), findsNothing);
      pending.complete({'messages': []});
      await t.pump();
      expect(s.dispatched.last['@type'], 'closeChat');
      expect(t.takeException(), isNull);
      await s.events.close();
    });
  }
}
