import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';

// Native entry/exit is reference counted, including nested viewers and stories.
class ChatGuard extends StatefulWidget {
  final Session session;
  final Json chat;
  final Widget child;
  final bool forceNative;
  const ChatGuard(
    this.session,
    this.chat,
    this.child, {
    super.key,
    this.forceNative = false,
  });
  @override
  State<ChatGuard> createState() => _Shield();
}

class _Shield extends State<ChatGuard> {
  static const channel = MethodChannel('com.mancagram.app/story-protection');
  bool held = false, pending = false, failed = false;
  bool get requiredNow =>
      (widget.forceNative || Platform.isAndroid || Platform.isIOS) &&
      (widget.session.chats[widget.chat['id']]?['has_protected_content'] ??
              widget.chat['has_protected_content']) ==
          true;
  @override
  void initState() {
    super.initState();
    widget.session.addListener(sync);
    sync();
  }

  @override
  void didUpdateWidget(ChatGuard old) {
    super.didUpdateWidget(old);
    if (old.session != widget.session) {
      old.session.removeListener(sync);
      widget.session.addListener(sync);
    }
    sync();
  }

  void sync() {
    if (!requiredNow) {
      if (held || failed) {
        if (held) unawaited(leave());
        setState(() {
          held = false;
          failed = false;
        });
      }
    } else if (!held && !pending && !failed) {
      setState(() {
        pending = true;
      });
      unawaited(enter());
    }
  }

  Future<void> leave() =>
      channel.invokeMethod<void>('leave').catchError((_) {});
  Future<void> enter() async {
    try {
      await channel.invokeMethod<void>('enter');
      if (!mounted || !requiredNow) {
        await leave();
        return;
      }
      held = true;
    } catch (_) {
      failed = mounted && requiredNow;
    } finally {
      if (mounted) {
        setState(() {
          pending = false;
        });
        sync();
      }
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(sync);
    if (held) unawaited(leave());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hide = requiredNow && !held;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(offstage: hide, child: widget.child),
        if (hide)
          Scaffold(
            appBar: failed ? AppBar() : null,
            body: Center(
              child: failed
                  ? Text(
                      tr(
                        context,
                        'Bildschirmschutz nicht verfügbar',
                        'Screen protection unavailable',
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
      ],
    );
  }
}
