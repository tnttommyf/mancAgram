import 'concealed_photo.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'appearance.dart' show tr;
import 'gallery.dart' show best;
import 'opus.dart' show convertVoice;
import 'protected_story_ios.dart';
import 'session.dart';
import 'telegram.dart';
import 'voice.dart' show AudioBus;

bool expiredMedia(Json data) => const {
  'messageExpiredPhoto',
  'messageExpiredVideo',
  'messageExpiredVoiceNote',
  'messageExpiredVideoNote',
}.contains(data['@type']);

bool timedMedia(Json m) =>
    (m['self_destruct_type'] != null || m['content']?['is_secret'] == true) &&
    const {
      'messagePhoto',
      'messageVideo',
      'messageVideoNote',
      'messageVoiceNote',
    }.contains(m['content']?['@type']);

Json? timedFile(Json content) => switch (content['@type']) {
  'messagePhoto' => best(content['photo']),
  'messageVideo' => content['video']?['video'],
  'messageVideoNote' => content['video_note']?['video'],
  'messageVoiceNote' => content['voice_note']?['voice'],
  _ => null,
};

typedef _Key = (int, int);
final _spent = Expando<Set<_Key>>();
// Keep the earliest photo deadline across closing and reopening the viewer.
// Telegram remains authoritative for expiry on other devices and after restart.
final _deadlines = Expando<Map<_Key, DateTime>>();
final _viewing = Expando<Set<_Key>>();
_Key _key(Json m) => (m['chat_id'], m['id']);
bool _used(Session s, Json m) {
  final key = _key(m);
  final deadline = _deadlines[s]?[key];
  if (deadline != null && !DateTime.now().isBefore(deadline)) {
    (_spent[s] ??= <_Key>{}).add(key);
    _deadlines[s]?.remove(key);
  }
  return _spent[s]?.contains(key) == true;
}
int _seconds(Json m) => m['self_destruct_type']?['self_destruct_time'] ?? 0;
bool _once(Json m) =>
    m['self_destruct_type']?['@type'] == 'messageSelfDestructTypeImmediately';

Widget timedLabel(BuildContext c, Session s, Json m) {
  if (_used(s, m)) return Text(tr(c, 'Abgelaufen', 'Expired'));
  final n = _seconds(m);
  final what = switch (m['content']['@type']) {
    'messagePhoto' => tr(c, 'Foto öffnen', 'Open photo'),
    'messageVoiceNote' => tr(
      c,
      'Sprachnachricht anhören',
      'Play voice message',
    ),
    _ => tr(c, 'Video öffnen', 'Open video'),
  };
  if (m['content']['@type'] == 'messagePhoto') {
    return ConcealedPhoto(m['content'], label: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(n > 0 ? Icons.timer_outlined : Icons.looks_one_outlined, size: 20, color: Colors.white),
        const SizedBox(width: 6),
        Text(n > 0 ? tr(c, 'Timer – $n Sekunden', 'Timer – $n seconds')
            : tr(c, 'Einmalansicht – $what', 'View once – $what'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ]),
    ));
  }
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(n > 0 ? Icons.timer_outlined : Icons.looks_one_outlined, size: 32),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            n > 0
                ? tr(c, 'Timer – $n Sekunden', 'Timer – $n seconds')
                : tr(c, 'Einmalansicht – $what', 'View once – $what'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
}

Future<void> openTimed(BuildContext context, Session s, Json m) async {
  if (!timedMedia(m) || _used(s, m)) return;
  final key = _key(m);
  final active = _viewing[s] ??= <_Key>{};
  if (!active.add(key)) return;
  try {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _TimedViewer(s, Json.of(m))),
    );
  } finally {
    active.remove(key);
  }
}

class _TimedViewer extends StatefulWidget {
  final Session session;
  final Json message;
  const _TimedViewer(this.session, this.message);
  @override
  State<_TimedViewer> createState() => _TimedState();
}

