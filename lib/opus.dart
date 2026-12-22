import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// RFC 6716 section 3.1. Opus timestamps always use a 48 kHz clock.
int packetSamples(Uint8List p) {
  final cfg = p.first >> 3;
  final frame = cfg < 12
      ? const [480, 960, 1920, 2880][cfg & 3]
      : cfg < 16
      ? 480 << (cfg & 1)
      : 120 << (cfg & 3);
  final n = switch (p.first & 3) {
    0 => 1,
    3 => p[1] & 63,
    _ => 2,
  };
  if (n == 0 || frame * n > 5760) {
    throw const FormatException('Opus frame count');
  }
  return frame * n;
}

void convertVoice((String, String) paths) {
  final input = File(paths.$1).openSync();
  final out = File(paths.$2).openSync(mode: FileMode.write);
  final table = BytesBuilder();
  int channels = 0, skip = 0, total = 0, end = 0, idx = 0, frame = 0;
  void check(bool valid) {
    if (!valid) {
      throw const FormatException('Ogg Opus');
    }
  }

  void number(int n, int width) {
    final buf = ByteData(8)..setInt64(0, n);
    out.writeFromSync(buf.buffer.asUint8List(8 - width));
  }

  void tag(String value) => out.writeFromSync(ascii.encode(value));
  void variable(int n) {
    if (n >= 128) {
      variable(n >> 7);
    }
    table.addByte((n & 127) | 128);
  }

  void encoded(int n) {
    if (n >= 128) {
      variable(n >> 7);
    }
    table.addByte(n & 127);
  }

  final packet = BytesBuilder(copy: false);
  try {
    while (input.positionSync() < input.lengthSync()) {
      final h = input.readSync(27);
      check(
        h.length == 27 &&
            ascii.decode(h.take(4).toList()) == 'OggS' &&
            h[4] == 0,
      );
      check(((h[5] & 1) != 0) == packet.isNotEmpty);
      end = ByteData.sublistView(h).getInt64(6, Endian.little);
      final sizes = input.readSync(h[26]);
      check(sizes.length == h[26]);
      final length = sizes.fold<int>(0, (a, b) => a + b);
      final bytes = input.readSync(length);
      check(bytes.length == length);
      int pos = 0;
      for (final n in sizes) {
        packet.add(Uint8List.sublistView(bytes, pos, pos + n));
        pos += n;
        check(packet.length <= 8388608);
        if (n == 255) {
          continue;
        }
        final p = packet.takeBytes();
        if (idx == 0) {
          check(
            p.length >= 19 &&
                ascii.decode(p.sublist(0, 8)) == 'OpusHead' &&
                p[18] == 0,
          );
          channels = p[9];
          check(channels == 1 || channels == 2);
          skip = ByteData.sublistView(p).getUint16(10, Endian.little);
        } else if (idx == 1) {
          check(p.length >= 8 && ascii.decode(p.sublist(0, 8)) == 'OpusTags');
        } else {
          check(p.isNotEmpty);
          final count = packetSamples(p);
          if (idx == 2) {
            frame = count;
            tag('caff');
            number(1, 2);
            number(0, 2);
            tag('desc');
            number(32, 8);
            out.writeFromSync(
              (ByteData(8)..setFloat64(0, 48000)).buffer.asUint8List(),
            );
            tag('opus');
            number(0, 4);
            number(0, 4);
            number(frame, 4);
            number(channels, 4);
            number(0, 4);
            tag('data');
            number(0, 8);
            number(0, 4);
          }
          check(count == frame);
          total += count;
          encoded(p.length);
          out.writeFromSync(p);
        }
        idx++;
      }
    }
    check(idx > 2 && packet.isEmpty && end > skip && end <= total);
    final dataEnd = out.positionSync();
    out.setPositionSync(56);
    number(dataEnd - 64, 8);
    out.setPositionSync(dataEnd);
    tag('pakt');
    number(24 + table.length, 8);
    number(idx - 2, 8);
    number(end - skip, 8);
    number(skip, 4);
    number(total - end, 4);
    out.writeFromSync(table.takeBytes());
  } finally {
    input.closeSync();
    out.closeSync();
  }
}
