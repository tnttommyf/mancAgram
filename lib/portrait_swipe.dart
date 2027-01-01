import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'finish.dart';
import 'gallery.dart';
import 'glass.dart';
import 'own.dart';
import 'session.dart';
import 'telegram.dart';

class PortraitSwipe extends StatefulWidget {
  final Session s;
  final Json person;
  final String handle;
  final Widget child;
  final Json? fallback, publicPhoto;
  final Future<Json>? photos;
  final int? group;
  const PortraitSwipe(
    this.s,
    this.person,
    this.handle,
    this.child, {
    this.fallback,
    this.publicPhoto,
    this.photos,
    this.group,
    super.key,
  });
  @override
  State<PortraitSwipe> createState() => _PortraitSwipe();
}

class _PortraitSwipe extends State<PortraitSwipe> {
  bool big = false;
  double drag = 0;
  Future<List<Json>>? history;
  Future<List<Json>> pictures() async {
    final list = <Json>[];
    if (best(widget.fallback) != null) list.add(widget.fallback!);
    try {
      if (widget.group == null) {
        final r = await widget.photos;
        final all = (r?['photos'] as List?)
            ?.whereType<Json>()
            .where((e) => best(e) != null)
            .toList();
        if (all != null && all.isNotEmpty) return all;
      } else {
        var cursor = 0;
        final seen = <int>{};
        while (mounted && big && seen.add(cursor)) {
          final page = await widget.s.api.call('searchChatMessages', {
            'chat_id': widget.group,
            'query': '',
            'filter': {'@type': 'searchMessagesFilterChatPhoto'},
            'from_message_id': cursor,
            'limit': 100,
            'offset': 0,
          });
          for (final m in page['messages']) {
            final photo = m['content']?['photo'];
            if (photo is Json &&
                best(photo) != null &&
                list.every((v) => best(v)?['id'] != best(photo)?['id'])) {
              list.add(photo);
            }
          }
          cursor = page['next_from_message_id'] ?? 0;
          if (cursor == 0) break;
        }
      }
    } catch (_) {}
    return list;
  }

  @override
  Widget build(BuildContext c) {
    final p = widget.person, session = widget.s;
    final width = MediaQuery.sizeOf(c).width;
    final public = best(widget.publicPhoto);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: (_) => drag = 0,
      onVerticalDragUpdate: (d) {
        drag += d.delta.dy;
        if (drag > 24 && !big || drag < -24 && big) {
          setState(() {
            big = !big;
            if (big) history = pictures();
          });
          drag = 0;
        }
      },
      child: AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: !big
            ? widget.child
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AspectRatio(
                    aspectRatio: 1,
                    child: FutureBuilder<List<Json>>(
                      future: history,
                      builder: (context, snap) {
                        final list =
                            snap.data ??
                            [
                              if (best(widget.fallback) != null)
                                widget.fallback!,
                            ];
                        if (list.isEmpty) {
                          return Center(
                            child: Avatar(session, p, size: width * .7),
                          );
                        }
                        return PageView.builder(
                          itemCount: list.length,
                          itemBuilder: (context, i) => GestureDetector(
                            onTap: () => gallery(
                              c,
                              session,
                              list,
                              start: i,
                              group: widget.group,
                              publicPhoto: widget.publicPhoto,
                            ),
                            child: RemoteImage(
                              session,
                              best(list[i])!,
                              size: width,
                              fit: BoxFit.contain,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          display(p),
                          style: Theme.of(c).textTheme.titleLarge,
                        ),
                      ),
                      if (p['emoji_status'] != null)
                        StatusSticker(session, p['emoji_status']),
                    ],
                  ),
                  Text('ID: ${widget.group ?? p["id"]}'),
                  if (widget.handle.isNotEmpty)
                    Text('@${widget.handle.replaceFirst("@", "")}'),
                  if (public != null &&
                      public['id'] != best(widget.fallback)?['id'])
                    GestureDetector(
                      onTap: () async {
                        final all = await (history ??= pictures());
                        if (c.mounted) { gallery(c, session, all,
                            publicPhoto: widget.publicPhoto, openPublic: true); }
                      },
                      child: Column(
                        children: [
                          ClipOval(
                            child: Lens(RemoteImage(session, public, size: 76)),
                          ),
                          Text(tr(c, 'Öffentliches Bild', 'Public photo')),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
