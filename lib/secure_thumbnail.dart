import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'protected_story_ios.dart';

// Only this tile owns protected pixels. Never acquire a window-wide lease
// for a thumbnail embedded in a profile.
class SecureThumbnail extends StatefulWidget {
  final File? file;
  final Uint8List? bytes;
  final Widget Function() failure;
  final Widget Function()? loading;
  const SecureThumbnail({
    super.key,
    this.file,
    this.bytes,
    required this.failure,
    this.loading,
  });
  @override
  State<SecureThumbnail> createState() => _Tile();
}

class _Tile extends State<SecureThumbnail> {
  static const type = 'com.mancagram.app/secure-thumbnail';
  late final Future<Uint8List?> decoded = decode();
  Future<Uint8List?> decode() async {
    final bytes = widget.bytes ?? await widget.file!.readAsBytes();
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 420,
      allowUpscaling: false,
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data?.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: decoded,
    builder: (c, s) {
      if (s.connectionState != ConnectionState.done) {
        return widget.loading?.call() ?? const SizedBox.shrink();
      }
      final pixels = s.data;
      if (pixels == null) return widget.failure();
      if (Platform.isIOS) {
        return ColoredBox(
          color: Colors.black,
          child: ProtectedStoryMedia(
            bytes: pixels,
            video: false,
            thumbnail: true,
            onReady: () {},
          ),
        );
      }
      if (!Platform.isAndroid) return Image.memory(pixels, fit: BoxFit.cover);
      return IgnorePointer(
        child: ColoredBox(
          color: Colors.black,
          child: PlatformViewLink(
            viewType: type,
            surfaceFactory: (_, controller) => AndroidViewSurface(
              controller: controller as AndroidViewController,
              gestureRecognizers:
                  const <Factory<OneSequenceGestureRecognizer>>{},
              hitTestBehavior: PlatformViewHitTestBehavior.transparent,
            ),
            onCreatePlatformView: (p) =>
                PlatformViewsService.initExpensiveAndroidView(
                    id: p.id,
                    viewType: type,
                    layoutDirection: Directionality.of(c),
                    creationParams: pixels,
                    creationParamsCodec: const StandardMessageCodec(),
                  )
                  ..addOnPlatformViewCreatedListener(p.onPlatformViewCreated)
                  ..create(),
          ),
        ),
      );
    },
  );
}
