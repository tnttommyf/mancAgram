import 'dart:isolate';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

typedef DeltaMap = Map<String, dynamic>;
void _check(bool ok) {
  if (!ok) throw const FormatException('MCD1');
}

String fileHash(File f) {
  final input = f.openSync();
  try {
    return _hash(input, 0, input.lengthSync());
  } finally {
    input.closeSync();
  }
}

String _hash(RandomAccessFile f, int start, int length) {
  f.setPositionSync(start);
  final digest = _Digest();
  final sink = sha256.startChunkedConversion(digest);
  while (length > 0) {
    final bytes = f.readSync(min(length, 262144));
    _check(bytes.isNotEmpty);
    length -= bytes.length;
    sink.add(bytes);
  }
  sink.close();
  return digest.value.toString();
}

class _Digest implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest d) {
    value = d;
  }

  @override
  void close() {}
}

void _copy(RandomAccessFile src, RandomAccessFile dst, int offset, int size) {
  src.setPositionSync(offset);
  while (size > 0) {
    final bytes = src.readSync(min(size, 262144));
    _check(bytes.isNotEmpty);
    dst.writeFromSync(bytes);
    size -= bytes.length;
  }
}

// Locate compressed payloads using ZIP32 central directory entries. Unknown
// formats (ZIP64, split packages) fall back to normal full transfers.
Iterable<(int, int)> _ranges(RandomAccessFile f) sync* {
  final n = f.lengthSync();
  final tail = min(65557, n);
  f.setPositionSync(n - tail);
  final end = ByteData.sublistView(f.readSync(tail));
  int i = tail - 22;
  while (i >= 0 &&
      (end.getUint32(i) != 0x504b0506 ||
          i + 22 + end.getUint16(i + 20, Endian.little) != tail)) {
    i--;
  }
  _check(i >= 0);
  final count = end.getUint16(i + 10, Endian.little);
  var pos = end.getUint32(i + 16, Endian.little);
  _check(count < 50000 && pos < n);
  final ranges = <(int, int)>[];
  for (int j = 0; j < count; j++) {
    f.setPositionSync(pos);
    final entry = ByteData.sublistView(f.readSync(46));
    _check(entry.getUint32(0) == 0x504b0102);
    int u16(int at) => entry.getUint16(at, Endian.little);
    pos += 46 + u16(28) + u16(30) + u16(32);
    final len = entry.getUint32(20, Endian.little);
    if (len < 4096) continue;
    final off = entry.getUint32(42, Endian.little);
    f.setPositionSync(off);
    final local = ByteData.sublistView(f.readSync(30));
    _check(local.getUint32(0) == 0x504b0304);
    final start =
        off +
        30 +
        local.getUint16(26, Endian.little) +
        local.getUint16(28, Endian.little);
    _check(start + len <= n && ranges.length < 11000);
    ranges.add((start, len));
  }
  ranges.sort((a, b) => a.$1.compareTo(b.$1));
  yield* ranges;
}

int createDelta(File target, File patch, DeltaMap index, String expected) {
  final src = target.openSync();
  try {
    final out = patch.openSync(mode: FileMode.write);
    try {
      final blocks = index['blocks'] as DeltaMap;
      out.writeFromSync(ascii.encode('MCD1${index["sha256"]}$expected'));
      var cursor = 0;
      void record(int off, int size) {
        if (size == 0) return;
        final bytes = ByteData(8)
          ..setUint32(0, off)
          ..setUint32(4, size);
        out.writeFromSync(bytes.buffer.asUint8List());
        if (off == 0xffffffff) _copy(src, out, cursor, size);
        cursor += size;
      }

      for (final (start, len) in _ranges(src)) {
        _check(start >= cursor);
        final block = blocks[_hash(src, start, len)];
        if (block is List && block.length == 2 && block[1] == len) {
          record(0xffffffff, start - cursor);
          record(block[0], len);
        }
      }
      record(0xffffffff, src.lengthSync() - cursor);
      return out.lengthSync();
    } finally {
      out.closeSync();
    }
  } finally {
    src.closeSync();
  }
}

void applyDelta(File base, File patch, File destination, DeltaMap release) {
  final meta = release['delta'];
  final size = release['size'] as int;
  _check(
    size > 0 &&
        size <= 536870912 &&
        patch.lengthSync() == meta['size'] &&
        meta['size'] < size,
  );
  _check(fileHash(patch) == meta['sha256'] && fileHash(base) == meta['base']);
  final data = patch.openSync();
  try {
    _check(
      ascii.decode(data.readSync(132)) ==
          'MCD1${meta["base"]}${release["sha256"]}',
    );
    final src = base.openSync();
    try {
      final out = destination.openSync(mode: FileMode.write);
      try {
        var count = 0;
        while (out.positionSync() < size) {
          final header = ByteData.sublistView(data.readSync(8));
          _check(header.lengthInBytes == 8 && ++count <= 25000);
          final off = header.getUint32(0), len = header.getUint32(4);
          _check(len > 0 && len <= size - out.positionSync());
          if (off == 0xffffffff) {
            _copy(data, out, data.positionSync(), len);
          } else {
            _check(off + len <= src.lengthSync());
            _copy(src, out, off, len);
          }
        }
        _check(data.positionSync() == data.lengthSync());
        out.flushSync();
      } finally {
        out.closeSync();
      }
    } finally {
      src.closeSync();
    }
    _check(fileHash(destination) == release['sha256']);
  } finally {
    data.closeSync();
  }
}

Future<int> buildPatch(
  File target,
  File patch,
  DeltaMap index,
  String expected,
) => Isolate.run(() => createDelta(target, patch, index, expected));
Future<void> reconstruct(File base, File patch, File out, DeltaMap release) =>
    Isolate.run(() => applyDelta(base, patch, out, release));
Future<bool> matches(File base, String expected) =>
    Isolate.run(() => base.existsSync() && fileHash(base) == expected);
