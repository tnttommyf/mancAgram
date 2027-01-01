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
  final bool gallery;
  final bool silentGif;
  final bool thumbnail;
  final ValueListenable<bool>? playing;
  final VoidCallback onReady;
  final ValueChanged<double>? progress;
  const ProtectedStoryMedia({
    super.key,
    this.path,
    this.bytes,
    required this.video,
    this.gallery = false,
    this.silentGif = false,
    this.thumbnail = false,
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
  double fractionPlayed = 0;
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
          if (widget.gallery) setState(() => fractionPlayed = fraction);
          widget.progress?.call(fraction);
        case 'failed':
          fail();
      }
    });
    unawaited(
      send('load', {
        'path': widget.path,
        'video': widget.video,
        if(widget.silentGif) 'silentGif':true,
        'bytes': widget.bytes,
        if (widget.thumbnail) 'thumbnail': true,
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
              widget.gallery
                  ? 'Geschütztes Medium erneut laden'
                  : 'Geschützte Story erneut laden',
              widget.gallery
                  ? 'Retry protected media'
                  : 'Retry protected story',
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
    if (widget.gallery) {
      if (!widget.video) return view;
      return Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              manual = !manual;
              sync();
            },
            child: view,
          ),
          if (ready)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LayoutBuilder(
                builder: (c, box) {
                  void seek(Offset point) {
                    if (box.maxWidth <= 0) return;
                    final value = (point.dx / box.maxWidth).clamp(0.0, 1.0);
                    setState(() => fractionPlayed = value);
                    unawaited(send('seek', value));
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => seek(d.localPosition),
                    onHorizontalDragUpdate: (d) => seek(d.localPosition),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: LinearProgressIndicator(value: fractionPlayed),
                    ),
                  );
                },
              ),
            ),
        ],
      );
    }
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
