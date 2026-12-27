import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'session.dart';
import 'telegram.dart';

// Native entry/exit is reference counted, including nested viewers and stories.
class ChatGuard extends StatefulWidget {
  static bool protectedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ChatProtection>()?.active ??
      false;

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

// Inline media must follow the same group status as the native window.
class _ChatProtection extends InheritedWidget {
  final bool active;
  const _ChatProtection(this.active, {required super.child});

  @override
  bool updateShouldNotify(_ChatProtection oldWidget) =>
      active != oldWidget.active;
}

class _Shield extends State<ChatGuard> with WidgetsBindingObserver {
  static const channel = MethodChannel('com.mancagram.app/story-protection');
  bool held = false, pending = false, failed = false;
  bool checking = false;
  String? heldScope;
  String? get scope {
    if (!Platform.isIOS && !widget.forceNative) return null;
    final id = widget.chat['id'];
    final type = widget.session.chats[id]?['type'] ?? widget.chat['type'];
    if (id is! int || id >= 0 || type?['is_channel'] == true ||
        type?['@type'] == 'chatTypeSecret') {
      return null;
    }
    return 'protectedGroup';
  }
  bool get native => widget.forceNative || Platform.isAndroid || Platform.isIOS;
  bool get requiredNow {
    final id = widget.chat['id'];
    final flag = widget.session.chats[id]?['has_protected_content'] ??
        widget.chat['has_protected_content'];
    return native && (flag == true || (id is int && id < 0 && flag == null));
  }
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
    if (!native || !s.ready || id is! int || id >= 0) {
      return;
    }
    final request = ++generation;
    final previous = (s.chats[id] ?? widget.chat)['has_protected_content'];
    // A cached false must not expose the first frame before TDLib replies.
    if (!requiredNow && !checking) setState(() => checking = true);
    try {
      final result = await s.api
          .call('getChat', {'chat_id': id})
          .timeout(const Duration(seconds: 3));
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
      // Keep the existing protection on failure.
    } finally {
      if (mounted && request == generation && checking) {
        setState(() => checking = false);
      }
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
      checking = false;
      failed = false;
      refresh();
    }
    sync();
  }

  void sync() {
    if (!requiredNow || (held && heldScope != scope)) {
      if (held || failed) {
        if (held) unawaited(leave(heldScope));
        setState(() {
          held = false;
          failed = false;
        });
      }
    }
    if (requiredNow && !held && !pending && !failed) {
      setState(() {
        pending = true;
      });
      unawaited(enter());
    }
  }

  Future<void> leave(String? activeScope) =>
      channel.invokeMethod<void>('leave', activeScope).catchError((_) {});
  Future<void> enter() async {
    final requested = scope;
    try {
      await channel.invokeMethod<void>('enter', requested);
      if (!mounted || !requiredNow || scope != requested) {
        await leave(requested);
        return;
      }
      heldScope = requested;
      held = true;
    } catch (_) {
      failed = mounted && requiredNow && scope == requested;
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
    if (held) unawaited(leave(heldScope));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final protect = requiredNow;
    final hide = protect ? !held : checking;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: hide,
          child: _ChatProtection(protect, child: widget.child),
        ),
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
