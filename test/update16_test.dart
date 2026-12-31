import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mancagram/gallery.dart';
import 'package:mancagram/media_privacy.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/session.dart';
import 'package:mancagram/appearance.dart';
import 'package:mancagram/designs.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/privacy.dart';
import 'package:mancagram/skins.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/documents.dart';

import 'room_test.dart' show TestSession;

void main() {
  test(
    'Default reset preserves personal designs, chat settings, pins and privacy',
    () async {
      String saved = '';
      final p = Preferences((v) async {
        saved = v;
      }, {});
      p.folders.first.pins.add(5);
      p.options.addAll({
        'groupSkin--8': 'Graphite',
        'privateSkin-5': 'City Nights',
        'soft': true,
        'header': 'Compact',
        'orbs': false,
        'bubble': 'Classic',
        'wallpaper': 'file',
        'glassTransparency': 95,
        'preview': false,
        'density': 'normal',
      });
      p.saveDesign('Personal');
      p.restoreCrystal();
      await p.pending;
      final after = Preferences((_) async {}, jsonDecode(saved));
      expect(after.skin.name, 'Manchester Luxury');
      expect(after.options.keys.toSet(), {
        'skin',
        'preview',
        'density',
        'savedDesigns',
      });
      expect(after.savedDesigns.single['name'], 'Personal');
      expect(after.folders.first.pins, [5]);
    },
  );
  testWidgets('Close keyboard without losing query', (t) async {
    t.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => app.KeyboardDismiss(child: child!),
        home: const Scaffold(body: TextField()),
      ),
    );
    await t.enterText(find.byType(TextField), 'Keep query');
    await t.tap(find.byIcon(Icons.keyboard_arrow_down));
    await t.pumpAndSettle();
    expect(find.text('Keep query'), findsOneWidget);
    expect(
      t.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      false,
    );
  });
  for (final setting in [
    'userPrivacySettingShowStatus',
    'userPrivacySettingShowPhoneNumber',
  ]) {
    testWidgets('Restrict all clears selected exceptions on $setting', (
      t,
    ) async {
      final s = Session(0)..me = {'id': 1};
      s.users[2] = {
        'id': 2,
        'first_name': 'Contact',
        'last_name': '',
        'type': {'@type': 'userTypeRegular'},
      };
      List rules = [
        {'@type': 'userPrivacySettingRuleAllowAll'},
      ];
      s.api = Telegram((r) async {
        if (r['@type'] == 'getContacts') {
          return {'user_ids': [2]};
        }
        expect(r['setting']['@type'], setting);
        if (r['@type'] == 'setUserPrivacySettingRules') {
          rules = r['rules']['rules'];
        }
        return {'rules': rules};
      });
      await t.pumpWidget(MaterialApp(home: Privacy(s, setting, 'Privacy')));
      await t.pumpAndSettle();
      for (final label in ['Selected users only', 'Contact']) {
        await t.tap(find.text(label));
        await t.pumpAndSettle();
      }
      await t.tap(find.byIcon(Icons.check));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(rules.first['user_ids'], [2]);
      await t.tap(find.text('Nobody'));
      await t.pumpAndSettle();
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(rules, [
        {'@type': 'userPrivacySettingRuleRestrictAll'},
      ]);
    });
  }
  testWidgets('Document card respects Telegram saving restrictions', (t) async {
    final s = TestSession();
    final calls = <String>[];
    s.api = Telegram((r) async {
      calls.add(r['@type']);
      return {'can_be_saved': false};
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DocumentCard(s, {
            'id': 2,
            'chat_id': 1,
            'content': {
              'document': {
                'file_name': 'book.epub',
                'document': {'id': 3, 'size': 2048},
              },
            },
          }),
        ),
      ),
    );
    expect(find.text('book.epub'), findsOneWidget);
    expect(find.textContaining('2.0 KB'), findsOneWidget);
    await t.tap(find.byIcon(Icons.download_rounded));
    await t.pumpAndSettle();
    expect(calls, ['getMessageProperties']);
    expect(find.text('Telegram does not allow saving'), findsOneWidget);
  });
  testWidgets('Locate older quote, stay put while reading, return to newest', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 745);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = TestSession()
      ..me = {'id': 1}
      ..state = 'Ready';
    s.users[2] = {'id': 2, 'first_name': 'Contact'};
    final chat = <String, dynamic>{
      'id': 2,
      'title': 'Entry',
      'type': {'@type': 'chatTypePrivate', 'user_id': 2},
      'permissions': {'can_send_basic_messages': true},
      'unread_count': 50,
      'last_read_inbox_message_id': 10,
    };
    s.chats[2] = chat;
    Json msg(int n) => {
      'id': n,
      'chat_id': 2,
      'date': 1700000000,
      'sender_id': user(2),
      'is_outgoing': false,
      'content': {
        '@type': 'messageText',
        'text': {'text': 'Text $n', 'entities': []},
      },
      if (n == 60)
        'reply_to': {
          '@type': 'messageReplyToMessage',
          'message_id': 3,
          'chat_id': 2,
        },
    };
    s.api = Telegram((r) async {
      switch (r['@type']) {
        case 'getMessage':
          return msg(3);
        case 'getChatPinnedMessage':
          return {'@type': 'error', 'message': 'None'};
        case 'getChatHistory':
          final start = switch (r['from_message_id']) {
            0 => 60,
            31 => 30,
            _ => 0,
          };
          return {
            'messages': [
              for (int i = start; i > 0 && i > start - 30; i--) msg(i),
            ],
          };
        default:
          return {'@type': 'ok'};
      }
    });
    await t.pumpWidget(
      MaterialApp(
        theme: s.preferences.theme(Brightness.dark),
        home: app.Room(s, chat),
      ),
    );
    await t.pumpAndSettle();
    expect(
      find.text('Text 11', findRichText: true).hitTestable(),
      findsNothing,
    );
    expect(
      find.text('Text 60', findRichText: true).hitTestable(),
      findsOneWidget,
    );
    final arrow = find.byTooltip('Latest message');
    final history = find.byWidgetPredicate((w) => w is ListView && w.reverse);
    expect(arrow, findsNothing);
    await t.drag(history, const Offset(0, 340));
    await t.pumpAndSettle();
    expect(arrow, findsOneWidget);
    expect(
      t.getBottomRight(history).dy,
      lessThanOrEqualTo(t.getTopLeft(arrow).dy),
    );
    t.view.viewInsets = const FakeViewPadding(bottom: 155);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(arrow, findsNothing);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(arrow, findsOneWidget);
    await t.tap(find.byTooltip('Latest message'));
    await t.pumpAndSettle();
    expect(
      find.text('Text 60', findRichText: true).hitTestable(),
      findsOneWidget,
    );
    await t.tap(find.byType(Quote));
    await t.pump(const Duration(milliseconds: 350));
    await t.pumpAndSettle();
    final target = find.text('Text 3', findRichText: true).hitTestable();
    expect(target, findsOneWidget);
    final y = t.getCenter(target).dy;
    s.events.add({'@type': 'updateNewMessage', 'message': msg(61)});
    await t.pumpAndSettle();
    expect(t.getCenter(target).dy, y);
    await t.tap(find.byTooltip('Latest message'));
    await t.pumpAndSettle();
    expect(
      find.text('Text 61', findRichText: true).hitTestable(),
      findsOneWidget,
    );
    expect(find.byTooltip('Latest message'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await s.events.close();
  });
  test('Document picker accepts ZIP, EPUB, PDF, IPA and APK signatures, rejects disguised packages', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final ext in ['zip', 'epub', 'pdf', 'ipa', 'apk']) {
      final file = File('${dir.path}/test.$ext')
        ..writeAsStringSync(ext == 'pdf' ? '%PDF-1.6' : 'PK\x03\x04');
      expect(await documentPath(XFile(file.path), 0, 'blocked'), file.path);
      file.writeAsStringSync('invalid');
      await expectLater(
        documentPath(XFile(file.path), 0, 'blocked'),
        throwsFormatException,
      );
    }
  });
  testWidgets('Media viewer swipes between videos without starting downloads', (
    t,
  ) async {
    final s = TestSession();
    int requests = 0;
    s.api = Telegram((r) async {
      requests++;
      return {};
    });
    await t.pumpWidget(
      MaterialApp(
        home: Portraits(
          s,
          [
            for (int id in [1, 2])
              {
                'chatVideo': {
                  'video': {'id': id},
                  'duration': id,
                  'width': 9,
                  'height': 16,
                },
              },
          ],
          0,
          false,
          null,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.widget<Playback>(find.byType(Playback)).file['id'], 1);
    await t.drag(find.byType(PageView), const Offset(-650, 0));
    await t.pumpAndSettle();
    expect(t.widget<Playback>(find.byType(Playback)).file['id'], 2);
    expect(requests, 0);
  });
  testWidgets('File download progress, authorization and native export', (
    t,
  ) async {
    const channel = MethodChannel('com.mancagram.app/document');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (c) async {
          calls.add(c);
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final s = TestSession();
    final download = Completer<Json>();
    int checks = 0;
    s.api = Telegram((r) async {
      if (r['@type'] == 'downloadFile') return download.future;
      checks++;
      return {'can_be_saved': true};
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DocumentCard(s, {
            'id': 2,
            'chat_id': 1,
            'content': {
              'document': {
                'file_name': 'book.epub',
                'document': {'id': 3, 'size': 2048},
              },
            },
          }),
        ),
      ),
    );
    await t.tap(find.byIcon(Icons.download_rounded));
    await t.pump();
    s.events.add({
      '@type': 'updateFile',
      'file': {
        'id': 3,
        'local': {'downloaded_size': 1024},
      },
    });
    await t.pump();
    expect(
      t
          .widget<CircularProgressIndicator>(
            find.byType(CircularProgressIndicator),
          )
          .value,
      .5,
    );
    download.complete({
      'local': {'is_downloading_completed': true, 'path': 'pubspec.yaml'},
    });
    for (int n = 0; n < 40 && calls.isEmpty; n++) {
      await t.pump();
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 10)));
    }
    await t.pump();
    expect(checks, 2);
    expect(calls.single.arguments['name'], 'book.epub');
    expect(calls.single.method, 'export');
    await s.events.close();
  });
}
