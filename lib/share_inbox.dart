import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import 'chat_candidates.dart';
import 'composer.dart' show formatted;
import 'glass.dart';
import 'images.dart';
import 'media_privacy.dart';
import 'papers.dart';
import 'security_settings.dart';
import 'session.dart';
import 'skins.dart';
import 'telegram.dart';

// Only the active account owns this channel. Never export credentials or
// message bodies to the extension, or recipient names when App Lock is enabled.
class ShareInbox {
  ShareInbox(this.s, this.context);
  final Session s;
  final BuildContext context;
  static const channel = MethodChannel('com.mancagram.app/incoming');
  static ShareInbox? owner;
  Timer? debounce;
  AppLifecycleListener? lifecycle;
  bool showing = false, ready = false;
  bool get current => owner == this && context.mounted;
  void start() {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    owner = this;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'available') await take();
    });
    lifecycle = AppLifecycleListener(onResume: () => unawaited(take()));
    s.addListener(changed);
    deviceProtection.addListener(privacy);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (current) {
        changed();
      }
    });
  }

  void dispose() {
    debounce?.cancel();
    lifecycle?.dispose();
    s.removeListener(changed);
    deviceProtection.removeListener(privacy);
    if (owner == this) {
      owner = null;
      channel.setMethodCallHandler(null);
      if (Platform.isIOS) unawaited(directory(clear: true));
    }
  }

  void privacy() {
    unawaited(directory());
  }

  void changed() {
    if (!current) return;
    if (ready != s.initialized) {
      ready = s.initialized;
      if (ready) {
        unawaited(take());
      } else {
        unawaited(directory(clear: true));
      }
    }
    if (!Platform.isIOS || debounce != null) return;
    debounce = Timer(const Duration(seconds: 3), () {
      debounce = null;
      if (current) unawaited(directory());
    });
  }

  String previous = '';
  Future<void> directory({bool clear = false}) async {
    if (!Platform.isIOS) return;
    try {
      final blocked =
          clear ||
          !s.initialized ||
          deviceProtection.enabled ||
          deviceProtection.unavailable;
      final data = blocked
          ? null
          : {
              'account': s.me!['id'].toString(),
              'chats': [
                for (final row in shareChats(s))
                  {'id': row['id'].toString(), 'title': shareTitle(s, row)},
              ],
              'accent':
                  Theme.of(context).colorScheme.primary.toARGB32() & 0xffffff,
            };
      final encoded = jsonEncode(data);
      if (previous == encoded && !clear) return;
      previous = encoded;
      await channel.invokeMethod<void>('directory', data);
    } on Exception {
      previous = '';
    }
  }

  Future<void> take() async {
    if (!current ||
        showing ||
        !s.initialized ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    showing = true;
    try {
      while (current && s.initialized) {
        final item = await channel.invokeMapMethod<String, dynamic>('take');
        if (item == null || !current || !context.mounted) return;
        if (item['error'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Geteilte Inhalte konnten nicht gelesen werden.'),
            ),
          );
          continue;
        }
        final files = List<String>.from(item['files'] ?? []);
        final account = item['account'] ?? '';
        if (account != '' && account != s.me!['id'].toString()) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bitte im ursprünglichen Konto erneut teilen.'),
            ),
          );
          continue;
        }
        final selected = <int>{
          for (final id in item['selected'] ?? [])
            if (int.tryParse(id) != null) int.parse(id),
        };
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ShareReview(
              s,
              files,
              item['text'] ?? '',
              item['note'] ?? '',
              selected,
            ),
          ),
        );
      }
    } on PlatformException {
      if (current && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Übergabe nicht verfügbar.')),
        );
      }
    } finally {
      showing = false;
    }
  }
}

String shareTitle(Session s, Json row) =>
    s.me?['id'] == row['id'] ? 'mancSpace' : row['title'] ?? '';
List<Json> shareChats(Session s) => chatCandidates(s).values
    .where(
      (chat) =>
          s.effectiveChat(chat)['permissions']['can_send_basic_messages'] ==
              true &&
          chat['type']?['is_channel'] != true &&
          chat['type']?['@type'] != 'chatTypeSecret',
    )
    .toList();
