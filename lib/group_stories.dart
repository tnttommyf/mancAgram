import 'protected_story_ios.dart';
import 'story_guard.dart';
import 'glass_sheet.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'images.dart' show cleanImage;
import 'media_privacy.dart';
import 'profile_share.dart';
import 'telegram.dart';
import 'main.dart' show confirm;

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'glass.dart';
import 'session.dart';

// Separate public feed. The future service must derive the account from a
// verified identity and check group membership and publishing rights itself.
// No Telegram credentials, arbitrary sender IDs or client-side expiry policy.
enum StoryAsset { photo, video }

typedef PublicGroupStory = ({
  String id,
  int group,
  String name,
  Uri? avatar,
  StoryAsset kind,
  Uri media,
  DateTime published,
  DateTime expires,
  int views,
  Map<String, int> reactions,
});
typedef GroupViewer = ({
  String name,
  Uri? avatar,
  DateTime seen,
  String? reaction,
});

abstract interface class GroupStoryService {
  static const lifetime = Duration(hours: 24);
  Future<List<PublicGroupStory>> publicFeed({String? cursor});
  Future<PublicGroupStory> publish(
    int group,
    StoryAsset kind,
    Stream<List<int>> sanitized,
  );
  Future<void> delete(String id);
  Future<void> viewed(String id);
  Future<void> subscribe(int group, bool enabled);
  Future<void> react(String id, String? emoji);
  Future<List<GroupViewer>> viewers(String id, {String? cursor});
}

class GroupStoryPanel extends StatelessWidget {
  final Session s;
  final int chat;
  final VoidCallback? onConnect;
  const GroupStoryPanel(this.s, this.chat, {super.key, this.onConnect});
  @override
  Widget build(BuildContext c) => connected
      ? Glass(
          ListTile(
            leading: Avatar(s, s.chats[chat], size: 34),
            title: Text(
              tr(c, 'mancAgram · Gruppen-Stories', 'mancAgram · Group stories'),
            ),
            subtitle: ProfileShare(s).allowed
                ? _GroupCount(s, chat, key: ValueKey((s, chat)))
                : null,
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final share = ProfileShare(s);
              if (!await profileAccess(c, share) || !c.mounted) return;
              onConnect?.call();
              await Navigator.push(
                c,
                MaterialPageRoute(builder: (_) => _Feed(share, chat)),
              );
            },
          ),
        )
      : Glass(
          ListTile(
            leading: Avatar(s, s.chats[chat], size: 34),
            title: Text(
              tr(c, 'mancAgram · Story hinzufügen', 'mancAgram · Add story'),
            ),
            subtitle: Text(
              tr(
                c,
                'Blitz nicht verbunden · Öffentliche Gruppen-Stories sind noch nicht verfügbar.',
                'Public group stories are not available yet.',
              ),
            ),
            trailing: const Icon(Icons.add_photo_alternate_outlined),
            enabled: false,
          ),
        );
}

class _GroupCount extends StatefulWidget {
  final Session session;
  final int chat;
  const _GroupCount(this.session, this.chat, {super.key});
  @override
  State<_GroupCount> createState() => _GroupCountState();
}

class _GroupCountState extends State<_GroupCount> {
  late final page = ProfileShare(widget.session)
      .api('GET', '/v1/groups/${widget.chat}/stories')
      .then((data) {
        final p = widget.session.preferences;
        if (mounted &&
            p.options['publicStoryAlerts'] == true &&
            data['items'] is List) {
          p.set('groupStorySeen-${widget.chat}', [
            for (final row in data['items']) row['id'],
          ]);
        }
        return data;
      });
  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: page,
    builder: (c, s) {
      final items = s.data?['items'];
      return items is List && items.isNotEmpty
          ? Text('${items.length} Stories')
          : const SizedBox.shrink();
    },
  );
}

class _Feed extends StatefulWidget {
  final ProfileShare share;
  final int group;
  const _Feed(this.share, this.group);
  @override
  State<_Feed> createState() => _Stories();
}

class _Stories extends State<_Feed> {
  ProfileShare get service => widget.share;
  String get path => '/v1/groups/${widget.group}/stories';
  late Future<Json> listing = service.api('GET', path);
  bool busy = false, public = false;
  Timer? expiry;
  void refresh() {
    if (mounted) setState(() => listing = service.api('GET', path));
  }

  @override
  void dispose() {
    expiry?.cancel();
    super.dispose();
  }

