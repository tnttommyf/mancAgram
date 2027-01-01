import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'date_settings.dart';
import 'glass.dart';
import 'telegram.dart';

// A single lazy grid, including full-width day headings. Even a long history
// with one post per day only mounts thumbnails within the viewport cache.
class MediaDays extends SliverGridDelegate {
  final List<Json> messages;
  final entries = <int>[];
  final headers = <int>{};
  final double heading;
  MediaDays(BuildContext c, List<Json> source)
    : heading = MediaQuery.textScalerOf(c).scale(16) * 1.6 + 12,
      messages = List.of(source)
        ..sort((a, b) {
          final order = ((b['date'] ?? 0) as int).compareTo(a['date'] ?? 0);
          return order != 0
              ? order
              : ((b['id'] ?? 0) as int).compareTo(a['id'] ?? 0);
        }) {
    (int, int, int)? last;
    for (final (i, m) in messages.indexed) {
      if (m['date'] case final int seconds) {
        final d = AppTime.local(
          DateTime.fromMillisecondsSinceEpoch(seconds * 1000),
        );
        final key = (d.year, d.month, d.day);
        if (key != last) {
          headers.add(entries.length);
          entries.add(i);
          last = key;
        }
      }
      entries.add(i);
    }
  }
  Widget build(
    BuildContext c,
    int index,
    Widget Function(List<Json>, int) tile,
  ) {
    final i = entries[index];
    if (headers.contains(index)) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          day(c, messages[i]['date']),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(c).textTheme.titleSmall,
        ),
      );
    }
    return KeyedSubtree(
      key: ValueKey(('media', messages[i]['chat_id'] as int, messages[i]['id'] as int)),
      child: tile(messages, i),
    );
  }

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) =>
      _Rows(this, constraints);
  @override
  bool shouldRelayout(MediaDays old) => old != this;
}

class _Rows extends SliverGridLayout {
  final boxes = <SliverGridGeometry>[];
  _Rows(MediaDays days, SliverConstraints c) {
    final side = (c.crossAxisExtent - 6) / 3;
    final rtl = c.crossAxisDirection == AxisDirection.left;
    double y = 0;
    var col = 0;
    for (var i = 0; i < days.entries.length; i++) {
      final header = days.headers.contains(i);
      if (header && col != 0) {
        col = 0;
        y += side + 3;
      }
      boxes.add(
        SliverGridGeometry(
          scrollOffset: y,
          crossAxisOffset: header ? 0 : (rtl ? 2 - col : col) * (side + 3),
          mainAxisExtent: header ? days.heading : side,
          crossAxisExtent: header ? c.crossAxisExtent : side,
        ),
      );
      if (header) {
        y += days.heading;
      } else if (++col == 3) {
        y += side + 3;
        col = 0;
      }
    }
  }
  @override
  SliverGridGeometry getGeometryForChildIndex(int i) => i < boxes.length
      ? boxes[i]
      : SliverGridGeometry(
          scrollOffset: computeMaxScrollOffset(boxes.length),
          crossAxisOffset: 0,
          mainAxisExtent: 0,
          crossAxisExtent: 0,
        );
  @override
  double computeMaxScrollOffset(int count) =>
      count == 0 ? 0 : boxes[count - 1].trailingScrollOffset;
  int bound(double offset, bool end) {
    int low = 0, high = boxes.length;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      final b = boxes[mid];
      if (end ? b.scrollOffset < offset : b.trailingScrollOffset <= offset) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return end ? (low - 1).clamp(0, boxes.length) : low;
  }

  @override
  int getMinChildIndexForScrollOffset(double offset) => bound(offset, false);
  @override
  int getMaxChildIndexForScrollOffset(double offset) => bound(offset, true);
}
