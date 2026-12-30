import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'finish.dart';
import 'glass.dart';
import 'main.dart' show accounts;
import 'session.dart';

// Preview data never becomes part of a design draft, thumbnail or upload.
Session? previewAccount([Session? fallback]) =>
    accounts.sessions.isEmpty ? fallback : accounts.sessions[accounts.active];

String previewName(BuildContext c, [Session? fallback]) {
  final name = display(previewAccount(fallback)?.me);
  return name.isEmpty ? tr(c, 'Mein Profil', 'My profile') : name;
}

class PreviewAvatar extends StatelessWidget {
  final Session? session;
  final double size;
  const PreviewAvatar({super.key, this.session, this.size = 36});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([accounts, ?session]),
    builder: (c, _) {
      final s = previewAccount(session);
      final me = s?.me;
      final photo = me?['profile_photo'];
      final placeholder = Icon(Icons.person_outline, size: size * .5);
      Widget content = placeholder;
      for (final key in ['small', 'big']) {
        final local = photo?[key]?['local'];
        final path = local?['path'];
        if (local?['is_downloading_completed'] == true &&
            path is String &&
            path.isNotEmpty &&
            File(path).existsSync()) {
          content = ClipOval(
            child: Image.file(
              File(path),
              key: ValueKey((s, me?['id'], path)),
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(c)).round(),
              errorBuilder: (_, _, _) => placeholder,
            ),
          );
          break;
        }
      }
      return Lens(CircleAvatar(radius: size / 2, child: content));
    },
  );
}

class PreviewLabel extends StatelessWidget {
  final Session? session;
  final TextStyle? style;
  const PreviewLabel({super.key, this.session, this.style});
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: Listenable.merge([accounts, ?session]),
    builder: (context, _) => Text(
      previewName(context, session),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style ?? const TextStyle(fontWeight: FontWeight.w700),
    ),
  );
}

class PreviewPerson extends StatelessWidget {
  final Session? session;
  final double size;
  final String? message;
  const PreviewPerson({super.key, this.session, this.size = 36, this.message});
  @override
  Widget build(BuildContext c) => Row(
    children: [
      PreviewAvatar(session: session, size: size),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PreviewLabel(session: session),
            if (message != null)
              Text(message!, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    ],
  );
}