  Future<void> post(bool video, bool visible) async {
    if (busy) return;
    final failure = blockedMedia(context);
    setState(() => busy = true);
    await service.session.guard(() async {
      final picker = ImagePicker();
      final asset = video
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(
              source: ImageSource.gallery,
              requestFullMetadata: false,
            );
      if (asset == null || !mounted) return;
      Uint8List payload;
      if (video) {
        final file = File(await safeMovie(asset.path, failure));
        try {
          if (await file.length() > 16777216) throw StateError('16 MiB');
          payload = await file.readAsBytes();
        } finally {
          if (await file.exists()) await file.delete();
        }
      } else {
        if (await asset.length() > 33554432) throw StateError('32 MiB');
        payload = (await cleanImage(await asset.readAsBytes(), false)).bytes;
      }
      if (!mounted ||
          !await confirm(
            context,
            visible
                ? tr(
                    context,
                    '24 Stunden öffentlich auf mancAgram veröffentlichen?',
                    'Publish publicly on mancAgram for 24 hours?',
                  )
                : tr(
                    context,
                    '24 Stunden mit Gruppenmitgliedern teilen?',
                    'Share with group members for 24 hours?',
                  ),
          )) {
        return;
      }
      await service.api(
        'POST',
        '$path?kind=${video ? 'video' : 'photo'}&public=$visible',
        payload,
      );
      refresh();
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> open(Json item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StoryGuard(_Playback(service, item))),
    );
    refresh();
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(
        'mancAgram · ${service.session.chats[widget.group]?['title'] ?? ''}',
      ),
      actions: [
        IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: FutureBuilder<Json>(
      future: listing,
      builder: (c, s) {
        if (s.hasError) {
          return Center(
            child: Glass(
              TextButton(
                onPressed: refresh,
                child: Text(
                  tr(
                    c,
                    'Zugriff oder Verbindung prüfen · Erneut versuchen',
                    'Check access or connection · Retry',
                  ),
                ),
              ),
            ),
          );
        }
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = s.requireData;
        final rows = (data['items'] as List).cast<Json>();
        expiry?.cancel();
        if (rows.isNotEmpty) {
          final end = DateTime.fromMillisecondsSinceEpoch(
            rows.first['expires'] * 1000,
          );
          expiry = Timer(
            end.difference(DateTime.now()).isNegative
                ? const Duration(minutes: 1)
                : end.difference(DateTime.now()) + const Duration(seconds: 1),
            refresh,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (data['post'] == true)
              Glass(
                Column(
                  children: [
                    if (data['public'] == true)
                      SwitchListTile(
                        title: Text(
                          tr(
                            c,
                            'Auch für Nichtmitglieder',
                            'Also visible to non-members',
                          ),
                        ),
                        value: public,
                        onChanged: busy
                            ? null
                            : (v) => setState(() => public = v),
                      ),
                    if (busy) const LinearProgressIndicator(),
                    for (final video in [false, true])
                      ListTile(
                        leading: Icon(video ? Icons.movie : Icons.photo),
                        title: Text(
                          video
                              ? 'Video · 60 s · 16 MiB'
                              : tr(c, 'Foto hinzufügen', 'Add photo'),
                        ),
                        onTap: busy
                            ? null
                            : () =>
                                  post(video, public && data['public'] == true),
                      ),
                  ],
                ),
              ),
            if (rows.isEmpty)
              Text(
                tr(
                  c,
                  'Keine aktiven mancAgram-Stories',
                  'No active mancAgram stories',
                ),
              ),
            for (final item in rows)
              Glass(
                ListTile(
                  leading: Icon(
                    item['kind'] == 'video' ? Icons.play_circle : Icons.image,
                  ),
                  title: Text(
                    item['public'] == true
                        ? tr(c, 'Öffentlich', 'Public')
                        : tr(c, 'Mitglieder', 'Members'),
                  ),
                  subtitle: Text(
                    "◉ ${item['views']}   ${(item['reactions'] as Map).entries.map((p) => '${p.key} ${p.value}').join(' ')}",
                  ),
                  onTap: () => open(item),
                  trailing: item['manage'] != true
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => service.session.guard(() async {
                            if (await confirm(
                              c,
                              tr(c, 'Story löschen?', 'Delete story?'),
                            )) {
                              await service.api(
                                'DELETE',
                                "/v1/stories/${item['id']}",
                              );
                              refresh();
                            }
                          }),
                        ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Playback extends StatefulWidget {
  final ProfileShare share;
  final Json item;
  const _Playback(this.share, this.item);
  @override
  State<_Playback> createState() => _Player();
}

class _Player extends State<_Playback> {
  ProfileShare get service => widget.share;
  String get path => "/v1/stories/${widget.item['id']}";
  late final Future<Uint8List> content = load();
  late String? mine = widget.item['mine'];
  VideoPlayerController? player;
  Directory? folder;
  Timer? expiry;
  bool ready = false;
  Future<Uint8List> load() async {
    final bytes = await service.media(widget.item['id']);
    if (!mounted) return bytes;
    final left = DateTime.fromMillisecondsSinceEpoch(
      widget.item['expires'] * 1000,
    ).difference(DateTime.now());
    if (left.isNegative) throw StateError('expired');
    expiry = Timer(left, () {
      if (mounted) Navigator.of(context).removeRoute(ModalRoute.of(context)!);
    });
    if (widget.item['kind'] == 'video') {
      final dir = await (await getTemporaryDirectory()).createTemp('mg-story-');
      try {
        final file = await File('${dir.path}/clip.mp4').writeAsBytes(bytes);
        if (!mounted) {
          await dir.delete(recursive: true);
          return bytes;
        }
        folder = dir;
        if (Platform.isIOS) return bytes;
        final controller = player = VideoPlayerController.file(file);
        await controller.initialize().timeout(const Duration(seconds: 15));
        if (mounted) await controller.play();
      } catch (_) {
        if (folder == null && await dir.exists()) {
          await dir.delete(recursive: true);
        }
        rethrow;
      }
    } else {
      if (!mounted || Platform.isIOS) return bytes;
      await precacheImage(MemoryImage(bytes), context, onError: (e, st) {});
    }
    return bytes;
  }

  Future<void> mark() async {
    if (!mounted || ready) return;
    await service.session.guard(() async {
      await service.api('POST', '$path/view');
      if (mounted) setState(() => ready = true);
    });
  }

  @override
  void dispose() {
    expiry?.cancel();
    final dir = folder;
    final cleanup = player?.dispose() ?? Future<void>.value();
    if (dir != null) {
      unawaited(
        cleanup.whenComplete(() async {
          if (await dir.exists()) await dir.delete(recursive: true);
        }),
      );
    }
    super.dispose();
  }

  Future<void> audience() async {
    final viewers = <Json>[];
    while (mounted) {
      final page = await service.api(
        'GET',
        "$path/viewers${viewers.isEmpty ? '' : '?before=${viewers.last['uid']}'}",
      );
      final items = (page['items'] as List).cast<Json>();
      viewers.addAll(items);
      if (items.length < 100) break;
    }
    if (!mounted) return;
    await glassSheet<void>(
      context: context,
      framed: true,
      builder: (c) => Glass(
        ListView(
          children: [
            Text(
              tr(c, 'Aufrufe · ${viewers.length}', 'Views · ${viewers.length}'),
            ),
            for (final v in viewers)
              sheetOption(
                ListTile(
                  leading: Icon(Icons.auto_stories_outlined),
                  title: Text(displayName(v['uid'])),
                  trailing: Text(v['reaction'] ?? ''),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String displayName(int id) {
    final u = service.session.users[id];
    final name = "${u?['first_name'] ?? ''} ${u?['last_name'] ?? ''}".trim();
    return name.isEmpty ? 'ID $id' : name;
  }

  bool scheduled = false;
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: const Text('mancAgram · Story'),
      actions: [
        if (widget.item['audience'] == true)
          IconButton(
            icon: const Icon(Icons.visibility),
            onPressed: () => service.session.guard(audience),
          ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<Uint8List>(
        future: content,
        builder: (c, s) {
          if (s.hasError) {
            return Center(
              child: Text(tr(c, 'Story nicht verfügbar', 'Story unavailable')),
            );
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!scheduled && !Platform.isIOS) {
            scheduled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) => mark());
          }
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: Platform.isIOS
                      ? ProtectedStoryMedia(
                          path: folder == null
                              ? null
                              : '${folder!.path}/clip.mp4',
                          bytes: folder == null ? s.requireData : null,
                          video: folder != null,
                          onReady: mark,
                        )
                      : player == null
                      ? Image.memory(s.requireData, fit: BoxFit.contain)
                      : GestureDetector(
                          onTap: () => player!.value.isPlaying
                              ? player!.pause()
                              : player!.play(),
                          child: AspectRatio(
                            aspectRatio: player!.value.aspectRatio,
                            child: VideoPlayer(player!),
                          ),
                        ),
                ),
              ),
              Glass(
                Wrap(
                  children: [
                    for (final emoji in ['❤️', '🔥', '👍', '🤣', '👏', '😍'])
                      TextButton(
                        onPressed: !ready
                            ? null
                            : () => service.session.guard(() async {
                                final value = mine == emoji ? null : emoji;
                                await service.api('PUT', '$path/reaction', {
                                  'emoji': value,
                                });
                                if (mounted) setState(() => mine = value);
                              }),
                        child: Text(
                          emoji,
                          style: TextStyle(fontSize: mine == emoji ? 26 : 19),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