class _TimedState extends State<_TimedViewer> with WidgetsBindingObserver {
  static const guard = MethodChannel('com.mancagram.app/story-protection');
  Session get s => widget.session;
  Json get m => widget.message;
  Json get address => {'chat_id': m['chat_id'], 'message_id': m['id']};
  bool get incoming => m['is_outgoing'] != true;
  bool get photo => m['content']['@type'] == 'messagePhoto';
  bool get voice => m['content']['@type'] == 'messageVoiceNote';
  bool get native => Platform.isIOS && !voice;
  bool protected = false,
      hidden = false,
      shown = false,
      failed = false,
      pausedHub = false;
  bool get active => mounted && !hidden;
  StreamSubscription<Json>? events;
  VideoPlayerController? player;
  MemoryImage? image;
  String? path;
  Directory? scratch;
  int? left;
  Timer? timer;
  final playing = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    events = s.updates.listen((u) {
      if (!active || u['chat_id'] != m['chat_id']) return;
      if (u['@type'] == 'updateDeleteMessages' &&
          u['from_cache'] != true &&
          (u['message_ids'] as List).contains(m['id'])) {
        close(expired: true);
      } else if (u['message_id'] == m['id']) {
        if (u['@type'] == 'updateMessageContent' &&
            expiredMedia(u['new_content'])) {
          close(expired: true);
        } else if (u['@type'] == 'updateMessageContentOpened' &&
            !shown &&
            _once(m)) {
          close(expired: true);
        }
      }
    });
    load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) close();
  }

  void close({bool expired = false}) {
    if (!active) return;
    if (expired) {
      (_spent[s] ??= <_Key>{}).add(_key(m));
      _deadlines[s]?.remove(_key(m));
    }
    timer?.cancel();
    playing.value = false;
    setState(() => hidden = true);
    player?.pause();
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  Future<Json> current() async {
    final r = await s.api
        .call('getMessage', address)
        .timeout(const Duration(seconds: 10));
    if (r['id'] != m['id'] ||
        r['chat_id'] != m['chat_id'] ||
        r['is_outgoing'] != m['is_outgoing']) {
      throw StateError('Message mismatch');
    }
    if (expiredMedia(r['content']) ||
        (_once(m) && (r['self_destruct_in'] ?? 0) > 0)) {
      close(expired: true);
      throw StateError('Expired');
    }
    if (!timedMedia(r) ||
        r['content']['@type'] != m['content']['@type'] ||
        _seconds(r) != _seconds(m) ||
        _once(r) != _once(m)) {
      throw StateError('Changed');
    }
    return r;
  }

  void countdown(num seconds) {
    if (!active || seconds <= 0) return;
    var duration = (seconds * 1000).ceil();
    if (photo && incoming) {
      final deadlines = _deadlines[s] ??= <_Key, DateTime>{};
      final now = DateTime.now();
      final next = now.add(Duration(milliseconds: duration));
      final old = deadlines[_key(m)];
      if (old == null || next.isBefore(old)) {
        deadlines[_key(m)] = next;
      } else {
        duration = old.difference(now).inMilliseconds;
      }
    }
    left = (duration / 1000).ceil();
    timer?.cancel();
    timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!active) {
        t.cancel();
        return;
      }
      final n = ((duration - 100 * t.tick) / 1000).ceil();
      if (n <= 0) {
        close(expired: true);
        return;
      }
      if (n != left) setState(() => left = n);
    });
  }

  Future<void> load() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        await guard.invokeMethod<void>('enter');
        if (!active) {
          await guard.invokeMethod<void>('leave');
          return;
        }
        protected = true;
      }
      final first = await current();
      if (!active) return;
      final file = timedFile(first['content']);
      if (file == null) throw StateError('File unavailable');
      var location = await s
          .download(file)
          .timeout(const Duration(seconds: 90));
      if (!active) return;
      if (photo) {
        final bytes = await File(location).readAsBytes();
        if (!active) return;
        image = MemoryImage(bytes);
      } else {
        await AudioBus.suspendHub?.call();
        pausedHub = true;
        if (!active) {
          AudioBus.resumeHub?.call();
          pausedHub = false;
          return;
        }
        if (!native) {
          if (voice && Platform.isIOS) {
            final dir = await (await getTemporaryDirectory()).createTemp(
              'timed-',
            );
            try {
              final out = '${dir.path}/note.caf';
              await compute(convertVoice, (location, out));
              location = out;
            } finally {
              if (!active) {
                await dir.delete(recursive: true);
              } else {
                scratch = dir;
              }
            }
          }
          if (!active) return;
          final v = player = VideoPlayerController.file(File(location));
          await v.initialize().timeout(const Duration(seconds: 25));
          if (!active) return;
          v.addListener(progress);
        }
      }
      if (!active) return;
      final now = await current();
      if (!active) return;
      if (timedFile(now['content'])?['id'] != file['id']) {
        throw StateError('File changed');
      }
      final num remaining = now['self_destruct_in'] ?? 0;
      if (_used(s, m)) {
        close(expired: true);
        return;
      }
      if (remaining > 0) {
        countdown(remaining);
      } else if (photo && incoming && _deadlines[s]?[_key(m)] != null) {
        countdown(_seconds(m));
      }
      setState(() => path = location);
      if (!photo && !native) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!active) return;
          try {
            await player!.play();
          } catch (_) {
            failure();
          }
        });
      }
    } catch (_) {
      failure();
    }
  }

  void failure() {
    if (!active || failed) return;
    if (shown) {
      close();
      return;
    }
    setState(() => failed = true);
    player?.pause();
  }

  void progress() {
    if (!active || failed) return;
    final state = player!.value;
    if (state.hasError) {
      failure();
      return;
    }
    if (state.position > Duration.zero && !shown) visible();
    if (state.isCompleted && _once(m)) close(expired: incoming);
  }

  Future<void> visible() async {
    if (!active || failed || shown) return;
    if (ModalRoute.of(context)?.isCurrent != true) {
      close();
      return;
    }
    shown = true;
    playing.value = true;
    if (!incoming) return;
    if (_once(m)) (_spent[s] ??= <_Key>{}).add(_key(m));
    if (left == null && _seconds(m) > 0) setState(() => countdown(_seconds(m)));
    try {
      final r = await s.api
          .call('openMessageContent', address)
          .timeout(const Duration(seconds: 10));
      if (r['@type'] != 'ok') throw StateError('Not opened');
    } catch (_) {
      if (active) close();
    }
  }

  Widget viewer() {
    if (failed) {
      return Center(
        child: Text(
          tr(
            context,
            'Medium konnte nicht geöffnet werden',
            'Could not open media',
          ),
          style: const TextStyle(color: Colors.white),
        ),
      );
    }
    if (path == null) return const Center(child: CircularProgressIndicator());
    if (native) {
      return ProtectedStoryMedia(
        path: photo ? null : path,
        bytes: image?.bytes,
        video: !photo,
        playing: playing,
        onReady: visible,
        progress: (x) {
          if (x >= 1 && _once(m)) close(expired: incoming);
        },
      );
    }
    if (photo) {
      return Image(
        image: image!,
        fit: BoxFit.contain,
        frameBuilder: (_, child, frame, _) {
          if (frame != null && !shown) {
            WidgetsBinding.instance.addPostFrameCallback((_) => visible());
          }
          return child;
        },
        errorBuilder: (_, _, _) {
          if (!failed) {
            WidgetsBinding.instance.addPostFrameCallback((_) => failure());
          }
          return const SizedBox.shrink();
        },
      );
    }
    if (voice) {
      return const Center(
        child: Icon(Icons.graphic_eq, size: 80, color: Colors.white),
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: player!.value.aspectRatio,
        child: VideoPlayer(player!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: hidden
        ? null
        : Stack(
            fit: StackFit.expand,
            children: [
              if (photo && path != null && !failed) InteractiveViewer(maxScale: 6, child: viewer()) else viewer(),
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: close,
                      ),
                      const Spacer(),
                      Container(
                        margin: const EdgeInsets.all(10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Text(
                          left != null
                              ? '$left s'
                              : _once(m)
                              ? tr(context, 'Einmalansicht', 'View once')
                              : '${_seconds(m)} s',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
  );

  @override
  void dispose() {
    hidden = true;
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    events?.cancel();
    playing.dispose();
    image?.evict();
    player?.removeListener(progress);
    final dir = scratch;
    final stopped = player?.dispose() ?? Future<void>.value();
    stopped.whenComplete(() async {
      if (pausedHub) AudioBus.resumeHub?.call();
      if (dir != null && await dir.exists()) await dir.delete(recursive: true);
    });
    if (protected) {
      unawaited(guard.invokeMethod<void>('leave').catchError((_) {}));
    }
    super.dispose();
  }
}
