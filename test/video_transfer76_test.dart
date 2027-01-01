import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/video_transfer.dart';
import 'package:mancagram/telegram.dart';

void main() {
  late Directory temp;
  late File file;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('video76');
    file = await File('${temp.path}/test.mp4')
        .writeAsBytes(List.generate(256, (i) => i));
  });
  tearDown(() async => temp.delete(recursive: true));
  Json part(int size, {bool done = false, bool active = true}) => {
    'id': 7,
    'size': 256,
    'local': {
      'download_offset': 0,
      'path': file.path,
      'is_downloading_active': active,
      'downloaded_prefix_size': size,
      'downloaded_size': size,
      'is_downloading_completed': done,
    },
  };
  test('no full download required, sparse prefix, suffix request, bounds and local route', () async {
    var done = false;
    final task = VideoTransfer(
      Telegram((r) async {
        if (r['@type'] == 'downloadFile') {
          expect(r['synchronous'], false);
          expect(r['limit'], 0);
        }
        final row = part(done ? 256 : 80, done: done);
        row['local']['downloaded_size'] = done ? 256 : 128;
        return row;
      }),
      7,
      interval: const Duration(milliseconds: 25),
    );
    addTearDown(task.dispose);
    unawaited(task.start());
    final url = (await task.streamUrl())!;
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    Future<HttpClientResponse> get(String range, {Uri? uri}) async {
      final req = await client.getUrl(uri ?? url);
      req.headers.set('Range', range);
      return req.close();
    }

    expect(task.progress, .5);
    final early = await get('bytes=10-20');
    expect(early.statusCode, 206);
    expect(
      await early.expand((v) => v).toList(),
      List.generate(11, (i) => i + 10),
    );
    expect(task.complete, false);
    final bad = await get('bytes=300-');
    expect(bad.statusCode, 416);
    await bad.drain<void>();
    final private = await get('bytes=0-10', uri: url.replace(path: '/invalid'));
    expect(private.statusCode, 404);
    await private.drain<void>();
    bool premature = false;
    final read = get('bytes=80-100').then((r) async {
      await r.drain<void>();
      premature = !done;
    });
    await Future<void>.delayed(const Duration(milliseconds: 100));
    done = true;
    await read;
    expect(premature, false);
    expect(await task.file, file.path);
    expect(await (await get('bytes=-3')).expand((v) => v).toList(), [
      253,
      254,
      255,
    ]);
  });
  test('interrupted download resumes from TDLib cache', () async {
    int attempt = 0;
    final t = VideoTransfer(
      Telegram((r) async {
        expect(r['@type'], 'downloadFile');
        return ++attempt == 1 ? part(16, active: false) : part(256, done: true);
      }),
      7,
      interval: Duration.zero,
    );
    await t.start();
    expect(await t.file, file.path);
    expect(attempt, 2);
    t.dispose();
  });
  test('stalled transfer stops and truncated file cannot be played', () async {
    for (final truncated in [false, true]) {
      int tries = 0;
      final t = VideoTransfer(
        Telegram((r) async {
          if (r['@type'] == 'downloadFile') tries++;
          final row = part(1, done: truncated);
          row['size'] = 4294967296;
          return row;
        }),
        7,
        interval: const Duration(milliseconds: 5),
        stall: const Duration(milliseconds: 12),
      );
      await t.start();
      expect(t.failed, true);
      expect(tries, 2);
      await expectLater(t.file, throwsStateError);
      t.dispose();
    }
  });
}
