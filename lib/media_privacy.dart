import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'appearance.dart';
import 'images.dart';

String blockedMedia(BuildContext c) => tr(
  c,
  'Medien konnten nicht sicher bereinigt werden. Versand abgebrochen. Bitte ein einzelnes Foto oder ein kompatibles MP4 verwenden.',
  'Media could not be sanitized safely. Sending cancelled. Use a still photo or a compatible MP4.',
);

// Only operate on a freshly remuxed, private temporary copy. Keep chunk offsets intact.
void scrubMovie(String path) {
  final f = File(path).openSync(mode: FileMode.append);
  try {
    int movies = 0, video = 0, data = 0;
    void check(bool valid) {
      if (!valid) {
        throw const FormatException('Unsupported MP4');
      }
    }

    void inspect(int start, int end, String parent) {
      int offset = start, handlers = 0;
      while (offset < end) {
        check(end - offset >= 8);
        f.setPositionSync(offset);
        final bytes = f.readSync(8);
        final name = latin1.decode(bytes.sublist(4));
        int size = ByteData.sublistView(bytes).getUint32(0);
        int header = 8;
        if (size == 1) {
          size = ByteData.sublistView(f.readSync(8)).getUint64(0);
          header = 16;
        }
        check(size >= header && size <= end - offset);
        final next = offset + size;
        if ([
          'meta',
          'udta',
          'uuid',
          'loci',
          '©xyz',
          'XMP_',
          'free',
          'skip',
          'wide',
        ].contains(name)) {
          f.setPositionSync(offset + 4);
          f.writeStringSync('free');
          f.setPositionSync(offset + header);
          int remaining = size - header;
          final zero = Uint8List(65536);
          while (remaining > 0) {
            final n = remaining.clamp(1, zero.length);
            f.writeFromSync(zero, 0, n);
            remaining -= n;
          }
        } else if (name == 'moov' || name == 'trak' || name == 'mdia') {
          check(
            parent == {'moov': 'root', 'trak': 'moov', 'mdia': 'trak'}[name],
          );
          if (name == 'moov') {
            movies++;
          }
          inspect(offset + header, next, name);
        } else if (parent == 'mdia' && name == 'hdlr') {
          check(size >= header + 12);
          handlers++;
          f.setPositionSync(offset + header + 8);
          final kind = latin1.decode(f.readSync(4));
          check(kind == 'vide' || kind == 'soun');
          if (kind == 'vide') {
            video++;
          }
        } else {
          check(switch (parent) {
            'root' => ['ftyp', 'mdat'].contains(name),
            'moov' => name == 'mvhd',
            'trak' => ['tkhd', 'edts', 'tapt'].contains(name),
            'mdia' => ['mdhd', 'minf'].contains(name),
            _ => false,
          });
          if (name == 'mdat' && size > header) {
            data++;
          }
        }
        offset = next;
      }
      if (parent == 'mdia') {
        check(handlers == 1);
      }
    }

    inspect(0, f.lengthSync(), 'root');
    check(movies == 1 && video == 1 && data > 0);
    f.flushSync();
  } finally {
    f.closeSync();
  }
}

Future<String> safeMovie(String source, String failure) async {
  String? path;
  try {
    path = await const MethodChannel('com.mancagram.app/media')
        .invokeMethod<String>('remux', source);
    if (path == null || path == source || !path.endsWith('.mp4')) {
      throw const FormatException();
    }
    await compute(scrubMovie, path);
    return path;
  } catch (_) {
    if (path != null && path != source) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
    throw FormatException(failure);
  }
}

Future<String> documentPath(XFile file, int slot, String failure) async {
  final ext = file.name.split('.').last.toLowerCase();
  try {
    final stream = await File(file.path).open();
    final bytes = await stream.read(96);
    await stream.close();
    final sig = latin1.decode(bytes);
    final container =
        sig.length >= 8 &&
        ['ftyp', 'moov', 'wide', 'mdat', 'free'].contains(sig.substring(4, 8));
    if (['mp4', 'm4v', 'mov', '3gp', '3gpp', 'qt'].contains(ext) ||
        (container && !['heic', 'heif', 'avif'].contains(ext))) {
      return await safeMovie(file.path, failure);
    }
    if (ext == 'wav' && sig.startsWith('RIFF') && sig.startsWith('WAVE', 8)) {
      return file.path;
    }
    if ([
          'jpg',
          'jpeg',
          'png',
          'bmp',
          'tif',
          'tiff',
          'heic',
          'heif',
          'avif',
          'gif',
          'webp',
        ].contains(ext) ||
        sig.startsWith('ÿØ') ||
        sig.startsWith('\u0089PNG') ||
        sig.startsWith('GIF') ||
        sig.startsWith('BM') ||
        sig.startsWith('RIFF') ||
        sig.startsWith('II*') ||
        sig.startsWith('MM\x00*')) {
      final clean = await localPhoto(file, true, slot);
      return clean['photo']['path'];
    }
    // Do not allow arbitrary binary data disguised as a text file.
    final ok = switch (ext) {
      'pdf' => sig.startsWith('%PDF-'),
      // Both install containers start with a ZIP local file header.
      'apk' || 'ipa' => sig.startsWith('PK\x03\x04'),
      'docx' || 'pptx' || 'xlsx' || 'epub' || 'zip' => sig.startsWith('PK'),
      'doc' || 'xls' || 'ppt' => sig.startsWith('\u00d0\u00cf\u0011\u00e0'),
      'txt' || 'csv' => !bytes.contains(0) && !container,
      'mp3' =>
        sig.startsWith('ID3') ||
            bytes.length > 2 && bytes[0] == 255 && (bytes[1] & 224) == 224,

      'ogg' =>
        sig.startsWith('OggS') &&
            (sig.startsWith('OpusHead', 28) ||
                sig.startsWith('\x01vorbis', 28)),
      _ => false,
    };
    if (ok && (ext == 'txt' || ext == 'csv')) {
      await for (final part in File(
        file.path,
      ).openRead().transform(utf8.decoder)) {
        if (part.contains('\x00')) {
          throw FormatException(failure);
        }
      }
    }
    if (ok) {
      return file.path;
    }
  } catch (_) {
    throw FormatException(failure);
  }
  throw FormatException(failure);
}
