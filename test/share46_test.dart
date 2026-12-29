import 'dart:io';
import 'package:flutter/services.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/share_inbox.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('One or several gallery photos: only an explicit caption, no filenames',()async{
    final dir=await Directory.systemTemp.createTemp();
    addTearDown(()=>dir.delete(recursive:true));
    const channel=MethodChannel('plugins.flutter.io/path_provider');
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel,(call)async=>dir.path);
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    final a=await File('assets/world.png').copy('${dir.path}/IMG.png');
    final b=await a.copy('${dir.path}/IMG.tmp');
    final one=await sharePayload([a.path],1,'error','IMG.png','');
    expect(one.single['@type'],'inputMessagePhoto');
    expect(one.single.containsKey('caption'),isFalse);
    final two=await sharePayload([a.path,b.path],1,'error','IMG.png','Hallo');
    expect(two.map((x)=>x['@type']),['inputMessagePhoto','inputMessagePhoto']);
    expect(two.first['caption']['text'],'Hallo');
    expect(two.last.containsKey('caption'),isFalse);
    expect(two.first['photo']['photo']['path'],isNot(two.last['photo']['photo']['path']));
  });
  test('Shared text is preserved at emoji boundaries', () {
    final input = '${'a' * 4095}👩🏾‍💻 link';
    final rows = splitText(input).toList();
    expect(rows.first.length, 4095);
    expect(rows.join(), input);
  });
  test('Shared PDF, GIF and audio keep file kinds', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    for (final x in [
      ('x.pdf', '%PDF-1.6\n', 'Document'),
      ('x.gif', 'GIF89a\u0001\u0000\u0001\u0000', 'Animation'),
      ('x.mp3', 'ID3', 'Audio'),
    ]) {
      final f = await File('${dir.path}/${x.$1}')
          .writeAsBytes(utf8.encode(x.$2));
      expect(
        (await shareFile(f.path, 0, 'error'))['@type'],
        'inputMessage${x.$3}',
      );
    }
  });
  test(
    'Pinned, recent, other groups and self without duplicate recipients',
    () {
      final s = TestSession()..me = {'id': 91};
      addTearDown(s.events.close);
      s.preferences.folders.first.pins.addAll([3, 1]);
      for (final id in [1, 2, 3, -4, -5, 91]) {
        s.chats[id] = {
          'id': id,
          'title': 'Entry $id',
          'type': {'@type': id < 0 ? 'chatTypeSupergroup' : 'chatTypePrivate'},
          'permissions': {'can_send_basic_messages': true},
          if (id != 91)
            'positions': [
              {
                'list': {'@type': 'chatListMain'},
                'order': '42',
              },
            ],
          if (id != -5)
            'last_message': {
              'date': id == 91 ? 1 : 100 + id.abs(),
              'text': 'private',
            },
        };
      }
      final rows = shareChats(s);
      expect(rows.map((v) => v['id']), [3, 1, -4, 2, 91, -5]);
      expect(shareRecipient(s, s.chats[91]!), {
        'title': 'mancSpace',
        'id': '91',
      });
      expect(
        shareRecipient(s, rows.first).keys,
        unorderedEquals(['title', 'id']),
      );
    },
  );
  testWidgets(
    'Only confirmed extension selections send once through the active session',
    (t) async {
      final s = TestSession()
        ..me = {'id': 7}
        ..state = 'Ready';
      addTearDown(s.events.close);
      final calls = <String>[];
      s.api = Telegram((r) async {
        calls.add(r['@type']);
        if (r['@type'] == 'createPrivateChat') {
          return {
            'id': 7,
            'type': {'@type': 'chatTypePrivate', 'user_id': 7},
          };
        }
        expect(r['chat_id'], 7);
        return {'id': 43};
      });
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => Navigator.push(
                c,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ShareReview(s, [], 'Test', '', {7}, confirmed: true),
                ),
              ),
              child: const Text('Launch'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Launch'));
      await t.pumpAndSettle();
      expect(calls, ['createPrivateChat', 'sendMessage']);
      expect(find.text('Launch'), findsOneWidget);
    },
  );
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'No dispatch before explicit send, search, note, two recipients $platform',
      (t) async {
        final s = TestSession()
          ..me = {'id': 91}
          ..state = 'Ready';
        addTearDown(s.events.close);
        for (final id in [21, -31, 17]) {
          s.chats[id] = {
            'id': id,
            'title': id == 21
                ? 'Sam'
                : id == 17
                ? 'Blocked'
                : 'Team',
            'type': {
              '@type': id < 0 ? 'chatTypeSupergroup' : 'chatTypePrivate',
            },
            'permissions': {'can_send_basic_messages': id != 17},
            'positions': [
              {
                'list': {'@type': 'chatListMain'},
                'order': '42',
              },
            ],
          };
        }
        final sent = <Json>[];
        s.api = Telegram((r) async {
          if (r['@type'] == 'getChat') return s.chats[r['chat_id']]!;
          expect(r['@type'], 'sendMessage');
          sent.add(r);
          return {'id': 39};
        });
        await t.pumpWidget(
          MaterialApp(
            theme: s.preferences
                .theme(Brightness.dark)
                .copyWith(platform: platform),
            home: Builder(
              builder: (c) => TextButton(
                onPressed: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) =>
                        ShareReview(s, [], 'https://example.org', '', {}),
                  ),
                ),
                child: const Text('Launch'),
              ),
            ),
          ),
        );
        await t.tap(find.text('Launch'));
        await t.pumpAndSettle();
        expect(find.text('Blocked'), findsNothing);
        expect(find.text('mancSpace'), findsOneWidget);
        expect(find.byType(GridView), findsOneWidget);
        await t.tap(find.text('Sam'));
        await t.enterText(find.byType(TextField).last, 'Team');
        await t.pumpAndSettle();
        expect(find.text('Sam'), findsNothing);
        await t.tap(find.byKey(const ValueKey('share--31')));
        await t.enterText(find.byType(TextField).first, 'Read me');
        await t.pumpAndSettle();
        expect(sent, isEmpty);
        await t.tap(find.text('Senden (2)'));
        await t.pumpAndSettle();
        expect(sent.map((r) => r['chat_id']), [21, -31]);
        expect(
          sent.last['input_message_content']['text']['text'],
          'https://example.org\nRead me',
        );
        expect(find.text('Launch'), findsOneWidget);
      },
    );
  }
}
