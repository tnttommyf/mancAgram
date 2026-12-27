import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'session.dart';
import 'telegram.dart';
import 'appearance.dart';

class PinnedCards extends StatefulWidget {
  final Session session;
  final Folder folder;
  final List<Json> rows;
  final EdgeInsets padding;
  final Widget Function(BuildContext, Json, bool) row;
  final ValueChanged<Json> menu;
  const PinnedCards(
    this.session,
    this.folder,
    this.rows,
    this.padding,
    this.row,
    this.menu, {
    super.key,
  });
  @override
  State<PinnedCards> createState() => _Pins();
}

class _Pins extends State<PinnedCards> {
  Offset? down;
  bool moved = false;
  List<int>? initial;
  Json? held;
  Future<void> save(int from, int to) async {
    final ids = initial;
    final f = widget.folder, s = widget.session;
    if (ids == null || from >= ids.length || ids[from] != held?['id']) return;
    String? notice;
    try {
      final synced = await s.chatFolders.reorderPins(f, ids, from, to);
      if (mounted && !synced) {
        notice = tr(
          context,
          'Lokal gespeichert. Dieser Ordner hat kein Telegram-Gegenstück.',
          'Saved locally. This folder has no Telegram counterpart.',
        );
      }
    } catch (_) {
      if (mounted) {
        notice = tr(
          context,
          'Reihenfolge konnte nicht bestätigt werden. Bitte erneut versuchen.',
          'Unable to confirm order. Please try again.',
        );
      }
    }
    if (mounted && notice != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.folder;
    final count = widget.rows.takeWhile((r) => f.pins.contains(r['id'])).length;
    final enabled = count > 1 && !widget.session.chatFolders.sorting(f);
    return Listener(
      onPointerDown: (e) {
        down = e.position;
        moved = false;
      },
      onPointerMove: (e) {
        if (down != null && (e.position - down!).distance > 10) moved = true;
      },
      onPointerCancel: (_) => moved = true,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: widget.padding.copyWith(bottom: 0),
            sliver: SliverReorderableList(
              itemCount: count,
              onReorderStart: (i) {
                initial = [
                  for (final r in widget.rows.take(count)) r['id'] as int,
                ];
                held = widget.rows[i];
              },
              onReorderEnd: (_) {
                if (!moved && held != null && f.pins.contains(held!['id'])) {
                  widget.menu(held!);
                }
              },
              onReorderItem: save,
              proxyDecorator: (child, i, animation) => ScaleTransition(
                scale: animation.drive(Tween(begin: 1.0, end: 1.025)),
                child: Material(type: MaterialType.transparency, child: child),
              ),
              itemBuilder: (c, i) {
                final chat = widget.rows[i];
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(('pin', chat['id'])),
                  enabled: enabled,
                  index: i,
                  child: widget.row(c, chat, enabled),
                );
              },
            ),
          ),
          SliverPadding(
            padding: widget.padding.copyWith(top: 0),
            sliver: SliverList.builder(
              itemCount: widget.rows.length - count,
              itemBuilder: (c, i) =>
                  widget.row(c, widget.rows[i + count], false),
            ),
          ),
        ],
      ),
    );
  }
}
