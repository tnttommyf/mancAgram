import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

class ProtectedStoryMedia extends StatefulWidget {
  final String? path;
  final Uint8List? bytes;
  final bool video;
  final ValueListenable<bool>? playing;
  final VoidCallback onReady;
  final ValueChanged<double>? progress;
  const ProtectedStoryMedia({
    super.key,
    this.path,
    this.bytes,
    required this.video,
    required this.onReady,
    this.playing,
    this.progress,
  });
  @override
  State<ProtectedStoryMedia> createState() => _ProtectedMediaState();
}

class _ProtectedMediaState extends State<ProtectedStoryMedia> {
  static const type = 'com.mancagram.app/secure-story';
  MethodChannel? channel;
  Timer? timeout;
  bool failed = false, ready = false, manual = true;
  int attempt = 0;
  @override
  void initState() {
    super.initState();
    widget.playing?.addListener(sync);
    watch();
  }

  void watch() {
    timeout = Timer(const Duration(seconds: 20), fail);
  }

  void disconnect() {
    timeout?.cancel();
    final old = channel;
    channel = null;
    old?.setMethodCallHandler(null);
    unawaited(old?.invokeMethod<void>('stop').catchError((_) {}));
  }

  @override
  void dispose() {
    widget.playing?.removeListener(sync);
    disconnect();
    super.dispose();
  }

  void fail() {
    if (!mounted || failed) return;
    disconnect();
    setState(() => failed = true);
  }

  Future<void> send(String method, Object data) async {
    final current = channel;
    try {
      await current?.invokeMethod<void>(method, data);
    } catch (_) {
      if (channel == current) fail();
    }
  }

  void sync() {
    if (ready && widget.video) {
      unawaited(send('play', widget.playing?.value ?? manual));
    }
  }

  void created(int id, int generation) {
    if (!mounted || failed || generation != attempt) return;
    final native = channel = MethodChannel('$type/$id');
    native.setMethodCallHandler((call) async {
      if (!mounted || channel != native) return;
      switch (call.method) {
        case 'ready':
          if (ready) return;
          timeout?.cancel();
          ready = true;
          widget.onReady();
          sync();
        case 'progress':
          final fraction = call.arguments as double;
          if (fraction >= 1) manual = false;
          widget.progress?.call(fraction);
        case 'failed':
          fail();
      }
    });
    unawaited(
      send('load', {
        'path': widget.path,
        'video': widget.video,
        'bytes': widget.bytes,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return Center(
        child: TextButton.icon(
          icon: const Icon(Icons.refresh),
          label: Text(
            tr(
              context,
              'Geschützte Story erneut laden',
              'Retry protected story',
            ),
          ),
          onPressed: () {
            setState(() {
              attempt++;
              failed = false;
              ready = false;
              manual = true;
            });
            watch();
          },
        ),
      );
    }
    final generation = attempt;
    final view = IgnorePointer(
      child: UiKitView(
        key: ValueKey(generation),
        viewType: type,
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        onPlatformViewCreated: (id) => created(id, generation),
      ),
    );
    if (widget.playing != null) return view;
    if (!widget.video) return InteractiveViewer(child: view);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        manual = !manual;
        sync();
      },
      child: view,
    );
  }
}
