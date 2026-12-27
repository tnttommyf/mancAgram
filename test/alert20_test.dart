import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/alerts.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/main.dart' as app;

import 'room_test.dart' show TestSession;

void main() {
  for (final category in ['private', 'groups', 'channels']) {
    test(
      '$category inherited sound ignores unused zero, independent of badge',
      () {
        final config = <String, dynamic>{
          'use_default_sound': true,
          'sound_id': '0',
        };
        final opts = <String, dynamic>{'tone:$category': 'bell'};
        NotificationDetails details({
          bool foreground = false,
          bool silent = false,
          String scope = '-1',
        }) => messageDetails(
          opts,
          category: category,
          id: 7,
          slot: 0,
          foreground: foreground,
          admin: false,
          silentMessage: silent,
          soundId: effectiveSound(config, {'sound_id': scope}),
        );
        for (final fg in [true, false]) {
          final d = details(foreground: fg);
          expect(d.iOS!.presentSound, true);
          expect(d.iOS!.sound, 'bell.wav');
          expect(d.iOS!.presentBadge, false);
          expect(d.android!.channelShowBadge, false);
          expect(d.android!.playSound, true);
          expect(d.iOS!.presentBanner, !fg);
          expect(d.iOS!.presentAlert, !fg);
          expect(d.android!.importance,
              fg ? Importance.defaultImportance : Importance.high);
          expect(d.android!.priority,
              fg ? Priority.defaultPriority : Priority.high);
          expect(d.android!.sound!.sound, 'bell');
        }
        final channel = details().android!.channelId;
        opts['tone:chat-7'] = 'pulse';
        expect(details().android!.channelId, isNot(channel));
        expect(details().iOS!.sound, 'pulse.wav');
        expect(details(silent: true).android!.playSound, false);
        expect(details(scope: '0').iOS!.presentSound, false);
        opts['receiveSound'] = false;
        expect(details(foreground: true).android!.playSound, false);
        expect(details().android!.playSound, true);
        config['use_default_sound'] = false;
        expect(details().iOS!.presentSound, false);
        expect(details().android!.sound, isNull);
      },
    );
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets(
        '$platform $category notification tap fills history after one cached row',
        (t) async {
          final s = TestSession()
            ..me = {'id': 1, 'first_name': 'Test'}
            ..state = 'Ready';
          app.accounts.sessions[0] = s;
          addTearDown(() {
            app.accounts.sessions.clear();
            pendingTap = null;
          });
          s.users[2] = {'id': 2, 'first_name': 'Someone'};
          s.chats[7] = {
            'id': 7,
            'title': 'Entry',
            'type': category == 'private'
                ? {'@type': 'chatTypePrivate', 'user_id': 2}
                : {
                    '@type': 'chatTypeSupergroup',
                    'supergroup_id': 5,
                    'is_channel': category == 'channels',
                  },
            'permissions': {'can_send_basic_messages': true},
          };
          Json item(int id) => {
            'id': id,
            'chat_id': 7,
            'date': 1700000000 + id,
            'sender_id': user(2),
            'is_outgoing': false,
            'content': {
              '@type': 'messageText',
              'text': {'text': 'Message $id'},
            },
          };
          final cursors = <int>[];
          s.api = Telegram((r) async {
            if (r['@type'] == 'getChatHistory') {
              final int from = r['from_message_id'];
              expect(r['only_local'], false);
              cursors.add(from);
              if (from == 0) {
                return {
                  'messages': [
                    item(
                      category == 'private'
                          ? 9
                          : category == 'groups'
                          ? 11
                          : 10,
                    ),
                  ],
                };
              }
              if (r['offset'] < 0) {
                return {
                  'messages': [item(11), item(10)],
                };
              }
              if (from == 11) {
                return {
                  'messages': [item(11), item(10)],
                };
              }
              if (from == 10 && cursors.where((i) => i == 10).length == 1) {
                return {
                  'messages': [item(10)],
                };
              }
              return {
                'messages': [
                  if (from == 10)
                    for (int i = 10; i >= 1; i--) item(i),
                ],
              };
            }
            return switch (r['@type']) {
              'getChatMember' => {
                'status': {'@type': 'chatMemberStatusMember'},
              },
              'getChatAdministrators' => {'administrators': []},
              'searchChatMessages' => {'messages': []},
              _ => {'@type': 'ok'},
            };
          });
          pendingTap = '0:1:7:10';
          unawaited(openAlert());
          await t.pumpWidget(
            MaterialApp(
              navigatorKey: alertNav(s),
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              builder: (_, child) => Finish.from(s.preferences, child!),
              home: const SizedBox(),
            ),
          );
          await t.pumpAndSettle();
          expect(pendingTap, isNull);
          expect(find.byType(app.Room), findsOneWidget);
          expect(cursors, contains(10));
          for (final id in [9, 10, 11]) {
            expect(
              find.text('Message $id', findRichText: true),
              findsOneWidget,
            );
          }
          await t.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
