import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:material_ui/material_ui.dart';

import 'glass_sheet.dart';
import 'session.dart';
import 'telegram.dart';
import 'main.dart' show confirm;

String savedKey(bool gif) => gif ? 'savedAnimations17' : 'savedStickers17';
const gifRecent = 'animationHistory35';
String mediaRemote(Json item, bool gif) =>
    item[gif ? 'animation' : 'sticker']?['remote']?['id'] ?? '';
Json storedMedia(Session s, String key) =>
    Map<String, dynamic>.from(s.preferences.options[key] ?? {});
Json mediaMetadata(Json item) => {
  for (final k in [
    'duration',
    'width',
    'height',
    'mime_type',
    'emoji',
    'format',
  ])
    if (item[k] != null) k: item[k],
};
void rememberAnimation(Session s, Json item) {
  final id = mediaRemote(item, true);
  if (id.isEmpty) return;
  final db = storedMedia(s, gifRecent)..remove(id);
  s.preferences.set(gifRecent, {id: mediaMetadata(item), ...db});
}

Future<Json?> resolveMedia(Session s, String id, Json fields, bool gif) async {
  final type = gif ? 'animation' : 'sticker';
  try {
    if (id.startsWith('local35:')) {
      final leaf = id.substring(8);
      if (!RegExp(r'^creative-[0-9]+-[0-9]+\.(gif|webp)$').hasMatch(leaf) ||
          !leaf.startsWith('creative-${s.me?['id']}-')) {
        return null;
      }
      final path = '${(await getApplicationSupportDirectory()).path}/$leaf';
      if (!await File(path).exists()) return null;
      return {
        ...fields,
        '_path': path,
        type: {
          'id': id,
          'remote': {'id': id},
        },
      };
    }
    final f = await s.api
        .call('getRemoteFile', {
          'remote_file_id': id,
          'file_type': {'@type': gif ? 'fileTypeAnimation' : 'fileTypeSticker'},
        })
        .timeout(const Duration(seconds: 5));
    if (f['id'] is int) return {...fields, type: f};
  } catch (_) {}
  return null;
}

Future<void> mediaNote(BuildContext c, String text) => showDialog<void>(
  context: c,
  builder: (ctx) => GlassAlert(
    content: Text(text),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
    ],
  ),
);
Future<void> toggleMedia(
  BuildContext c,
  Session s,
  Json item,
  bool gif, {
  bool onlyAdd = false,
}) async {
  final key = savedKey(gif);
  final field = gif ? 'animation' : 'sticker';
  final id = mediaRemote(item, gif);
  if (id.isEmpty) {
    await mediaNote(c, 'Diese Datei ist nicht dauerhaft verfügbar.');
    return;
  }
  final data = await s.api.call(
    gif ? 'getSavedAnimations' : 'getFavoriteStickers',
  );
  final server = (data[gif ? 'animations' : 'stickers'] as List).cast<Json>();
  final db = storedMedia(s, key);
  final remote = server.any((m) => mediaRemote(m, gif) == id);
  final remove = remote || db.containsKey(id);
  if (!c.mounted || onlyAdd && remove) return;
  if (!remove &&
      server.length +
              db.keys
                  .where((k) => !server.any((v) => mediaRemote(v, gif) == k))
                  .length >=
          20) {
    await mediaNote(
      c,
      '20 Favoriten erreicht. Entferne zuerst einen Favoriten.',
    );
    return;
  }
  if (!onlyAdd &&
      !await confirm(
        c,
        remove ? 'Favorit entfernen?' : 'Zu Favoriten hinzufügen?',
      )) {
    return;
  }
  final input = {'@type': 'inputFileId', 'id': item[field]['id']};
  if (remove) {
    if (remote) {
      await s.api.call(gif ? 'removeSavedAnimation' : 'removeFavoriteSticker', {
        field: input,
      });
    }
    db.remove(id);
  } else {
    var synced = false;
    if (item['_path'] == null) {
      try {
        final limit = await s.api.call('getOption', {
          'name': gif ? 'saved_animations_limit' : 'favorite_stickers_limit',
        });
        if (server.length < (int.tryParse('${limit['value']}') ?? 0)) {
          final result = await s.api.call(
            gif ? 'addSavedAnimation' : 'addFavoriteSticker',
            {field: input},
          );
          synced = result['@type'] == 'ok';
        }
      } catch (_) {}
    }
    if (!synced) db[id] = mediaMetadata(item);
  }
  s.preferences.set(key, db);
  await s.preferences.pending;
  if (s.preferences.failed) throw StateError('Storage');
}
