part of 'sports.dart';

// Only approved image URLs and public Wikimedia metadata reach this loader.
Future<List<int>> _imageFetch(Uri uri, {bool metadata = false}) async {
  if (uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.host.isEmpty) {
    throw const FormatException();
  }
  final client = HttpClient()
    ..userAgent = 'mancAgram/0.3.38 (https://github.com/tnttommyf/mancAgram; sports image attribution)'
    ..connectionTimeout = const Duration(seconds: 5);
  Future<List<int>> read() async {
    final request = await client.getUrl(uri);
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200 ||
        (!metadata && response.headers.contentType?.primaryType != 'image')) {
      throw const FormatException();
    }
    final bytes = <int>[];
    await for (final part in response) {
      if (bytes.length + part.length > 5 * 1024 * 1024) {
        throw const FormatException();
      }
      bytes.addAll(part);
    }
    return bytes;
  }

  try {
    return await read().timeout(const Duration(seconds: 10));
  } finally {
    client.close(force: true);
  }
}

// Limit simultaneous metadata requests while long ranking lists scroll.
final _metadataSlots = List.generate(3, (_) => Future<void>.value());
int _slot = 0;
Future<dynamic> _wiki(Uri uri) async {
  final i = _slot++ % _metadataSlots.length;
  final prior = _metadataSlots[i];
  final done = Completer<void>();
  _metadataSlots[i] = done.future;
  try {
    await prior;
    return jsonDecode(utf8.decode(await _imageFetch(uri, metadata: true)));
  } finally {
    done.complete();
  }
}

final _inflight = <Uri, Future<Uint8List>>{};
Future<Uint8List> _picture(Uri uri) => _inflight.putIfAbsent(uri, () async {
  try {
    File? file;
    try {
      final dir = await getTemporaryDirectory();
      file = File(
        '${dir.path}/sport-${sha256.convert(utf8.encode(uri.toString()))}.img',
      );
      if (await file.exists() &&
          DateTime.now().difference(await file.lastModified()).inDays < 7) {
        return await file.readAsBytes();
      }
    } catch (_) {}
    final bytes = Uint8List.fromList(await _imageFetch(uri));
    final descriptor = await ui.ImmutableBuffer.fromUint8List(bytes);
    try {
      final image = await ui.ImageDescriptor.encoded(descriptor);
      try {
        if (image.width * image.height > 32000000) {
          throw const FormatException();
        }
      } finally {
        image.dispose();
      }
    } finally {
      descriptor.dispose();
    }
    if (file != null) {
      try {
        final temp = File('${file.path}.part');
        await temp.writeAsBytes(bytes);
        await temp.rename(file.path);
      } catch (_) {}
    }
    return bytes;
  } finally {
    _inflight.remove(uri);
  }
});

class HubPicture extends StatefulWidget {
  final Uri uri;
  final Widget Function() fallback;
  final double? height;
  final BoxFit fit;
  const HubPicture(
    this.uri,
    this.fallback, {
    this.height,
    this.fit = BoxFit.contain,
    super.key,
  });
  @override
  State<HubPicture> createState() => _Picture();
}

class _Picture extends State<HubPicture> {
  late Future<Uint8List> bytes = _picture(widget.uri);
  @override
  void didUpdateWidget(HubPicture old) {
    super.didUpdateWidget(old);
    if (widget.uri != old.uri) bytes = _picture(widget.uri);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: bytes,
    builder: (c, s) {
      if (s.hasError) return widget.fallback();
      if (s.connectionState != ConnectionState.done || !s.hasData) {
        return const SizedBox(height: 20);
      }
      return Image.memory(
        s.requireData,
        fit: widget.fit,
        cacheWidth: widget.height == null ? 520 : 760,
        height: widget.height,
        width: widget.height == null ? null : double.infinity,
        errorBuilder: (_, _, _) => widget.fallback(),
      );
    },
  );
}
