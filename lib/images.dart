import 'media_privacy.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'appearance.dart';
import 'telegram.dart';

// Start with a new raster, so EXIF, XMP, text and thumbnails never cross the boundary.
Uint8List encodePixels(Uint8List pixels, int width, int height, bool lossless) {
  final image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 4,
  );
  return lossless ? img.encodePng(image) : img.encodeJpg(image, quality: 90);
}

Future<({int width, int height, Uint8List bytes})> cleanImage(
  Uint8List data,
  bool lossless,
) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(data);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  try {
    final side = descriptor.width > descriptor.height
        ? descriptor.width
        : descriptor.height;
    if (lossless && descriptor.width * descriptor.height > 50000000) {
      throw StateError('Image too large');
    }
    final ratio = lossless || side <= 2048 ? 1.0 : 2048 / side;
    final codec = await descriptor.instantiateCodec(
      targetWidth: (descriptor.width * ratio).round(),
      targetHeight: (descriptor.height * ratio).round(),
    );
    try {
      if (codec.frameCount != 1) throw StateError('Animated image');
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final width = image.width, height = image.height;
      final raw = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      if (raw == null) throw StateError('Image decode');
      final bytes = await compute(_encode, (
        raw.buffer.asUint8List(),
        width,
        height,
        lossless,
      ));
      return (width: width, height: height, bytes: bytes);
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor.dispose();
    buffer.dispose();
  }
}

Uint8List _encode((Uint8List, int, int, bool) value) =>
    encodePixels(value.$1, value.$2, value.$3, value.$4);
Future<Json> localPhoto(XFile x, bool original, int slot) async {
  final result = await cleanImage(await x.readAsBytes(), original);
  final dir = Directory(
    '${(await getTemporaryDirectory()).path}/outgoing-$slot',
  );
  await dir.create(recursive: true);
  final path =
      '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.${original ? 'png' : 'jpg'}';
  await File(path).writeAsBytes(result.bytes, flush: true);
  return {
    'photo': {'@type': 'inputFileLocal', 'path': path},
    'width': result.width,
    'height': result.height,
  };
}

