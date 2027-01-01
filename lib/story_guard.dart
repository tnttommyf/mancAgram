import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

// Keep protection until the route is disposed, including its exit transition.
class StoryGuard extends StatefulWidget {
  final Widget child;
  final bool forceProtection;
  final bool inline;
  const StoryGuard(
    this.child, {
    super.key,
    this.forceProtection = false,
    this.inline = false,
  });
  @override
  State<StoryGuard> createState() => _Guard();
}

class _Guard extends State<StoryGuard> {
  static const channel = MethodChannel('com.mancagram.app/story-protection');
  late final native =
      Platform.isIOS || Platform.isAndroid || widget.forceProtection;
  bool active = false, failed = false;
  Future<void> leave() =>
      channel.invokeMethod<void>('leave').catchError((_) {});
  @override
  void initState() {
    super.initState();
    if (native) unawaited(start());
  }

  Future<void> start() async {
    try {
      await channel.invokeMethod<void>('enter');
      if (!mounted) {
        await leave();
        return;
      }
      setState(() => active = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    if (native && active) unawaited(leave());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !native || active
      ? widget.child
      : widget.inline
      ? SizedBox(
          height: 76,
          child: Center(
            child: failed
                ? Text(
                    tr(
                      context,
                      'Story-Schutz nicht verfügbar',
                      'Story protection unavailable',
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        )
      : Scaffold(
          appBar: failed ? AppBar() : null,
          body: Center(
            child: failed
                ? Text(
                    tr(
                      context,
                      'Story-Schutz nicht verfügbar',
                      'Story protection unavailable',
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        );
}
