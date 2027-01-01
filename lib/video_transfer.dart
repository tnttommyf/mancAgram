import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'telegram.dart';
import 'documents.dart' show byteLabel;

/// TDLib owns the file and resumes cached parts. A completed file is the only
/// local path passed to the player. Partial reads use the contiguous prefix,
/// never the (possibly sparse) total downloaded byte count.
class VideoTransfer extends ChangeNotifier {
  final Telegram api;
  final int id;
  final Duration interval, stall;
  VideoTransfer(
    this.api,
    this.id, {
    this.interval = const Duration(milliseconds: 700),
    this.stall = const Duration(seconds: 40),
  });
  final _done = Completer<void>();
  HttpServer? _server;
  bool _closed = false, failed = false;
  int total = 0, received = 0, _prefix = 0;
  String _path = '';
  bool get complete => _done.isCompleted && !failed && !_closed;
  double? get progress => total > 0 ? (received / total).clamp(0, 1) : null;
  Future<String> get file async {
    await _done.future;
    if (!complete) throw StateError('video unavailable');
    return _path;
  }

  Future<void> start() async {
    final clock = Stopwatch()..start();
    var resume = true, retried = false;
    try {
      while (!_closed) {
        try {
          final item = await api
              .call(resume ? 'downloadFile' : 'getFile', {
                'file_id': id,
                if (resume) ...{
                  'priority': 12,
                  'offset': 0,
                  'limit': 0,
                  'synchronous': false,
                },
              })
              .timeout(const Duration(seconds: 15));
          if (_closed) return;
          if (item['id'] != id) throw StateError('file changed');
          final local = item['local'] as Json;
          final n = local['downloaded_size'] as int? ?? 0;
          if (n > received) {
            clock.reset();
            retried = false;
          }
          received = n;
          total = item['size'] as int? ?? 0;
          _path = local['path'] as String? ?? '';
          _prefix = local['download_offset'] == 0
              ? (local['downloaded_prefix_size'] as int? ?? 0)
              : 0;
          if (local['is_downloading_completed'] == true && _path.isNotEmpty) {
            final length = await File(_path).length();
            if (_closed) return;
            if (length <= 0 || (total > 0 && length < total)) {
              throw StateError('incomplete');
            }
            total = received = _prefix = length;
            _done.complete();
            notifyListeners();
            return;
          }
          notifyListeners();
          if (local['is_downloading_active'] == false ||
              clock.elapsed >= stall) {
            throw StateError('interrupted');
          }
          resume = false;
        } catch (_) {
          if (retried) rethrow;
          resume = retried = true;
          clock.reset();
        }
        // Disposing a preview completes _done and cancels the polling timer.
        await _done.future.timeout(interval, onTimeout: () {});
      }
    } catch (_) {
      if (_closed) return;
      failed = true;
      _done.complete();
      notifyListeners();
    }
  }

  /// Short-lived, unguessable loopback URL for the native range reader.
  /// No external service, file paths or Telegram credentials are exposed.
  Future<Uri?> streamUrl() async {
    while (!_closed && !_done.isCompleted && total == 0 && received == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (_closed || _done.isCompleted || total <= 0) return null;
    final random = Random.secure();
    final route =
        '/${base64Url.encode(List.generate(24, (_) => random.nextInt(256)))}.mp4';
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    if (_closed || _done.isCompleted) {
      await server.close(force: true);
      return null;
    }
    _server = server;
    server.listen((req) => _serve(req, route), onError: (Object _) {});
    return Uri(
      scheme: 'http',
      host: server.address.address,
      port: server.port,
      path: route,
    );
  }

  Future<void> _serve(HttpRequest request, String route) async {
    final response = request.response;
    try {
      if (_closed ||
          request.uri.path != route ||
          !['GET', 'HEAD'].contains(request.method)) {
        response.statusCode = 404;
        return;
      }
      final range = request.headers.value(HttpHeaders.rangeHeader);
      final match = range == null
          ? null
          : RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(range);
      final first = int.tryParse(match?[1] ?? ''),
          last = int.tryParse(match?[2] ?? '');
      var pos = first ?? max(0, total - (last ?? total));
      final end = first == null ? total : min(total, (last ?? (total - 1)) + 1);
      if (range != null &&
          (match == null || first == null && last == null || pos >= end)) {
        response.statusCode = 416;
        response.headers.set('Content-Range', 'bytes */$total');
        return;
      }
      response.headers.set('Accept-Ranges', 'bytes');
      response.headers.set('Cache-Control', 'no-store');
      response.headers.contentType = ContentType('video', 'mp4');
      response.contentLength = end - pos;
      if (range != null) {
        response.statusCode = 206;
        response.headers.set('Content-Range', 'bytes $pos-${end - 1}/$total');
      }
      if (request.method == 'HEAD') return;
      bool gone = false;
      response.done.then<void>(
        (_) => gone = true,
        onError: (Object _) {
          gone = true;
        },
      );
      while (pos < end && !_closed && !gone && !failed) {
        if (pos >= _prefix) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
          continue;
        }
        final until = min(min(pos + 512 * 1024, _prefix), end);
        final path = _path;
        if (path.isEmpty) {
          final result = await api
              .call('readFilePart', {
                'file_id': id,
                'offset': pos,
                'count': until - pos,
              })
              .timeout(const Duration(seconds: 15));
          final bytes = base64Decode(result['data']);
          if (bytes.length != until - pos) throw StateError('incomplete');
          response.add(bytes);
        } else {
          try {
            await response.addStream(File(path).openRead(pos, until));
          } on PathNotFoundException {
            // The final cache rename can happen between two reads.
            if (path == _path && !complete) await file;
            if (path == _path) rethrow;
            continue;
          }
        }
        await response.flush();
        pos = until;
      }
    } catch (_) {
      // A seek or closing the viewer cancels the previous range.
    } finally {
      try {
        await response.close();
      } catch (_) {}
    }
  }

  void stopStreaming() {
    _server?.close(force: true);
    _server = null;
  }

  @override
  void dispose() {
    _closed = true;
    stopStreaming();
    if (!_done.isCompleted) _done.complete();
    super.dispose();
  }
}

class VideoProgress extends StatelessWidget {
  final VideoTransfer transfer;
  const VideoProgress(this.transfer, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: transfer,
    builder: (c, _) {
      final value = transfer.progress;
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 132,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: value),
                Text(
                  value == null
                      ? byteLabel(transfer.received)
                      : '${(value * 100).floor()} %',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