Future<Json?> sendPhotos(
  BuildContext context,
  Telegram api,
  Json chat,
  int slot, {
  int? reply,
  Json? topic,
}) async {
  final files = [
    ...await ImagePicker().pickMultiImage(requestFullMetadata: false),
  ];
  final sizes = {for (final f in files) f: await f.length()};
  if (files.isEmpty || !context.mounted) return null;
  bool album = files.length > 1 && files.length <= 10;
  bool original = false, spoiler = false;
  String caption = '';
  int ttl = 0;
  final accepted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (c, update) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(c).bottom,
            left: 16,
            right: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${files.length} · ${(files.fold<int>(0, (n, f) => n + sizes[f]!) / 1048576).toStringAsFixed(2)} MB',
              ),
              SizedBox(
                height: 124,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final f in files)
                      Padding(
                        padding: const EdgeInsets.all(4),
                        child: Stack(
                          children: [
                            Image.file(File(f.path), cacheHeight: 320),
                            if (files.length > 1)
                              Positioned(
                                top: 0,
                                right: 0,
                                child: IconButton(
                                  icon: const Icon(Icons.remove_circle),
                                  onPressed: () => update(() {
                                    files.remove(f);
                                    if (files.length == 1) album = false;
                                  }),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              TextField(
                decoration: InputDecoration(
                  labelText: tr(c, 'Bildunterschrift', 'Caption'),
                ),
                onChanged: (v) => caption = v,
              ),
              SwitchListTile(
                title: Text(
                  tr(
                    c,
                    'Originalauflösung als PNG',
                    'Original resolution as PNG',
                  ),
                ),
                value: original,
                onChanged: (v) => update(() {
                  original = v;
                  if (v) {
                    ttl = 0;
                    spoiler = false;
                  }
                }),
              ),
              if (!original)
                SwitchListTile(
                  title: const Text('Spoiler'),
                  value: spoiler,
                  onChanged: (v) => update(() {
                    spoiler = v;
                    if (v) ttl = 0;
                  }),
                ),
              if (files.length > 1 && files.length <= 10)
                SwitchListTile(
                  title: const Text('Album'),
                  value: album,
                  onChanged: (v) => update(() => album = v),
                ),
              if (!original &&
                  files.length == 1 &&
                  chat['type']['@type'] == 'chatTypePrivate')
                DropDownTimer(
                  ttl,
                  (v) => update(() {
                    ttl = v;
                    if (v != 0) spoiler = false;
                  }),
                ),
              FilledButton.icon(
                icon: const Icon(Icons.send),
                label: Text(tr(c, 'Senden', 'Send')),
                onPressed: () => Navigator.pop(c, true),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (accepted != true) return null;
  if (!context.mounted) {
    return null;
  }
  final failure = blockedMedia(context);
  final contents = <Json>[];
  for (final file in files) {
    late final Json data;
    try {
      data = await localPhoto(file, original, slot);
    } catch (_) {
      throw FormatException(failure);
    }
    final text = {
      '@type': 'formattedText',
      'text': contents.isEmpty ? caption : '',
      'entities': [],
    };
    contents.add(
      original
          ? {
              '@type': 'inputMessageDocument',
              'document': {
                '@type': 'inputDocument',
                'document': data['photo'],
                'disable_content_type_detection': true,
              },
              'caption': text,
            }
          : {
              '@type': 'inputMessagePhoto',
              'photo': {
                '@type': 'inputPhoto',
                ...data,
                'added_sticker_file_ids': [],
              },
              'caption': text,
              'has_spoiler': spoiler,
              if (ttl != 0)
                'self_destruct_type': ttl < 0
                    ? {'@type': 'messageSelfDestructTypeImmediately'}
                    : {
                        '@type': 'messageSelfDestructTypeTimer',
                        'self_destruct_time': ttl,
                      },
            },
    );
  }
  final link = <String, dynamic>{
    if (reply != null)
      'reply_to': {'@type': 'inputMessageReplyToMessage', 'message_id': reply},
    if (reply != null && topic != null) 'topic_id': topic,
  };
  if (album) {
    return await api.call('sendMessageAlbum', {
      ...link,
      'chat_id': chat['id'],
      'input_message_contents': contents,
    });
  } else {
    Json? sent;
    for (final content in contents) {
      sent = await api.call('sendMessage', {
        ...link,
        'chat_id': chat['id'],
        'input_message_content': content,
      });
    }
    return sent;
  }
}

class DropDownTimer extends StatelessWidget {
  final int ttl;
  final ValueChanged<int> update;
  const DropDownTimer(this.ttl, this.update, {super.key});
  @override
  Widget build(BuildContext c) => DropdownButton<int>(
    value: ttl,
    onChanged: (v) => update(v!),
    items: [
      for (final n in [0, -1, 3, 5, 15, 30])
        DropdownMenuItem(
          value: n,
          child: Text(
            n == 0
                ? tr(c, 'Ohne Timer', 'No timer')
                : n < 0
                ? tr(c, 'Einmal ansehen', 'View once')
                : '$n s',
          ),
        ),
    ],
  );
}

class ChatPhotoView extends StatefulWidget {
  final Json content;
  final Telegram api;
  final VoidCallback? open;
  const ChatPhotoView(this.content, this.api, {super.key, this.open});
  @override
  State<ChatPhotoView> createState() => _ChatPhotoView();
}

class _ChatPhotoView extends State<ChatPhotoView> {
  Future<Json>? loading;
  @override
  Widget build(BuildContext c) {
    final data = widget.content;
    if (data['is_secret'] == true) return const Icon(Icons.timer);
    final sizes = data['photo']?['sizes'];
    if (sizes is! List ||
        sizes.isEmpty ||
        sizes.last is! Json ||
        sizes.last['photo']?['id'] is! int) {
      return const Icon(Icons.broken_image_outlined);
    }
    final preview = sizes
        .whereType<Json>()
        .where((s) => s['photo']?['id'] is int && (s['width'] ?? 0) >= 560)
        .firstOrNull;
    Future<Json> fetch() => widget.api
        .call('downloadFile', {
          'file_id':
              (widget.open == null ? null : preview?['photo']?['id']) ??
              sizes.last['photo']['id'],
          'priority': 12,
          'synchronous': true,
        })
        .timeout(const Duration(seconds: 30));
    if (loading == null && data['has_spoiler'] != true) {
      loading = fetch();
    }
    if (loading == null) {
      return TextButton.icon(
        icon: const Icon(Icons.photo),
        label: const Text('Spoiler'),
        onPressed: () {
          setState(() {
            loading = fetch();
          });
        },
      );
    }
    return FutureBuilder<Json>(
      future: loading,
      builder: (ctx, s) {
        if (s.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        final path = s.data?['local']?['path'];
        if (path is! String ||
            path.isEmpty ||
            s.data?['local']?['is_downloading_completed'] == false) {
          return IconButton(
            tooltip: tr(c, 'Bild erneut laden', 'Retry photo'),
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                loading = fetch();
              });
            },
          );
        }
        final f = File(path);
        return InkWell(
          onTap:
              widget.open ??
              () => showDialog(
                context: c,
                builder: (_) => Dialog.fullscreen(
                  child: Scaffold(
                    appBar: AppBar(),
                    body: Center(
                      child: InteractiveViewer(child: Image.file(f)),
                    ),
                  ),
                ),
              ),
          child: Image.file(
            f,
            fit: BoxFit.contain,
            cacheWidth: 720,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
          ),
        );
      },
    );
  }
}
