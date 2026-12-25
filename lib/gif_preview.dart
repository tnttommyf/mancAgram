import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import 'session.dart';
import 'telegram.dart';

// Only tiles in the zero-cache sliver request decoders. Scrolling past a
// queued tile drops its request before starting any native work.
class GifPreview extends StatefulWidget {
  final Session session;
  final Json animation;
  const GifPreview(this.session, this.animation, {super.key});
  @override
  State<GifPreview> createState() => _Preview();
}

class _Preview extends State<GifPreview> {
  static final waiting = <_Preview>{};
  static int running = 0;
  static void drain() {
    while (running < 3 && waiting.isNotEmpty) {
      final tile = waiting.first;
      waiting.remove(tile);
      if (!tile.mounted) continue;
      running++;
      tile.load().whenComplete(() {
        running--;
        drain();
      });
    }
  }

  Timer? delay;
  VideoPlayerController? player;
  String? path;
  bool ready = false, failed = false;
  int? downloading;
  @override
  void initState() {
    super.initState();
    delay = Timer(const Duration(milliseconds: 110), () {
      waiting.add(this);
      drain();
    });
  }

  Future<void> load() async {
    final s = widget.session, a = widget.animation;
    try {
      final Json file = a['animation'];
      String? local = a['_path'];
      if (local == null && file['local']?['is_downloading_completed'] == true) {
        local = file['local']['path'];
      }
      if (local == null || local.isEmpty) {
        final id = file['id'] as int;
        final shared = s.transfers[id];
        downloading = shared == null ? id : null;
        local = await (shared ?? s.download(file)).timeout(
          const Duration(seconds: 16),
        );
        downloading = null;
      }
      if (!mounted) return;
      if (a['mime_type'] == 'image/gif' ||
          local.toLowerCase().endsWith('.gif')) {
        path = local;
      } else {
        final v = player = VideoPlayerController.file(File(local));
        await v.initialize().timeout(const Duration(seconds: 6));
        if (!mounted) return;
        await v.setVolume(0);
        if (!mounted) return;
        await v.setLooping(true);
        if (!mounted) return;
        await v.play();
      }
      if (mounted) setState(() => ready = true);
    } catch (_) {
      if (mounted) {
        final v = player;
        player = null;
        if (v != null) unawaited(v.dispose());
        setState(() => failed = true);
      }
    }
  }

  @override
  void dispose() {
    waiting.remove(this);
    delay?.cancel();
    player?.dispose();
    final id = downloading;
    if (id != null && widget.session.transfers.containsKey(id)) {
      // Never interrupt an active chat transfer of the same file.
      widget.session.api.call('cancelDownloadFile', {
        'file_id': id,
        'only_if_pending': true,
      }).ignore();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const failure = Center(child: Icon(Icons.broken_image_outlined, size: 16));
    if (failed) return failure;
    if (!ready) return const SizedBox.expand();
    if (path != null) {
      return Image.file(
        File(path!),
        cacheWidth: 220,
        fit: BoxFit.contain,
        errorBuilder: (_, a, b) => failure,
      );
    }
    return Center(
      child: AspectRatio(
        aspectRatio: player!.value.aspectRatio,
        child: VideoPlayer(player!),
      ),
    );
  }
}
