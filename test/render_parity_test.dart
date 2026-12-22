import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/design_menu.dart';
import 'package:mancagram/finish.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/skins.dart';
import 'package:flutter/foundation.dart';

import 'package:mancagram/login.dart';
import 'package:mancagram/profile.dart';
import 'package:mancagram/session.dart';
import 'package:mancagram/style_picker.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

void main() {
  testWidgets('iPhone and Android render the same shared surfaces', (t) async {
    t.view.physicalSize = const Size(375, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = TestSession()
      ..me = {'id': 5, 'first_name': 'Test'}
      ..state = 'Ready';
    for (int i = 1; i <= 5; i++) {
      s.chats[i] = {
        'id': i,
        'title': 'Test $i',
        'unread_count': i,
        'positions': [
          {
            'list': {'@type': 'chatListMain'},
            'order': '$i',
          },
        ],
        'last_read_outbox_message_id': 4,
        'last_message': {
          'id': i,
          'date': 1700000000 + i,
          'is_outgoing': true,
          'content': {
            '@type': 'messageText',
            'text': {'text': 'Message $i'},
          },
        },
      };
    }
    app.accounts.sessions[0] = s;
    final p = s.preferences;

    addTearDown(app.accounts.sessions.clear);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    s.users[1] = {
      'id': 1,
      'first_name': 'Test',
      'type': {'@type': 'userTypeRegular'},
    };
    s.chats[5]!.addAll({
      'type': {'@type': 'chatTypeSupergroup', 'is_channel': false},
      'unread_mention_count': 1,
      'notification_settings': {'mute_for': 100},
    });
    s.chats[5]!['last_message']['sender_id'] = user(1);
    s.chats[1]!.addAll({
      'type': {'@type': 'chatTypePrivate', 'user_id': 1},
      'permissions': {'can_send_basic_messages': true},
    });
    s.chats[1]!['last_message'].addAll({'chat_id': 1, 'sender_id': user(5)});
    s.api = Telegram(
      (r) async => switch (r['@type']) {
        'getUser' => s.users[1]!,
        'getUserProfilePhotos' => {'photos': <Json>[]},
        'getGroupsInCommon' => {'chat_ids': <int>[]},
        'getChatHistory' => {
          'messages': [s.chats[1]!['last_message']],
        },
        'getChatPinnedMessage' => {'@type': 'error', 'message': 'Not found'},
        _ => {'@type': 'ok'},
      },
    );
    Future<void> compare(
      Widget screen,
      String label,
      Brightness brightness,
    ) async {
      Uint8List? reference;
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        debugDefaultTargetPlatformOverride = platform;
        final key = GlobalKey();
        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              theme: p.theme(brightness),
              home: Finish.from(p, screen),
            ),
          ),
        );
        await t.pumpAndSettle();

        // Wait for actual image decoding, including the first cold cache run.
        for (var retry = 0; retry < 100; retry++) {
          if (t
              .widgetList<RawImage>(find.byType(RawImage))
              .every((image) => image.image != null)) {
            break;
          }
          await t.runAsync(
            () => Future.delayed(const Duration(milliseconds: 20)),
          );
          await t.pumpAndSettle();
        }
        expect(
          t
              .widgetList<RawImage>(find.byType(RawImage))
              .every((image) => image.image != null),
          isTrue,
          reason: label,
        );
        final pixels = await t.runAsync(() async {
          final img =
              await (key.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 1);
          final buf = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
          img.dispose();
          return buf!.buffer.asUint8List();
        });
        expect(pixels, isNotNull);
        reference ??= pixels;
        expect(listEquals(reference, pixels), isTrue, reason: label);
      }
    }

    for (final skin in [
      standardSkins.first,
      ...specialSkins.where((e) => e.art?.startsWith('f') ?? false),
    ]) {
      p.selectSkin(skin);
      for (final soft in [false, true]) {
        p.options['soft'] = soft;

        await compare(
          const app.Home(),
          '${skin.name} soft=$soft',
          Brightness.dark,
        );
      }
    }
    p.selectSkin(standardSkins.first);
    for (final soft in [false, true]) {
      p.options['soft'] = soft;
      for (final brightness in Brightness.values) {
        for (final screen in <Widget>[
          Scaffold(body: Login(Session(1)..state = 'WaitPhoneNumber')),
          Appearance(p, s.slot),
          DesignMenu(s),
          StylePicker(s),
          Profile(s, 1),
          app.Room(s, s.chats[1]!),
        ]) {
          await compare(
            screen,
            '${screen.runtimeType} soft=$soft $brightness',
            brightness,
          );
        }
      }
    }
    await t.pumpWidget(const SizedBox.shrink());
    await s.events.close();
  }, timeout: const Timeout(Duration(minutes: 3)));
}
