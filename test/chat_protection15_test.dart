import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/chat_guard.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  test('Use the TDLib group switch in both directions', () async {
    final requests = <Json>[];
    final api = Telegram((request) async {
      requests.add(request);
      return {'@type': 'ok'};
    });
    for (final flag in [true, false]) {
      await api.protection(-55, flag);
      expect(requests.last, {
        '@type': 'toggleChatHasProtectedContent',
        'chat_id': -55,
        'has_protected_content': flag,
      });
    }
  });

  testWidgets('A rejected group shield never shows the protected surface', (t) async {
    final s = TestSession()
      ..me = {'id': 1}
      ..state = 'Ready';
    addTearDown(s.events.close);
    final Json chat = {'id': -73, 'has_protected_content': true};
    s.chats[-73] = chat;
    s.api = Telegram((request) async => Json.from(chat));
    const channel = MethodChannel('com.mancagram.app/story-protection');
    final messenger = t.binding.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      throw PlatformException(code: 'PROTECTION');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(MaterialApp(
      home: ChatGuard(s, chat, const Text('group body'), forceNative: true),
    ));
    await t.pumpAndSettle();
    expect(find.text('group body'), findsNothing);
    expect(calls.single.arguments, 'protectedGroup');
    s.update({
      '@type': 'updateChatHasProtectedContent',
      'chat_id': -73,
      'has_protected_content': false,
    });
    await t.pumpAndSettle();
    expect(find.text('group body'), findsOneWidget);
    expect(calls, hasLength(1));
  });

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('No unguarded first frame or stale group result on $platform', (t) async {
      final s = TestSession()
        ..me = {'id': 1}
        ..state = 'Ready';
      addTearDown(s.events.close);
      final replies = <int, Completer<Json>>{};
      for (final id in [-10, -20]) {
        s.chats[id] = {'id': id, 'has_protected_content': false};
        replies[id] = Completer<Json>();
      }
      s.api = Telegram((request) => replies[request['chat_id']]!.future);
      const channel = MethodChannel('com.mancagram.app/story-protection');
      final messenger = t.binding.defaultBinaryMessenger;
      final calls = <String>[];
      final scopes = <Object?>[];
      final entered = Completer<void>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        scopes.add(call.arguments);
        if (call.method == 'enter') await entered.future;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Widget room(int id) => MaterialApp(
        theme: ThemeData(platform: platform),
        home: ChatGuard(
          s,
          s.chats[id]!,
          Builder(
            builder: (c) => Text(ChatGuard.protectedOf(c) ? 'secure' : 'plain'),
          ),
          forceNative: true,
        ),
      );
      await t.pumpWidget(room(-10));
      expect(find.text('plain'), findsNothing);
      await t.pumpWidget(room(-20));
      replies[-10]!.complete({'id': -10, 'has_protected_content': false});
      await t.pump();
      expect(find.text('plain'), findsNothing);
      s.update({
        '@type': 'updateChatHasProtectedContent',
        'chat_id': -20,
        'has_protected_content': true,
      });
      replies[-20]!.complete({'id': -20, 'has_protected_content': false});
      await t.pump();
      expect(find.text('plain'), findsNothing);
      expect(find.text('secure'), findsNothing);
      entered.complete();
      await t.pumpAndSettle();
      expect(find.text('secure'), findsOneWidget);
      expect(calls, ['enter']);
      s.update({
        '@type': 'updateChatHasProtectedContent',
        'chat_id': -20,
        'has_protected_content': false,
      });
      await t.pumpAndSettle();
      expect(find.text('plain'), findsOneWidget);
      expect(calls, ['enter', 'leave']);
      expect(scopes, ['protectedGroup', 'protectedGroup']);
    });
  }
}
