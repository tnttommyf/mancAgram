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

class _Shield extends State<ChatGuard> with WidgetsBindingObserver {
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
    WidgetsBinding.instance.addObserver(this);
    widget.session.addListener(sync);
    sync();
    refresh();
  }

  int generation = 0;
  Future<void> refresh() async {
    final s = widget.session;
    final id = widget.chat['id'];
    if (!(widget.forceNative || Platform.isAndroid || Platform.isIOS) ||
        !s.ready ||
        id is! int ||
        id >= 0) {
      return;
    }
    final request = ++generation;
    final previous = (s.chats[id] ?? widget.chat)['has_protected_content'];
    try {
      final result = await s.api.call('getChat', {'chat_id': id});
      final value = result['has_protected_content'];
      if (!mounted ||
          request != generation ||
          !identical(widget.session, s) ||
          widget.chat['id'] != id ||
          result['id'] != id ||
          value is! bool ||
          !s.ready ||
          (s.chats[id] ?? widget.chat)['has_protected_content'] != previous) {
        return;
      }
      if (value != previous) {
        widget.chat['has_protected_content'] = value;
        s.update({
          '@type': 'updateChatHasProtectedContent',
          'chat_id': id,
          'has_protected_content': value,
        });
        sync();
      }
    } catch (_) {
      // A failed refresh must never release the active native shield.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      failed = false;
      sync();
      refresh();
    }
  }

  @override
  void didUpdateWidget(ChatGuard old) {
    super.didUpdateWidget(old);
    if (old.session != widget.session) {
      old.session.removeListener(sync);
      widget.session.addListener(sync);
    }
    if (old.session != widget.session || old.chat['id'] != widget.chat['id']) {
      generation++;
      refresh();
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
    WidgetsBinding.instance.removeObserver(this);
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
