import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// MP4 animations must not initialize the shared, audible video player.
class SilentGif with WidgetsBindingObserver {
  static const channel = MethodChannel('com.mancagram.app/silent-gif');
  int? _id;
  bool _disposed = false, _wanted = false;
  late Size size;
  Widget get frame => Texture(textureId: _id!);
  Future<void> initialize(String path) async {
    final result = await channel.invokeListMethod<num>('open', path);
    if (result == null) throw const FormatException();
    _id = result.first.toInt();
    size = Size(result[1].toDouble(), result[2].toDouble());
    if (_disposed || size.isEmpty) {
      await dispose();
      return;
    }
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> _sync(AppLifecycleState? state) async {
    if (_id == null || _disposed) return;
    await channel.invokeMethod<void>(
      _wanted && (state == null || state == AppLifecycleState.resumed)
          ? 'play'
          : 'pause',
      _id,
    );
  }

  Future<void> play() {
    _wanted = true;
    return _sync(WidgetsBinding.instance.lifecycleState);
  }

  void pause() {
    _wanted = false;
    _sync(null).ignore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _sync(state).ignore();
  Future<void> dispose() async {
    WidgetsBinding.instance.removeObserver(this);
    _disposed = true;
    final id = _id;
    _id = null;
    if (id != null) await channel.invokeMethod<void>('close', id);
  }
}

// The gallery receives the exact same TDLib file object as the chat tile.
// Keep one decoder until both routes have released it, even during a pop.
class ChatGif {
  static final _active = Expando<_GifFrames>();
  final Object _file;
  final _GifFrames _frames;
  bool _playing = false, _closed = false;
  ChatGif(this._file, Future<String> Function() download)
    : _frames = _active[_file] ??= _GifFrames(download) {
    _frames.users++;
  }

  Future<void> get ready => _frames.ready;
  Size get size => _frames.player.size;
  Widget get frame => _frames.player.frame;

  Future<void> play() async {
    await ready;
    if (_closed || _playing) return;
    _playing = true;
    if (++_frames.playing == 1) await _frames.player.play();
  }

  void pause() {
    if (!_playing) return;
    _playing = false;
    if (--_frames.playing == 0) _frames.player.pause();
  }

  void dispose() {
    if (_closed) return;
    _closed = true;
    if (--_frames.users == 0) {
      _active[_file] = null;
      _frames.player.dispose().ignore();
    } else {
      pause();
    }
  }
}

class _GifFrames {
  final player = SilentGif();
  int users = 0, playing = 0;
  late final Future<void> ready;
  _GifFrames(Future<String> Function() download) {
    ready = download().then((path) async {
      if (users > 0) await player.initialize(path);
    });
  }
}
