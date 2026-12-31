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
