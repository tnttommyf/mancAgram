import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

// Keep protection until the route is disposed, including its exit transition.
class StoryGuard extends StatefulWidget {
  final Widget child;
  const StoryGuard(this.child, {super.key});
  @override
  State<StoryGuard> createState() => _Guard();
}

class _Guard extends State<StoryGuard> {
  static const channel = MethodChannel('com.mancagram.app/story-protection');
  final native = Platform.isIOS || Platform.isAndroid;
  bool active = false, failed = false;
  @override
  void initState() {
    super.initState();
    if (native) unawaited(start());
  }

  Future<void> start() async {
    try {
      await channel.invokeMethod<void>('enter');
      if (mounted) setState(() => active = true);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    if (native) {
      unawaited(channel.invokeMethod<void>('leave').catchError((_) {}));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !native || active
      ? widget.child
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
