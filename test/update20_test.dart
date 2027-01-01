import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/main.dart' as app;
import 'package:mancagram/appearance.dart';
import 'package:mancagram/timeline.dart' show MessageJumpFrame;
import 'package:mancagram/finish.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/glass.dart';
import 'package:mancagram/preferences.dart';
import 'package:mancagram/profile_parts.dart';
import 'package:mancagram/papers.dart';
import 'package:mancagram/photo_grid.dart';
import 'package:mancagram/material_settings.dart';
import 'package:mancagram/skins.dart';

import 'room_test.dart' show TestSession;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Two identities reusing the same slot keep local appearance and chat overrides after relaunch', () async {
    FlutterSecureStorage.setMockInitialValues({});
    Future<TestSession> login(int id) async {
      final s = TestSession()
        ..api = Telegram((r) async {
          expect(r['@type'], 'getMe');
          return {'id': id};
        });
      await s.identify();
      return s;
    }

    final p = (await login(1)).preferences;
    expect(p.skin.key, 'Graphite');
    p.set('sent', 0xffff2200);
    p.set('received', 0xff331199);
    p.set('soft', true);
    p.set('wallpaper', 'Golden_Butterflies');
    p.set('wallpaperShade', 60.0);
    p.set('wallpaperStrength', 24.0);
    p.set('bubble', 'Classic');
    p.set('size', 18);
    p.set('rimColor', 0xffbb2323);
    p.set('glassTransparency', 77);
    p.forChat(-7).set('sentOpacity', .25);
    p.forChat(-7).set('receivedOpacity', .9);
    p.selectSkin(standardSkins.first);
    await p.pending;
    final q = (await login(2)).preferences;
    expect(q.options.containsKey('sent'), false);
    q.set('sent', 0xff555555);
    await q.pending;
    final restored = (await login(1)).preferences;
    expect(restored.options, p.options);
    expect(restored.forChat(-7).options['sentOpacity'], .25);
    expect(restored.forChat(-7).options['receivedOpacity'], .9);
    expect(restored.forChat(-8).options['sentOpacity'], null);
    expect((await login(2)).preferences.options['sent'], 0xff555555);
  });
  test('Only chat backgrounds can select the thirteen supplied images', () {
    final p = Preferences((_) async {}, {});
    expect([...extraStandard, ...luxuryPapers].length, 19);
    for (final key in [...extraStandard, ...luxuryPapers]) {
      expect(File(paperFile(key)).existsSync(), true);
      p.set('wallpaper', key);
      p.set('listArt', key);
      expect(paper(p, 'wallpaper'), isA<AssetImage>());
      expect(paper(p, 'listArt'), isNull);
    }
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      '$platform preview separates color, global controls, background and dimming',
      (t) async {
        final s = TestSession()..me = {'id': 1, 'first_name': 'Test'};
        final p = s.preferences;
        p.set('wallpaper', 'Crystal_Sky');
        p.set('sent', 0xff663399);
        p.set('received', 0xffaa9988);
        await t.pumpWidget(
          MaterialApp(
            theme: p.theme(Brightness.dark).copyWith(platform: platform),
            home: MaterialSettings(s),
          ),
        );
        await t.pumpAndSettle();
        for (final key in [
          'sentOpacity',
          'receivedOpacity',
          'wallpaperStrength',
          'glassTransparency',
        ]) {
          final slider = find.byKey(ValueKey(key));
          await t.ensureVisible(slider);
          await t.pumpAndSettle();
          t.widget<Slider>(slider).onChanged!(key == 'sentOpacity' ? 70 : 40);
          await t.pumpAndSettle();
        }
        p.set('wallpaperShade', 100);
        await t.pumpAndSettle();
        expect(
          t.widget<ColoredBox>(find.byKey(const ValueKey('room-shade'))).color,
          Colors.black,
        );
        final image = find.byType(BackdropScene);
        expect(
          t
              .widget<Opacity>(
                find
                    .descendant(of: image, matching: find.byType(Opacity))
                    .first,
              )
              .opacity,
          .6,
        );
        p.set('wallpaperShade', 0);
        await t.pumpAndSettle();
        expect(
          t
              .widget<ColoredBox>(find.byKey(const ValueKey('room-shade')))
              .color
              .a,
          0,
        );
        final bubbles = t
            .widgetList<Glass>(
              find.descendant(
                of: find.byType(Bubble),
                matching: find.byType(Glass),
              ),
            )
            .toList();
        expect(bubbles.first.opacity, .6);
        expect(bubbles.last.opacity, closeTo(.3, .001));
        expect(bubbles.last.color, const Color(0xff663399));
        await t.pumpWidget(
          MaterialApp(home: MaterialSettings(s, borders: true)),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Gold'));
        await t.pumpAndSettle();
        expect(trimOf(p).color, const Color(0xffffcc65));
        await t.tap(find.byType(Switch).first);
        await t.pumpAndSettle();
        expect(trimOf(p).enabled, false);
      },
    );
    for (final private in [true, false]) {
      testWidgets(
        '$platform paperclip, mention hold, private=$private message link and older history',
        (t) async {
          t.view.physicalSize = const Size(750, 1450);
          t.view.devicePixelRatio = 2;
          addTearDown(t.view.reset);
          final s = TestSession()
            ..me = {'id': 1, 'first_name': 'Test'}
            ..state = 'Ready';
          final chat = s.chats[-7] = {
            'id': -7,
            'title': 'Group',
            'unread_count': 12,
            'unread_mention_count': 2,
            'type': {
              '@type': 'chatTypeSupergroup',
              'supergroup_id': 8,
              'is_channel': false,
            },
            'permissions': {
              'can_send_basic_messages': true,
              'can_send_photos': true,
              'can_send_videos': true,
              'can_send_documents': true,
              'can_send_polls': true,
            },
          };
          s.users[2] = {'id': 2, 'first_name': 'Member'};
          Json msg(int i) => {
            'id': i,
            'chat_id': -7,
            'date': 1700000000 + i,
            'sender_id': user(2),
            'is_outgoing': false,
            'content': {
              '@type': 'messageText',
              'text': {'text': 'Message $i', 'entities': []},
            },
          };
          final url = !private
              ? 'https://t.me/example/8'
              : 'https://t.me/c/8/8';
          var allowed = true;
          final source = s.chats[-81] = {
            ...chat,
            'title': 'Other group',
            'id': -81,
            'last_message': {'id': 9999},
          };
          final calls = <Json>[];
          s.api = Telegram((r) async {
            calls.add(r);
            switch (r['@type']) {
              case 'getMessageProperties':
                return {
                  'can_get_link': allowed,
                  'can_be_forwarded': true,
                  'can_be_copied': true,
                };
              case 'getMessageLink':
                return {'link': url};
              case 'getInternalLinkType':
                return {'@type': 'internalLinkTypeMessage'};
              case 'getMessageLinkInfo':
                return {
                  'chat_id': source['id'],
                  'message': {...msg(8), 'chat_id': source['id']},
                };
              case 'getChatHistory':
                if (r['chat_id'] == source['id']) {
                  final from = r['from_message_id'];
                  final top = from == 0 ? 9999 : from - r['offset'];
                  return {
                    'messages': [
                      for (int k = top; k > 0 && k > top - 50; k--)
                        {...msg(k), 'chat_id': source['id']},
                    ],
                  };
                }
                final int end = r['from_message_id'] == 0
                    ? 100
                    : r['from_message_id'] - 1;
                return {
                  'messages': [
                    for (int i = end; i > end - 50 && i > 0; i--) msg(i),
                  ],
                };
              case 'searchChatMessages':
                return {'messages': <Json>[]};
              case 'getChatMember':
                return {
                  'status': {'@type': 'chatMemberStatusMember'},
                };
              case 'getChatAdministrators':
                return {'administrators': []};
            }
            return {'@type': 'ok'};
          });
          final messenger = t.binding.defaultBinaryMessenger;
          messenger.setMockMethodCallHandler(
            photosBridge,
            (r) async => switch (r.method) {
              'access' => true,
              'albums' => [
                {'id': '', 'name': 'Library'},
              ],
              'page' => [
                {'id': '1', 'size': 20},
                {'id': 'video:2', 'size': 10},
              ],
              _ => null,
            },
          );
          String? copied;
          messenger.setMockMethodCallHandler(SystemChannels.platform, (
            r,
          ) async {
            if (r.method == 'Clipboard.setData') copied = r.arguments['text'];
            return null;
          });
          addTearDown(() {
            messenger.setMockMethodCallHandler(photosBridge, null);
            messenger.setMockMethodCallHandler(SystemChannels.platform, null);
          });
          await t.pumpWidget(
            MaterialApp(
              theme: s.preferences
                  .theme(Brightness.dark)
                  .copyWith(platform: platform),
              builder: (_, child) => Finish.from(s.preferences, child!),
              home: app.Room(s, chat),
            ),
          );
          await t.pumpAndSettle();
          calls.clear();
          final at = find.byKey(const ValueKey('room-mention'));
          await t.longPress(at);
          await t.pumpAndSettle();
          expect(
            calls
                .where((r) => r['@type'] == 'readAllChatMentions')
                .single['chat_id'],
            -7,
          );
          expect(calls.any((r) => r['@type'] == 'searchChatMessages'), false);
          s.update({
            '@type': 'updateChatUnreadMentionCount',
            'chat_id': -7,
            'unread_mention_count': 0,
          });
          await t.pumpAndSettle();
          expect(at, findsNothing);
          expect(chat['unread_count'], 12);
          await t.tap(find.byIcon(Icons.attach_file));
          await t.pumpAndSettle();
          expect(find.byType(PhotoGrid), findsOneWidget);
          expect(find.byType(PhotoTile), findsNWidgets(2));
          expect(find.text('Files'), findsOneWidget);
          await t.tap(find.byType(PhotoTile).first);
          await t.pumpAndSettle();
          expect(find.text('Spoiler'), findsOneWidget);
          await t.tap(find.byType(PhotoTile).at(1));
          await t.pumpAndSettle();
          expect(find.textContaining('Send · 2'), findsOneWidget);
          final handle = find.byKey(const ValueKey('gallery-handle'));
          final start = t.getTopLeft(handle).dy;
          await t.drag(handle, const Offset(0, -225));
          await t.pumpAndSettle();
          expect(t.getTopLeft(handle).dy, lessThan(start));
          await t.drag(handle, const Offset(0, 600));
          await t.pumpAndSettle();
          expect(find.byType(PhotoGrid), findsNothing);
          await t.tap(find.byIcon(Icons.attach_file));
          await t.pumpAndSettle();
          await t.tap(find.byIcon(Icons.close).last);
          await t.pumpAndSettle();
          chat['has_protected_content'] = private;
          await t.longPress(find.text('Message 100'));
          await t.pumpAndSettle();
          expect(find.text('Forward'), private ? findsNothing : findsOneWidget);
          expect(find.text('Copy'), private ? findsNothing : findsOneWidget);
          await t.tap(find.text('Copy link'));
          await t.pumpAndSettle();
          expect(copied, url);
          expect(find.text('Message link copied'), findsOneWidget);
          await t.pump(const Duration(seconds: 2));
          await t.pumpAndSettle();
          allowed = false;
          await t.longPress(find.text('Message 100'));
          await t.pumpAndSettle();
          expect(find.text('Copy link'), findsNothing);
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
          chat['has_protected_content'] = false;
          expect(
            calls.singleWhere(
              (r) => r['@type'] == 'getMessageLink',
            )['message_id'],
            100,
          );
          unawaited(followLink(t.element(find.text('Message 100')), s, url));
          await t.pumpAndSettle();
          expect(find.text('Message 8').hitTestable(), findsOneWidget);
          final frame = find.ancestor(
            of: find.text('Message 8'),
            matching: find.byWidgetPredicate(
              (w) => w is CustomPaint && w.foregroundPainter is MessageJumpFrame,
            ),
          );
          final paint = t.widget<CustomPaint>(frame).foregroundPainter! as MessageJumpFrame;
          expect(paint.progress.isCompleted, isTrue);
          expect(paint.intensity, 0);
          final pages = calls.where(
            (r) =>
                r['@type'] == 'getChatHistory' && r['chat_id'] == source['id'],
          );
          expect(pages.first['from_message_id'], 8);
          expect(pages.first['offset'], -20);
          await t.tap(find.byTooltip('Latest message'));
          await t.pumpAndSettle();
          expect(find.text('Message 9999').hitTestable(), findsOneWidget);
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump(const Duration(seconds: 2));
        },
      );
    }
  }
}