String ext(String path) => path.split('.').last.toLowerCase();
bool raster(String path) => const {
  'jpg',
  'jpeg',
  'png',
  'bmp',
  'webp',
  'heic',
  'heif',
  'avif',
  'tif',
  'tiff',
}.contains(ext(path));

Future<Json> shareFile(String path, int slot, String failure) async {
  final file = XFile(path);
  final kind = ext(path);
  if (raster(path)) {
    final photo = await localPhoto(file, false, slot);
    return {
      '@type': 'inputMessagePhoto',
      'photo': {
        '@type': 'inputPhoto',
        ...photo,
        'added_sticker_file_ids': <int>[],
      },
    };
  }
  Json local(String name) => {'@type': 'inputFileLocal', 'path': name};
  if (kind == 'gif') {
    final head = await File(path).openRead(0, 10).first;
    if (head.length < 10 ||
        !{'GIF87a', 'GIF89a'}.contains(latin1.decode(head.take(6).toList()))) {
      throw FormatException(failure);
    }
    return {
      '@type': 'inputMessageAnimation',
      'animation': {
        '@type': 'inputAnimation',
        'animation': local(path),
        'width': head[6] + head[7] * 256,
        'height': head[8] + head[9] * 256,
        'duration': 0,
        'added_sticker_file_ids': <int>[],
      },
    };
  }
  if (const {'mp4', 'm4v', 'mov', '3gp', '3gpp', 'qt'}.contains(kind)) {
    final safe = await safeMovie(path, failure);
    final video = VideoPlayerController.file(File(safe));
    try {
      await video.initialize();
      return {
        '@type': 'inputMessageVideo',
        'video': {
          '@type': 'inputVideo',
          'video': local(safe),
          'width': video.value.size.width.round(),
          'height': video.value.size.height.round(),
          'duration': video.value.duration.inSeconds,
          'supports_streaming': false,
          'added_sticker_file_ids': <int>[],
        },
      };
    } finally {
      await video.dispose();
    }
  }
  if (const {
    'm4a',
    'aac',
    'flac',
    'opus',
    'mp3',
    'wav',
    'ogg',
  }.contains(kind)) {
    return {
      '@type': 'inputMessageAudio',
      'audio': {
        '@type': 'inputAudio',
        'audio': local(path),
        'title': file.name.runes.take(64).map(String.fromCharCode).join(),
        'performer': '',
        'duration': 0,
      },
    };
  }
  final safe = await documentPath(file, slot, failure);
  return {
    '@type': 'inputMessageDocument',
    'document': {
      '@type': 'inputDocument',
      'document': local(safe),
      'disable_content_type_detection': true,
    },
  };
}

class ShareReview extends StatefulWidget {
  final Session s;
  final List<String> files;
  final String text, note;
  final Set<int> initial;
  const ShareReview(
    this.s,
    this.files,
    this.text,
    this.note,
    this.initial, {
    super.key,
  });
  @override
  State<ShareReview> createState() => _Review();
}

