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
  final bool media;
  const StoryGuard(
    this.child, {
    super.key,
    this.forceProtection = false,
    this.inline = false,
    this.media = false,
  });
  @override
  State<StoryGuard> createState() => _Guard();
}

class _Guard extends State<StoryGuard> {
  @override
  Widget build(BuildContext context) {
    // Drop the native lease once a different opaque route covers this area.
    // Reacquire before mounting the first visible frame on return.
    if (widget.inline && !TickerMode.valuesOf(context).enabled) {
      return const SizedBox.shrink();
    }
    return _Lease(widget);
  }
}

class _Lease extends StatefulWidget {
  final StoryGuard guard;
  const _Lease(this.guard);
  @override
  State<_Lease> createState() => _LeaseState();
}

class _LeaseState extends State<_Lease> {
  static const channel = MethodChannel('com.mancagram.app/story-protection');
  late final native =
      Platform.isIOS || Platform.isAndroid || widget.guard.forceProtection;
  bool active = false, failed = false;
  Future<void> leave() => channel
      .invokeMethod<void>('leave', Platform.isIOS ? 'protectedGroup' : null)
      .catchError((_) {});
  @override
  void initState() {
    super.initState();
    if (native) unawaited(start());
  }

  Future<void> start() async {
    try {
      await channel.invokeMethod<void>(
        'enter',
        Platform.isIOS ? 'protectedGroup' : null,
      );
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
      ? widget.guard.child
      : widget.guard.inline
      ? SizedBox(
          height: 76,
          child: Center(
            child: failed
                ? Text(
                    tr(
                      context,
                      widget.guard.media
                          ? 'Medienschutz nicht verfügbar'
                          : 'Story-Schutz nicht verfügbar',
                      widget.guard.media
                          ? 'Media protection unavailable'
                          : 'Story protection unavailable',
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
                      widget.guard.media
                          ? 'Medienschutz nicht verfügbar'
                          : 'Story-Schutz nicht verfügbar',
                      widget.guard.media
                          ? 'Media protection unavailable'
                          : 'Story protection unavailable',
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        );
}
