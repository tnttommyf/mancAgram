import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mancagram/delta.dart';

void main() {
  test('MCD1 preserves exact signed bytes and rejects damaged, wrong-base and oversized copies', () async {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final source = File('${dir.path}/old')
      ..writeAsBytesSync(List.filled(4096, 23));
    final out = File('${dir.path}/out');
    final patch = File('${dir.path}/patch');
    final expected = sha256.convert([
      ...source.readAsBytesSync(),
      2,
      3,
    ]).toString();
    final meta = <String, dynamic>{'base': fileHash(source)};
    final r = {'delta': meta, 'size': 4098, 'sha256': expected};
    void write(int n) {
      patch.writeAsBytesSync([
        ...ascii.encode('MCD1${meta["base"]}$expected'),
        ...(ByteData(16)
              ..setUint32(4, n)
              ..setUint32(8, 0xffffffff)
              ..setUint32(12, 2))
            .buffer
            .asUint8List(),
        2,
        3,
      ]);
      meta['size'] = patch.lengthSync();
      meta['sha256'] = fileHash(patch);
    }

    write(4096);
    await reconstruct(source, patch, out, r);
    expect(fileHash(out), expected);
    void reject() =>
        expect(() => applyDelta(source, patch, out, r), throwsFormatException);
    patch.writeAsBytesSync([0], mode: FileMode.append);
    reject();
    write(5000);
    reject();
    write(4096);
    source.writeAsBytesSync([0]);
    reject();
  });
}
