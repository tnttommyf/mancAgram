import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'glass.dart';
import 'timeline.dart';
import 'telegram.dart';

class ReplyDrag extends StatefulWidget {
  final Widget child;
  final VoidCallback? onReply, onBack;
  const ReplyDrag({
    super.key,
    required this.onReply,
    this.onBack,
    required this.child,
  });
  @override
  State<ReplyDrag> createState() => _Drag();
}

class _Drag extends State<ReplyDrag> with SingleTickerProviderStateMixin {
  late final motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 195),
  );
  static const limit = 76.0;
  bool edge = false, armed = false;
  double travel = 0;
  void reset() {
    armed = false;
    motion.animateBack(0, curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    if (widget.onReply == null && widget.onBack == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragDown: (d) {
        travel = 0;
        edge = d.globalPosition.dx < math.max(MediaQuery.paddingOf(c).left, 20);
      },
      onHorizontalDragUpdate: (d) {
        if (edge) return;
        travel += d.primaryDelta ?? 0;
        if (widget.onReply == null) return;
        motion.value = (-travel / limit).clamp(0, 1);
        if (!armed && motion.value >= .74) {
          armed = true;
          HapticFeedback.selectionClick();
        }
      },
      onHorizontalDragEnd: (_) {
        final trigger = armed && !edge && motion.value >= .58;
        reset();
        if (!edge && travel >= 76 && !trigger) widget.onBack?.call();
        if (trigger) {
          widget.onReply?.call();
        }
      },
      onHorizontalDragCancel: reset,
      child: AnimatedBuilder(
        animation: motion,
        child: widget.child,
        builder: (c, child) => Stack(
          fit: StackFit.passthrough,
          children: [
            if (motion.value > 0)
              Positioned(
                right: 4,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Transform.scale(
                    scale: motion.value,
                    child: Glass(
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(
                          Icons.reply_rounded,
                          size: 22,
                          color: Theme.of(c).colorScheme.primary,
                        ),
                      ),
                      blur: 0,
                    ),
                  ),
                ),
              ),
            Transform.translate(
              offset: Offset(-motion.value * limit, 0),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class ReplyPreview extends StatelessWidget {
  final Session session;
  final Json message;
  final VoidCallback close;
  const ReplyPreview(this.session, this.message, this.close, {super.key});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: session,
    builder: (c, _) {
      final d = message['content'];
      final from = message['sender_id'];
      final who = from is Json ? session.sender(from) : null;
      final name = display(who);
      final file =
          firstObject(d?['photo']?['sizes'])?['photo'] ??
          d?['video']?['thumbnail']?['file'] ??
          d?['animation']?['thumbnail']?['file'] ??
          d?['video_note']?['thumbnail']?['file'];
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Glass(
          ListTile(
            dense: true,
            leading:
                file is Json &&
                    message['self_destruct_type'] == null &&
                    d?['has_spoiler'] != true &&
                    d?['is_secret'] != true
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: RemoteImage(session, file, size: 38),
                  )
                : const Icon(Icons.reply),
            title: Text(
              name.isEmpty ? tr(c, 'Antwort', 'Reply') : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(c).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              summary(message),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: tr(c, 'Antwort abbrechen', 'Cancel reply'),
              icon: const Icon(Icons.close),
              onPressed: close,
            ),
          ),
        ),
      );
    },
  );
}
