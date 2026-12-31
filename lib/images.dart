import 'concealed_photo.dart';
import 'glass_sheet.dart';
import 'chat_guard.dart';
import 'protected_story_ios.dart';

import 'package:video_player/video_player.dart';

import 'photo_grid.dart';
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
  int slot,
  Photos result, {
  int? reply,
  Json? topic,
}) async {
  final (:files, :renders, :original, :album, :spoiler, :ttl, :caption) =
      result;
  final failure = blockedMedia(context);
  final contents = <Json>[];
  for (final file in files) {
    if (file.startsWith('video:')) {
      final picked = localMediaPath(file);
      final source = picked ?? await photosBridge.invokeMethod<String>('movie', file);
      if (source == null) throw FormatException(failure);
      late final String path;
      try {
        path = await safeMovie(source, failure);
      } finally {
        if (picked == null) await File(source).delete();
      }
      final player = VideoPlayerController.file(File(path));
      try {
        await player.initialize();
        final size = player.value.size;
        contents.add({
          '@type': 'inputMessageVideo',
          'video': {
            '@type': 'inputVideo',
            'video': {'@type': 'inputFileLocal', 'path': path},
            'duration': (player.value.duration.inMilliseconds / 1000).ceil(),
            'width': size.width.round(),
            'height': size.height.round(),
            'added_sticker_file_ids': <int>[],
            'supports_streaming': false,
          },
          'has_spoiler': spoiler,
          if (ttl != 0) 'self_destruct_type': timerType(ttl),
        });
      } finally {
        await player.dispose();
      }
      continue;
    }
    late final Json data;
    try {
      final bytes =
          renders[file] ??
          await chatPhotoBytes(file);
      if (bytes == null) throw StateError('unavailable');
      data = await localPhoto(XFile.fromData(bytes), original, slot);
    } catch (_) {
      throw FormatException(failure);
    }
    final text = {'@type': 'formattedText', 'text': '', 'entities': []};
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
              if (ttl != 0) 'self_destruct_type': timerType(ttl),
            },
    );
  }
  if (contents.isNotEmpty && caption.isNotEmpty) {
    contents.first['caption'] = {
      '@type': 'formattedText',
      'text': caption,
      'entities': [],
    };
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

Json timerType(int seconds) => seconds < 0
    ? {'@type': 'messageSelfDestructTypeImmediately'}
    : {'@type': 'messageSelfDestructTypeTimer', 'self_destruct_time': seconds};

class DropDownTimer extends StatelessWidget {
  final int ttl;
  final ValueChanged<int> update;
  const DropDownTimer(this.ttl, this.update, {super.key});
  @override
  Widget build(BuildContext c) => GlassDropdown<int>(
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

double photoScale(num width, num height) =>
    width > 0 && height > width && height >= 480
    ? .8
    : height > 0 && width / height >= 1.65
    ? .84
    : 1;

class ChatPhotoView extends StatefulWidget {
  final Json content;
  final Telegram api;
  final VoidCallback? open;
  final bool card, matchColumn, sizedByRow;
  const ChatPhotoView(
    this.content,
    this.api, {
    super.key,
    this.open,
    this.card = false,
    this.matchColumn = false,
    this.sizedByRow = false,
  });
  @override
  State<ChatPhotoView> createState() => _ChatPhotoView();
}

class _ChatPhotoView extends State<ChatPhotoView> {
  Future<Json>? loading;
  @override
  void didUpdateWidget(ChatPhotoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.content['has_spoiler'] == true || widget.content['has_spoiler'] == true) &&
        (widget.api != oldWidget.api || widget.content['has_spoiler'] != oldWidget.content['has_spoiler'] ||
         (widget.content['photo']?['sizes'] as List?)?.lastOrNull?['photo']?['id'] != (oldWidget.content['photo']?['sizes'] as List?)?.lastOrNull?['photo']?['id'])) {
      loading = null;
    }
  }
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
    final variants =
        sizes.whereType<Json>().where((s) => s['photo']?['id'] is int).toList()
          ..sort(
            (a, b) => (a['width'] as int? ?? 0).compareTo(b['width'] ?? 0),
          );
    final pixels =
        (MediaQuery.sizeOf(c).width * .88 * MediaQuery.devicePixelRatioOf(c))
            .clamp(640, 1440);
    final preview =
        variants.where((s) => (s['width'] ?? 0) >= pixels).firstOrNull ??
        variants.last;
    Future<Json> fetch() => widget.api
        .call('downloadFile', {
          'file_id':
              (widget.open == null ? null : preview['photo']?['id']) ??
              sizes.last['photo']['id'],
          'priority': 12,
          'synchronous': true,
        })
        .timeout(const Duration(seconds: 30));
    if (loading == null && data['has_spoiler'] != true) {
      loading = fetch();
    }
    if (loading == null) {
      return ConcealedPhoto(data, card: widget.card, matchColumn: widget.matchColumn,
        reveal: () {
          final next = fetch();
          setState(() { loading = next; });
        });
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
        final full = variants.last;
        final secure = Platform.isIOS && ChatGuard.protectedOf(ctx);
        Widget protectedPhoto() => ProtectedStoryMedia(
          key: ValueKey(path),
          gallery: true,
          path: path,
          video: false,
          onReady: () {},
        );
        final scale =
            photoScale(full['width'] ?? 0, full['height'] ?? 0) *
            ((full['height'] ?? 0) >= 480 &&
                    (full['height'] ?? 0) > (full['width'] ?? 0)
                ? 0.8
                : 1.0);
        // Scale the actual previous bounds, including narrower message columns.
        return LayoutBuilder(
          builder: (context, bounds) {
            final width = (MediaQuery.sizeOf(c).width * .88 * scale).clamp(
              0.0,
              bounds.maxWidth,
            );
            final height = (MediaQuery.sizeOf(c).height * .83 * scale).clamp(
              0.0,
              bounds.maxHeight,
            );
            final photoWidth = widget.sizedByRow || widget.matchColumn || widget.card
                ? bounds.maxWidth
                : width * .84;
            final w = full['width'], h = full['height'];
            return Align(
              widthFactor: 1,
              heightFactor: 1,
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: widget.sizedByRow
                      ? bounds.maxHeight
                      : height * (widget.card ? 1.05 : .84),
                ),
                child: InkWell(
                  onTap:
                      widget.open ??
                      () => showDialog(
                        context: c,
                        builder: (_) => Dialog.fullscreen(
                          child: Scaffold(
                            appBar: AppBar(),
                            body: Center(
                              child: InteractiveViewer(
                                child: secure ? protectedPhoto() : Image.file(f),
                              ),
                            ),
                          ),
                        ),
                      ),
                  child: secure
                      ? SizedBox(
                          width: photoWidth,
                          child: AspectRatio(
                            aspectRatio: w is num && w > 0 && h is num && h > 0
                                ? w / h
                                : 1.0,
                            child: protectedPhoto(),
                          ),
                        )
                      : Image.file(
                          f,
                          width: photoWidth,
                          fit: BoxFit.contain,
                          cacheWidth:
                              (MediaQuery.sizeOf(c).width *
                                      MediaQuery.devicePixelRatioOf(c))
                                  .round()
                                  .clamp(480, 1440),
                          errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                        ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
