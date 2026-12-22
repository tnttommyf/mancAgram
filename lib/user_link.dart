import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'finish.dart';
import 'glass.dart';
import 'profile_parts.dart' show copyValue;
import 'session.dart';
import 'telegram.dart';

// A text span is its own hit target. Let the hold recognizer compete before
// the enclosing message recognizer, without replacing normal taps or drags.
class UserLinkTap extends TapGestureRecognizer {
  final LongPressGestureRecognizer hold = LongPressGestureRecognizer();
  @override
  void addAllowedPointer(PointerDownEvent event) {
    hold.addPointer(event);
    super.addAllowedPointer(event);
  }

  @override
  void dispose() {
    hold.dispose();
    super.dispose();
  }
}

typedef UserTarget = ({int? id, String? handle});
UserTarget? userTarget(String raw) {
  final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
  if (uri == null || uri.userInfo.isNotEmpty || uri.hasPort) return null;
  String? handle;
  if (uri.scheme == 'tg') {
    if (uri.host == 'user') {
      final id = int.tryParse(uri.queryParameters['id'] ?? '');
      return id != null && id > 0 ? (id: id, handle: null) : null;
    }
    if (uri.host == 'resolve' && !uri.queryParameters.containsKey('post')) {
      handle = uri.queryParameters['domain'];
    }
  } else if (const {'https', 'http'}.contains(uri.scheme)) {
    final parts = uri.pathSegments.where((p) => p.isNotEmpty);
    if (const {
          't.me',
          'www.t.me',
          'telegram.me',
          'www.telegram.me',
          'telegram.dog',
        }.contains(uri.host) &&
        parts.length == 1) {
      handle = parts.first;
    } else if (uri.host.endsWith('.t.me') && parts.isEmpty) {
      handle = uri.host.substring(0, uri.host.length - 5);
    }
  }
  if (handle == null ||
      !RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{0,31}$').hasMatch(handle)) {
    return null;
  }
  return (id: null, handle: handle);
}

Future<void> copyUserMenu(
  BuildContext c,
  Session session,
  UserTarget target,
  Offset point,
  VoidCallback? fallback,
) async {
  int? id = target.id;
  if (id == null) {
    try {
      final chat = await session.api
          .call('searchPublicChat', {'username': target.handle})
          .timeout(const Duration(seconds: 8));
      id = chat['type']?['user_id'];
    } catch (_) {
      id = null;
    }
  }
  if (!c.mounted) return;
  if (id == null || id <= 0) {
    if (fallback != null) {
      fallback();
    } else {
      ScaffoldMessenger.of(c).showSnackBar(
        SnackBar(
          content: Text(tr(c, 'Benutzer nicht verfügbar', 'User unavailable')),
        ),
      );
    }
    return;
  }
  Json? u = session.users[id];
  try {
    final fresh = await session.api
        .call('getUser', {'user_id': id})
        .timeout(const Duration(seconds: 5));
    if (fresh['id'] == id) u = fresh;
  } catch (_) {
    /* The verified numeric target remains available offline. */
  }
  if (!c.mounted || ModalRoute.of(c)?.isCurrent == false) return;
  final names =
      (u?['usernames']?['active_usernames'] as List?)
          ?.whereType<String>()
          .where((s) => s.isNotEmpty)
          .toList() ??
      [];
  final handle =
      names
          .where((n) => n.toLowerCase() == target.handle?.toLowerCase())
          .firstOrNull ??
      names.firstOrNull;
  final selected = await showDialog<String>(
    context: c,
    barrierColor: Colors.black26,
    useSafeArea: false,
    builder: (ctx) => LayoutBuilder(
      builder: (_, box) {
        final safe = MediaQuery.paddingOf(ctx);
        final w = (box.maxWidth - 16).clamp(0, 276).toDouble();
        final y = (point.dy + 6)
            .clamp(
              safe.top,
              (box.maxHeight - safe.bottom - 146).clamp(
                safe.top,
                double.infinity,
              ),
            )
            .toDouble();
        Widget row(IconData icon, String label, String value) => ListTile(
          dense: true,
          leading: MetalIcon(icon, size: 19),
          title: Text(label),
          onTap: () => Navigator.pop(ctx, value),
        );
        return Stack(
          children: [
            Positioned(
              left: (point.dx - w / 2).clamp(8.0, box.maxWidth - w - 8),
              top: y,
              width: w,
              child: Material(
                type: MaterialType.transparency,
                child: Glass(
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight - y),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (handle != null)
                            row(
                              Icons.alternate_email_rounded,
                              tr(
                                ctx,
                                '@Benutzername kopieren',
                                'Copy @username',
                              ),
                              '@$handle',
                            ),
                          row(
                            Icons.numbers,
                            tr(ctx, 'Benutzer-ID kopieren', 'Copy user ID'),
                            '$id',
                          ),
                        ],
                      ),
                    ),
                  ),
                  radius: 18,
                  opacity: 1,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
  if (c.mounted && selected != null) copyValue(c, selected);
}
