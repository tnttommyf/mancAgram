import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'telegram.dart';

List<Json> newestFirst(Iterable<Json> source) => source.toList()
  ..sort((a, b) {
    final date = ((b['date'] ?? 0) as int).compareTo(a['date'] ?? 0);
    return date != 0 ? date : ((b['id'] ?? 0) as int).compareTo(a['id'] ?? 0);
  });

class GalleryPages extends StatefulWidget {
  final List<Json> rows;
  final int? total;
  final bool more, busy, failed;
  final Future<void> Function()? load;
  final Widget Function(List<Json>) grid;
  const GalleryPages(
    this.rows,
    this.grid, {
    super.key,
    this.total,
    this.load,
    this.more = false,
    this.busy = false,
    this.failed = false,
  });
  @override
  State<GalleryPages> createState() => _Pages();
}

class _Pages extends State<GalleryPages> {
  int index = 0;
  bool waiting = false;
  static const size = 9;

  void jump(int next) {
    setState(() {
      index = next;
      waiting = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 220),
        );
      }
    });
  }

  @override
  Widget build(BuildContext c) {
    final n = widget.rows.length;
    final canLoad = widget.more && widget.load != null;
    final last = n == 0 ? 0 : (n - 1) ~/ size;
    if (index > last) index = last;
    final end = (index + 1) * size;
    if (waiting && (widget.failed || !canLoad && n <= end)) waiting = false;
    if (waiting && n > end) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && waiting) jump(index + 1);
      });
    } else if (canLoad &&
        !widget.busy &&
        !widget.failed &&
        (n < end || waiting)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.busy && widget.more && !widget.failed) {
          widget.load?.call();
        }
      });
    }
    if (n == 0) return const SizedBox.shrink();
    final count = canLoad ? widget.total : n;
    final pages = count == null || count < n || canLoad && count == n
        ? null
        : (count + 8) ~/ 9;
    final page = index + 1;
    Widget button(String text, VoidCallback? action) => Expanded(
      child: Glass(
        TextButton(
          onPressed: action,
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(text)),
        ),
        metal: true,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        widget.grid(widget.rows.skip(index * size).take(size).toList()),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            pages == null
                ? tr(c, 'Seite $page', 'Page $page')
                : tr(c, 'Seite $page von $pages', 'Page $page of $pages'),
          ),
        ),
        Row(
          children: [
            button(
              tr(c, 'Zum Start', 'First'),
              index == 0 ? null : () => jump(0),
            ),
            const SizedBox(width: 5),
            button(
              tr(c, 'Zurück', 'Back'),
              index == 0 ? null : () => jump(index - 1),
            ),
            const SizedBox(width: 5),
            button(
              tr(c, 'Weiter', 'Next'),
              index < last
                  ? () => jump(index + 1)
                  : canLoad && !waiting && !widget.failed
                  ? () => setState(() => waiting = true)
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}

class GalleryDuration extends StatelessWidget {
  final num? duration;
  const GalleryDuration(this.duration, {super.key});
  @override
  Widget build(BuildContext c) {
    final n = duration?.round() ?? 0;
    return Positioned(
      right: 4,
      bottom: 4,
      left: 4,
      child: Align(
        alignment: Alignment.bottomRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              color: Colors.black54,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_arrow, size: 14, color: Colors.white),
                  if (n > 0)
                    Text(
                      '${n ~/ 60}:${(n % 60).toString().padLeft(2, '0')}',
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
