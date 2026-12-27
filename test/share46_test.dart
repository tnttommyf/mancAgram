import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/share_inbox.dart';
import 'package:mancagram/telegram.dart';
import 'package:mancagram/appearance.dart';

import 'room_test.dart' show TestSession;

void main() {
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
        await t.tap(find.text('Sam'));
        await t.enterText(find.byType(TextField).last, 'Team');
        await t.pumpAndSettle();
        expect(find.text('Sam'), findsNothing);
        await t.tap(find.byType(CheckboxListTile));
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
