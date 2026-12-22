import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mancagram/media_privacy.dart';
import 'package:mancagram/readers.dart';
import 'package:mancagram/timeline.dart';
import 'package:mancagram/telegram.dart';

import 'room_test.dart' show TestSession;

List<int> box(String name, List<int> payload) => [
  0,
  0,
  0,
  8 + payload.length,
  ...latin1.encode(name),
  ...payload,
];
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Remove movie location without moving samples, reject metadata tracks and truncation', () {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final f = File('${dir.path}/clip.mp4');
    List<int> movie(String handler) => [
      ...box('moov', [
        ...box('udta', box('©xyz', ascii.encode('+51.1-002.4/'))),
        ...box(
          'trak',
          box(
            'mdia',
            box('hdlr', [...List.filled(8, 0), ...handler.codeUnits]),
          ),
        ),
      ]),
      ...box('mdat', [1, 2, 3]),
    ];
    f.writeAsBytesSync(movie('vide'));
    scrubMovie(f.path);
    expect(f.lengthSync(), movie('vide').length);
    expect(latin1.decode(f.readAsBytesSync()), isNot(contains('+51.1')));
    expect(f.readAsBytesSync().reversed.take(3), [3, 2, 1]);
    for (final bad in [movie('meta'), movie('vide')..removeLast()]) {
      f.writeAsBytesSync(bad);
      expect(() => scrubMovie(f.path), throwsFormatException);
    }
  });
  test(
    'Unknown document and disguised video never fall back to raw upload',
    () async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final f = File('${dir.path}/test.txt');
      for (final data in [
        box('ftyp', 'M4A '.codeUnits),
        [...List.filled(150, 65), 0],
      ]) {
        f.writeAsBytesSync(data);
        await expectLater(
          documentPath(XFile(f.path), 0, 'stop'),
          throwsFormatException,
        );
      }
      f.writeAsStringSync('Grüße');
      expect(await documentPath(XFile(f.path), 0, 'stop'), f.path);
    },
  );
  testWidgets(
    'Local dates and actual outbox boundary with pending, failed and channel exceptions',
    (t) async {
      final s = TestSession();
      final Json chat = {'id': 4};
      s.chats[4] = chat;
      final Json m = {'id': 12};
      await t.pumpWidget(
        MaterialApp(
          home: ListenableBuilder(
            listenable: s,
            builder: (_, _) => Delivery(m, chat),
          ),
        ),
      );
      final c = t.element(find.byType(Delivery));
      final now = DateTime(2026, 1, 1, 0, 1);
      expect(
        lastStamp(
          c,
          DateTime(2025, 12, 31, 23, 59).millisecondsSinceEpoch ~/ 1000,
          now: now,
        ),
        'Wed',
      );
      expect(lastStamp(c, 0), '');
      expect(find.byIcon(Icons.done), findsOneWidget);
      s.update({
        '@type': 'updateChatReadOutbox',
        'chat_id': 4,
        'last_read_outbox_message_id': 12,
      });
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.done_all), findsOneWidget);
      for (final entry in {
        'messageSendingStatePending': Icons.schedule,
        'messageSendingStateFailed': Icons.error_outline,
        '': Icons.done,
      }.entries) {
        m['sending_state'] = entry.key.isEmpty ? null : {'@type': entry.key};
        chat['type'] = {'is_channel': entry.key.isEmpty};
        s.update({
          '@type': 'updateChatReadOutbox',
          'chat_id': 4,
          'last_read_outbox_message_id': 12,
        });
        await t.pumpAndSettle();
        expect(find.byIcon(entry.value), findsOneWidget);
      }
    },
  );
  testWidgets(
    'Reader sheet follows Telegram permissions and never estimates readers',
    (t) async {
      final s = TestSession();
      var requests = 0;
      final Json m = {'is_outgoing': true, 'chat_id': -4, 'id': 12};
      expect(
        readerMenu({'@type': 'chatTypeSupergroup', 'is_channel': true}, m),
        false,
      );
      expect(readerMenu({'@type': 'chatTypeBasicGroup'}, m), true);
      s.users[3] = {'first_name': 'Test'};
      s.api = Telegram((r) async {
        requests++;
        expect(r['@type'], 'getMessageViewers');
        expect(r['message_id'], 12);
        return {
          'viewers': [
            {'user_id': 3, 'view_date': 1700000000},
          ],
        };
      });
      await t.pumpWidget(const MaterialApp(home: Scaffold(body: Text('open'))));
      final c = t.element(find.text('open'));
      showReaders(c, s, m, false);
      await t.pumpAndSettle();
      expect(requests, 0);
      expect(find.textContaining('Telegram does not provide'), findsOneWidget);
      Navigator.pop(c);
      await t.pumpAndSettle();
      showReaders(c, s, m, true);
      await t.pumpAndSettle();
      expect(requests, 1);
      expect(find.text('Test'), findsOneWidget);
      expect(find.text('Read by · 1'), findsOneWidget);
    },
  );
}
