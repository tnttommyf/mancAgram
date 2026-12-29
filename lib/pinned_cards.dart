import 'dart:async';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:material_ui/material_ui.dart';

import 'preferences.dart';
import 'session.dart';
import 'telegram.dart';
import 'appearance.dart';
import 'finish.dart';
import 'skins.dart';

class PinnedCards extends StatefulWidget {
  final Session session;
  final Folder folder;
  final List<Json> rows;
  final EdgeInsets padding;
  final Widget Function(BuildContext, Json, bool) row;
  final ValueChanged<Json> menu;
  final ValueChanged<int?>? positioning;
  const PinnedCards(
    this.session,
    this.folder,
    this.rows,
    this.padding,
    this.row,
    this.menu, {
    this.positioning,
    super.key,
  });
  @override
  State<PinnedCards> createState() => _Pins();
}

class _Pins extends State<PinnedCards> {
  final listKey = GlobalKey<SliverReorderableListState>();
  Timer? menuDelay;
  @override
  void dispose() {
    menuDelay?.cancel();
    super.dispose();
  }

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
        if (down != null && (e.position - down!).distance > kTouchSlop) {
          moved = true;
          menuDelay?.cancel();
        }
      },
      onPointerCancel: (_) {
        moved = true;
        menuDelay?.cancel();
      },
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: widget.padding.copyWith(bottom: 0),
            sliver: SliverReorderableList(
              key: listKey,
              itemCount: count,
              onReorderStart: (i) {
                initial = [
                  for (final r in widget.rows.take(count)) r['id'] as int,
                ];
                held = widget.rows[i];
                widget.positioning?.call(held!['id']);
                menuDelay?.cancel();
                // A stationary hold opens the menu even before pointer-up.
                menuDelay = Timer(const Duration(milliseconds: 450), () {
                  final chat = held;
                  if (moved || chat == null || !identical(f, widget.folder) ||
                      !f.pins.contains(chat['id'])) {
                    return;
                  }
                  held = null;
                  listKey.currentState?.cancelReorder();
                  widget.positioning?.call(null);
                  widget.menu(chat);
                });
              },
              onReorderEnd: (_) {
                menuDelay?.cancel();
                widget.positioning?.call(null);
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

class PinPulse extends StatefulWidget {
  final Widget child;
  final Preferences prefs;
  const PinPulse(this.child,this.prefs,{super.key});
  @override
  State<PinPulse> createState()=>_Pulse();
}
class _Pulse extends State<PinPulse> with SingleTickerProviderStateMixin {
  late final pulse=AnimationController(vsync:this,duration:const Duration(milliseconds:850))..repeat(reverse:true);
  @override
  void dispose(){pulse.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) {
    final color=Theme.of(context).colorScheme.primary;
    final radius=(widget.prefs.options['cardRadius'] as num?)?.toDouble();
    return Stack(fit:StackFit.expand,children:[
      widget.child,
      IgnorePointer(child:FadeTransition(
        opacity:Tween(begin:.45,end:1.0).animate(pulse.drive(CurveTween(curve:Curves.easeInOut))),
        child:DecoratedBox(decoration:BoxDecoration(
          borderRadius:BorderRadius.circular(radius==null?19:radius*.4),
          border:Border.all(color:color,width:2.5),
        )),
      )),
    ]);
  }
}

Widget unreadDirectFrame(Session session, Json chat, Widget card) {
  if ((chat['unread_count'] as int? ?? 0) <= 0) return card;
  final type = chat['type'];
  if (type?['@type'] != 'chatTypePrivate' && type?['@type'] != 'chatTypeSecret') {
    return card;
  }
  final user = type['user_id'];
  if (user == null ||
      user == session.me?['id'] ||
      session.users[user]?['type']?['@type'] != 'userTypeRegular') {
    return card;
  }
  return _DirectPulse(session.preferences, card);
}

class _DirectPulse extends StatefulWidget {
  final Preferences prefs;
  final Widget child;
  const _DirectPulse(this.prefs, this.child);

  @override
  State<_DirectPulse> createState() => _DirectPulseState();
}

class _DirectPulseState extends State<_DirectPulse>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  Timer? pause;

  Future<void> breathe() async {
    pause = null;
    await pulse.forward(from: 0);
    await pulse.reverse();
    if (mounted) {
      pause = Timer(const Duration(milliseconds: 600), breathe);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pause?.cancel();
      pause = null;
      pulse.value = 1;
    } else if (!pulse.isAnimating && pause == null) {
      breathe();
    }
  }

  @override
  void dispose() {
    pause?.cancel();
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = widget.prefs;
    final theme = Theme.of(context);
    final skin = prefs.skin;
    final accent = prefs.classic
        ? theme.colorScheme.primary
        : prefs.color('accent') != null || prefs.color('derived') != null
        ? theme.extension<CoverLight>()?.highlight ?? theme.colorScheme.primary
        : skin.key == 'Graphite' && prefs.options['scheme'] == null
        ? const Color(0xff329cff)
        : Color(skin.accent);
    final custom = prefs.options['cardRadius'] as num?;
    final radius = prefs.classic
        ? 10.0
        : (custom?.clamp(0, 100).toDouble() ??
                  (theme.extension<SurfaceValues>()?.radius ?? 19) * 2.5) *
              .4;
    final corners = BorderRadius.circular(radius);
    return AnimatedBuilder(
      animation: pulse,
      child: widget.child,
      builder: (_, child) {
        final v = Curves.easeInOut.transform(pulse.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: corners,
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: .28 + .25 * v),
                blurRadius: 6 + 6 * v,
                spreadRadius: .2,
                blurStyle: BlurStyle.outer,
              ),
            ],
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: corners,
              border: Border.all(
                width: 2.1,
                color: Color.lerp(
                  accent,
                  Colors.white,
                  .24 * v,
                )!.withValues(alpha: .78 + .22 * v),
              ),
            ),
            child: child,
          ),
        );
      },
    );
  }
}
