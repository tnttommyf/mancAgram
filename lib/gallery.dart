import 'timeline.dart' show Playback;

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';
import 'glass.dart';

Json? best(Json? item) {
  final sizes = (item?['sizes'] as List? ?? []).whereType<Json>().toList();
  sizes.sort((a, b) => ((a['width'] ?? 0) as int).compareTo(b['width'] ?? 0));
  return sizes.lastOrNull?['photo'] ?? item?['big'] ?? item?['small'];
}

Future<bool?> gallery(
  BuildContext context,
  Session s,
  List<Json> items, {
  int start = 0,
  bool edit = false,
  int? group,
}) async {
  final files = items.map(best).whereType<Json>().toList();
  if (files.isEmpty) {
    return null;
  }
  return Navigator.push(
    context,
    MaterialPageRoute<bool>(
      builder: (_) =>
          Portraits(s, files, start.clamp(0, files.length - 1), edit, group),
    ),
  );
}

class Portraits extends StatefulWidget {
  final Session s;
  final List<Json> files;
  final int start;
  final bool edit;
  final int? group;
  const Portraits(
    this.s,
    this.files,
    this.start,
    this.edit,
    this.group, {
    super.key,
  });
  @override
  State<Portraits> createState() => _Portraits();
}

class _Portraits extends State<Portraits> {
  late final pages = PageController(initialPage: widget.start);
  bool zoom = false;
  late int current = widget.start;
  final videoZoom = TransformationController();
  @override
  void initState() {
    super.initState();
    if (widget.group != null) {
      more();
    }
  }

  Future<void> more() async {
    try {
      final results = await widget.s.api.call('searchChatMessages', {
        'chat_id': widget.group,
        'query': '',
        'from_message_id': 0,
        'offset': 0,
        'limit': 100,
        'filter': {'@type': 'searchMessagesFilterChatPhoto'},
      });
      if (!mounted) {
        return;
      }
      final ids = widget.files.map((v) => v['id']).toSet();
      for (final m in results['messages']) {
        final f = best(m['content']?['photo']);
        if (f != null && ids.add(f['id'])) {
          widget.files.add(f);
        }
      }
      setState(() {});
    } catch (_) {
      /* The current photo remains accessible without history rights. */
    }
  }

  @override
  void dispose() {
    videoZoom.dispose();
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      children: [
        Positioned.fill(
          child: PageView.builder(
            controller: pages,
            physics: zoom ? const NeverScrollableScrollPhysics() : null,
            itemCount: widget.files.length,
            onPageChanged: (index) => setState(() {
              current = index;
              zoom = false;
            }),
            itemBuilder: (_, i) {
              void changed(bool v) {
                if (zoom != v && i == current) setState(() => zoom = v);
              }

              final file = widget.files[i];
              if (file['chatVideo'] case final Json video) {
                if (i != current) return const SizedBox.shrink();
                return InteractiveViewer(
                  maxScale: 5,
                  onInteractionEnd: (d) {
                    final viewer = videoZoom.value.getMaxScaleOnAxis();
                    changed(viewer > 1.01);
                  },
                  transformationController: videoZoom,
                  child: Center(
                    child: Playback(
                      widget.s,
                      video['video'],
                      'video',
                      details: video,
                      key: ValueKey(i),
                    ),
                  ),
                );
              }
              return _Zoom(widget.s, file, changed);
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Glass(
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                if (widget.edit)
                  Glass(
                    IconButton(
                      icon: const Icon(Icons.edit),
                      onPressed: () => Navigator.pop(context, true),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Zoom extends StatefulWidget {
  final Session s;
  final Json file;
  final ValueChanged<bool> changed;
  const _Zoom(this.s, this.file, this.changed);
  @override
  State<_Zoom> createState() => _ZoomState();
}

class _ZoomState extends State<_Zoom> {
  final transform = TransformationController();
  Offset tap = Offset.zero;
  late Future<String> path = widget.s.download(widget.file);
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  void notify() => widget.changed(transform.value.getMaxScaleOnAxis() > 1.01);
  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (d) => tap = d.localPosition,
    onDoubleTap: () {
      transform.value = transform.value.getMaxScaleOnAxis() > 1
          ? Matrix4.identity()
          : (Matrix4.identity()
              ..translateByDouble(-tap.dx * 1.5, -tap.dy * 1.5, 0, 1)
              ..scaleByDouble(2.5, 2.5, 1, 1));
      notify();
    },
    child: InteractiveViewer(
      transformationController: transform,
      maxScale: 6,
      onInteractionEnd: (_) => notify(),
      child: FutureBuilder<String>(
        future: path,
        builder: (c, v) {
          if (v.hasError) {
            return Center(
              child: IconButton(
                color: Colors.white,
                icon: const Icon(Icons.refresh),
                onPressed: () =>
                    setState(() => path = widget.s.download(widget.file)),
              ),
            );
          }
          if (!v.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return Image.file(
            File(v.data!),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.broken_image, color: Colors.white),
          );
        },
      ),
    ),
  );
}
