import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/chat_guard.dart';
import 'package:mancagram/group.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  for (final role in ['Creator', 'Administrator', 'Member', 'Mismatch']) {
    test('Server verification for group protection $role', () async {
      final s = TestSession()..me = {'id': 47};
      addTearDown(s.events.close);
      final Json chat = {'id': -303, 'has_protected_content': false};
      s.chats[-303] = chat;
      final changes = <Json>[];
      s.api = Telegram((r) async {
        expect(r['chat_id'], -303);
        switch (r['@type']) {
          case 'getChatMember':
            expect(r['member_id'], user(47));
            return {
              'status': {
                '@type':
                    'chatMemberStatus${role == "Mismatch" ? "Creator" : role}',
              },
            };
          case 'toggleChatHasProtectedContent':
            changes.add(r);
            return {'@type': 'ok'};
          case 'getChat':
            return {
              'id': -303,
              'has_protected_content': role == 'Mismatch'
                  ? false
                  : changes.last['has_protected_content'],
            };
          default:
            fail('unexpected request');
        }
      });
      if (role == 'Creator') {
        await setGroupProtection(s, chat, true);
        expect(s.contentProtected(-303), isTrue);
        expect(await s.exportRights({'chat_id': -303}), isEmpty);
        await setGroupProtection(s, chat, false);
        expect(changes.map((m) => m['has_protected_content']), [true, false]);
      } else {
        await expectLater(setGroupProtection(s, chat, true), throwsStateError);
        expect(changes.length, role == 'Mismatch' ? 1 : 0);
      }
      expect(chat['has_protected_content'], isFalse);
    });
  }
  for (final platform in TargetPlatform.values.where(
    (v) => v == TargetPlatform.android || v == TargetPlatform.iOS,
  )) {
    testWidgets(
      'Cover chat while native guard starts and follow live Telegram changes $platform',
      (t) async {
        final s = TestSession();
        addTearDown(s.events.close);
        final Json chat = {'id': -55, 'has_protected_content': true};
        s.chats[-55] = chat;
        const channel = MethodChannel('com.mancagram.app/story-protection');
        final messenger = t.binding.defaultBinaryMessenger;
        final calls = <String>[];
        final ready = Completer<void>();
        messenger.setMockMethodCallHandler(channel, (c) async {
          calls.add(c.method);
          await ready.future;
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: platform),
            home: ChatGuard(s, chat, const Text('private'), forceNative: true),
          ),
        );
        expect(find.text('private'), findsNothing);
        ready.complete();
        await t.pumpAndSettle();
        expect(find.text('private'), findsOneWidget);
        for (final value in [false, true]) {
          s.update({
            '@type': 'updateChatHasProtectedContent',
            'chat_id': -55,
            'has_protected_content': value,
          });
          await t.pumpAndSettle();
        }
        await t.pumpWidget(const SizedBox());
        await t.pump();
        expect(calls, ['enter', 'leave', 'enter', 'leave']);
      },
    );
  }
}