class _Review extends State<ShareReview> {
  Session get s => widget.s;
  late final account = s.me?['id'];
  final chosen = <int>{};
  late final note = TextEditingController(text: widget.note);
  String query = '', error = '';
  bool sending = false;
  final attempted = <int>{};
  @override
  void initState() {
    super.initState();
    chosen.addAll(
      shareChats(s).map<int>((r) => r['id']).where(widget.initial.contains),
    );
    s.addListener(refresh);
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(refresh);
    note.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (sending || chosen.isEmpty) return;
    final targets = chosen.toList();
    final body = [
      if (widget.text.isNotEmpty) widget.text,
      if (note.text.trim().isNotEmpty) note.text.trim(),
    ].join('\n');
    setState(() {
      sending = true;
      error = '';
    });
    final failure = blockedMedia(context);
    try {
      final payload = <Json>[
        for (final path in widget.files) await shareFile(path, s.slot, failure),
        for (final part in splitText(body))
          {'@type': 'inputMessageText', 'text': formatted(part)},
      ];
      if (payload.isEmpty) throw const FormatException();
      for (final id in targets) {
        if (!mounted ||
            !s.initialized ||
            account != s.me?['id'] ||
            deviceProtection.locked) {
          return;
        }
        if (!shareChats(s).any((row) => row['id'] == id)) continue;
        final fresh = await s.api.call('getChat', {'chat_id': id});
        if (fresh['id'] != id || fresh['type']?['is_channel'] == true) continue;
        final rights = s.effectiveChat(fresh)['permissions'];
        if (payload.any((item) {
          final key = switch (item['@type']) {
            'inputMessageAnimation' => 'other_messages',
            'inputMessageVideo' => 'videos',
            'inputMessageAudio' => 'audios',
            'inputMessagePhoto' => 'photos',
            'inputMessageDocument' => 'documents',
            _ => 'basic_messages',
          };
          return rights['can_send_$key'] == false ||
              fresh['permissions']?['can_send_$key'] == false &&
                  s.membership(fresh) == null;
        })) {
          continue;
        }
        attempted.add(id);
        for (final item in payload) {
          if (!mounted ||
              !s.initialized ||
              account != s.me?['id'] ||
              deviceProtection.locked) {
            return;
          }
          final result = await s.api.call('sendMessage', {
            'chat_id': id,
            'input_message_content': item,
          });
          if (result['id'] is! int ||
              result['sending_state']?['@type'] ==
                  'messageSendingStateFailed') {
            throw StateError('Telegram');
          }
        }
        chosen.remove(id);
      }
      if (!mounted) return;
      if (chosen.isEmpty) {
        Navigator.pop(context);
        return;
      }
      error = 'Einige Empfänger sind nicht erreichbar oder erlauben diesen Inhalt nicht.';
    } catch (_) {
      error = attempted.isEmpty
          ? 'Inhalt konnte nicht sicher vorbereitet oder übergeben werden.'
          : 'Versand möglicherweise unvollständig. Bitte den Chat prüfen. Es erfolgt keine automatische Wiederholung.';
    } finally {
      if (mounted) {
        setState(() {
          chosen.removeAll(attempted);
          sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = shareChats(s);
    final rows = all
        .where(
          (row) =>
              matchesChat(s, row, query) ||
              shareTitle(s, row).toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    return PopScope(
      canPop: !sending,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mit mancAgram teilen'),
          actions: [
            TextButton(
              onPressed: sending || chosen.isEmpty ? null : send,
              child: Text('Senden (${chosen.length})'),
            ),
          ],
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            BackdropScene(
              s.preferences,
              s.preferences.skin,
              area: PaperArea.list,
            ),
            SafeArea(
              child: Column(
                children: [
                  Flexible(
                    flex: 2,
                    child: Glass(
                      ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          if (widget.text.isNotEmpty) Text(widget.text),
                          for (final path in widget.files)
                            ListTile(
                              leading: raster(path) || ext(path) == 'gif'
                                  ? Image.file(
                                      File(path),
                                      width: 54,
                                      height: 54,
                                      cacheWidth: 140,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) =>
                                          const Icon(Icons.insert_drive_file),
                                    )
                                  : const Icon(Icons.attach_file),
                              title: Text(path.split('/').last),
                            ),
                          TextField(
                            controller: note,
                            enabled: !sending,
                            maxLines: null,
                            decoration: const InputDecoration(
                              hintText: 'Nachricht hinzufügen',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (sending) const LinearProgressIndicator(),
                  if (error.isNotEmpty) Text(error),
                  Glass(
                    TextField(
                      enabled: !sending,
                      onChanged: (v) => setState(() => query = v),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Chats und Gruppen suchen',
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (c, i) {
                        final row = rows[i];
                        final int id = row['id'];
                        return Glass(
                          CheckboxListTile(
                            value: chosen.contains(id),
                            title: Text(shareTitle(s, row)),
                            subtitle: Text('$id'),
                            onChanged: sending || attempted.contains(id)
                                ? null
                                : (v) => setState(() {
                                    if (v == true) {
                                      chosen.add(id);
                                    } else {
                                      chosen.remove(id);
                                    }
                                  }),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Iterable<String> splitText(String text) sync* {
  var buffer = StringBuffer();
  for (final grapheme in text.characters) {
    if (grapheme.length > 4096) throw const FormatException();
    if (buffer.length + grapheme.length > 4096) {
      yield buffer.toString();
      buffer = StringBuffer();
    }
    buffer.write(grapheme);
  }
  if (buffer.isNotEmpty) yield buffer.toString();
}
