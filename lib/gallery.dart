import 'story_guard.dart';
import 'video_transfer.dart';
import 'timed_media.dart' show timedLabel;
import 'voice.dart' show stamp;
import 'chat_guard.dart';
import 'protected_story_ios.dart';
import 'glass_sheet.dart';
import 'appearance.dart' show tr;
import 'timeline.dart' show Playback;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'session.dart';
import 'telegram.dart';
import 'glass.dart';

Json? best(Json? item) {
  final sizes = (item?['sizes'] as List? ?? []).whereType<Json>().toList();
  sizes.removeWhere((v) => v['photo']?['id'] is! int);
  int pixels(Json v) => (v['width'] ?? 0) * (v['height'] ?? 1);
  sizes.sort((a, b) => pixels(a).compareTo(pixels(b)));
  return sizes.lastOrNull?['photo'] ?? item?['big'] ?? item?['small'];
}

bool visiblePhoto(Json m) {
  final d = m['content'];
  return d?['@type'] == 'messagePhoto' &&
      d['has_spoiler'] != true &&
      d['is_secret'] != true &&
      m['self_destruct_type'] == null &&
      best(d['photo']) != null;
}

void album(
  BuildContext c,
  Session s,
  Iterable<Json> rows,
  Json target, {
  ValueChanged<int>? forward,
}) {
  if (!visiblePhoto(target)) return;
  final all = rows.where(visiblePhoto).toList();
  var start = all.indexWhere(
    (m) => m['id'] == target['id'] && m['chat_id'] == target['chat_id'],
  );
  if (start < 0) {
    start = all.length;
    all.add(target);
  }
  final files = <Json>[
    for (final m in all)
      {
        ...best(m['content']['photo'])!,
        'sourceChat': m['chat_id'],
        'sourceMessage': m['id'],
      },
  ];
  Navigator.push(
    c,
    MaterialPageRoute<bool>(
      builder: (_) =>
          Portraits(s, files, start, false, null, onForward: forward),
    ),
  );
}

bool samePortrait(Json a, Json b) {
  final id = a['id'];
  final first = best(a), second = best(b);
  final unique = first?['remote']?['unique_id'];
  return identical(a,b) ||
      (id != null && id != 0 && id == b['id']) ||
      (first?['id'] != null && first?['id'] == second?['id']) ||
      (unique is String && unique.isNotEmpty && unique == second?['remote']?['unique_id']);
}

// Only use photos supplied by Telegram for this account and profile.
List<Json> visiblePortraits(Iterable<Json> items, Json? publicPhoto) {
  final result = <Json>[];
  for (final item in items) {
    if (best(item) == null ||
        (publicPhoto != null && best(publicPhoto) != null && samePortrait(item, publicPhoto)) ||
        result.any((v) => samePortrait(v, item))) { continue; }
    result.add(item);
  }
  if (publicPhoto != null && best(publicPhoto) != null) result.add(publicPhoto);
  return result;
}

Future<bool?> gallery(
  BuildContext context,
  Session s,
  List<Json> items, {
  int start = 0,
  bool edit = false,
  int? group,
  Json? publicPhoto,
  bool openPublic = false,
  ValueChanged<int>? onEditIndex,
}) async {
  final ordered = visiblePortraits(items, publicPhoto);
  if (ordered.isEmpty || !context.mounted) return null;
  final selected = openPublic || items.isEmpty
      ? ordered.last : items[start.clamp(0, items.length - 1)];
  final index = ordered.indexWhere((v) => samePortrait(v, selected));
  return Navigator.push(
    context,
    MaterialPageRoute<bool>(
      builder: (_) => Portraits(s, ordered.map((v) => best(v)!).toList(),
          index < 0 ? 0 : index, edit, group, profile: true, onEditIndex: onEditIndex),
    ),
  );
}

class Portraits extends StatefulWidget {
  final Session s;
  final List<Json> files;
  final int start;
  final bool edit, profile;
  final ValueChanged<int>? onEditIndex;
  final int? group;
  final ValueChanged<int>? onForward;
  const Portraits(
    this.s,
    this.files,
    this.start,
    this.edit,
    this.group, {
    this.onForward,
    this.profile = false,
    this.onEditIndex,
    super.key,
  });
  @override
  State<Portraits> createState() => _Portraits();
}

class _Portraits extends State<Portraits> {
  late final pages = PageController(initialPage: widget.start);
  bool zoom = false, controls = true;
  double dy = 0;
  late int current = widget.start;
  final videoZoom = TransformationController();
  @override
  void initState() {
    super.initState();
    if (widget.group != null) {
      more();
    }
  }

  Future<void> more() async {
    try {
      final ids = widget.files.map((v) => v['id']).toSet();
      final seen = <int>{};
      var cursor = 0;
      while (mounted && seen.add(cursor)) {
        final results = await widget.s.api.call('searchChatMessages', {
          'chat_id': widget.group,
          'query': '',
          'from_message_id': cursor,
          'offset': 0,
          'limit': 100,
          'filter': {'@type': 'searchMessagesFilterChatPhoto'},
        });
        if (!mounted) return;
        final before = widget.files.length;
        for (final m in results['messages']) {
          final f = best(m['content']?['photo']);
          if (f != null && ids.add(f['id'])) widget.files.add(f);
        }
        if (before != widget.files.length) setState(() {});
        cursor = results['next_from_message_id'] ?? 0;
        if (cursor == 0) break;
      }
    } catch (_) {
      /* The current photo remains accessible without history rights. */
    }
  }

  @override
  void dispose() {
    videoZoom.dispose();
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.files[current]['sourceChat'] ?? widget.group;
    if (id is! int || id >= 0) return viewer(context, false);
    final chat =
        widget.s.chats[id] ??
        <String, dynamic>{'id': id, 'has_protected_content': true};
    return ChatGuard(
      widget.s,
      chat,
      ListenableBuilder(
        listenable: widget.s,
        builder: (c, _) => viewer(
          c,
          ChatGuard.protectedOf(c) ||
              (widget.s.chats[id] ?? chat)['has_protected_content'] == true,
        ),
      ),
    );
  }

  Widget viewer(BuildContext context, bool protected) =>
      widget.profile ? content(context, protected) : StoryGuard(media:true, content(context, protected));

  Widget content(BuildContext context, bool protected) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => setState(() => controls = !controls),
            onVerticalDragStart: zoom ? null : (_) => dy = 0,
            onVerticalDragUpdate: zoom ? null : (d) => dy += d.delta.dy,
            onVerticalDragEnd: zoom
                ? null
                : (details) {
                    if (dy > 50 ||
                        dy > 15 && (details.primaryVelocity ?? 0) > 600) {
                      Navigator.pop(context);
                    }
                  },
            child: PageView.builder(
              controller: pages,
              physics: zoom ? const NeverScrollableScrollPhysics() : null,
              itemCount: widget.files.length,
              onPageChanged: (index) => setState(() {
                current = index;
                zoom = false;
              }),
              itemBuilder: (_, i) {
                void changed(bool v) {
                  if (zoom != v && i == current) setState(() => zoom = v);
                }

                final file = widget.files[i];
                if (file['chatVideo'] case final Json video) {
                  if (i != current) return const SizedBox.shrink();
                  return InteractiveViewer(
                    maxScale: 5,
                    onInteractionEnd: (d) {
                      final viewer = videoZoom.value.getMaxScaleOnAxis();
                      changed(viewer > 1.01);
                    },
                    transformationController: videoZoom,
                    child: Center(
                      child: protected && Platform.isIOS
                          ? _ProtectedClip(widget.s, video, key: ValueKey(i))
                          : Playback(
                              widget.s,
                              video['video'],
                              video['loopGif'] == true ? 'gif' : 'video',
                              details: video,
                              streamVideo: !protected && video['loopGif'] != true,
                              key: ValueKey(i),
                            ),
                    ),
                  );
                }
                final source = file['sourceChat'] ?? widget.group;
                final adjacentGroup = i != current && source is int && source < 0 &&
                    source != (widget.files[current]['sourceChat'] ?? widget.group);
                if (adjacentGroup) {
                  // A second group can be visible before onPageChanged fires.
                  return ChatGuard(
                    widget.s,
                    widget.s.chats[source] ??
                        <String, dynamic>{'id': source, 'has_protected_content': true},
                    Builder(
                      builder: (c) => _Zoom(
                        widget.s, file, changed,
                        Platform.isIOS && ChatGuard.protectedOf(c),
                      ),
                    ),
                  );
                }
                return _Zoom(
                  widget.s,
                  file,
                  changed,
                  protected && Platform.isIOS,
                );
              },
            ),
          ),
        ),
        if (controls)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Align(
                alignment: Alignment.topCenter,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Glass(
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    if (widget.profile)
                      Glass(Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Text('${current + 1}/${widget.files.length}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      )),
                    if (!protected &&
                        widget.onForward != null &&
                        widget.files[current]['chatVideo'] == null)
                      _PhotoActions(
                        widget.s,
                        widget.files[current],
                        widget.onForward!,
                        key: ValueKey(current),
                      ),
                    if (widget.edit)
                      Glass(
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () { widget.onEditIndex?.call(current); Navigator.pop(context, true); },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _PhotoActions extends StatefulWidget {
  final Session s;
  final Json file;
  final ValueChanged<int> forward;
  const _PhotoActions(this.s, this.file, this.forward, {super.key});
  @override
  State<_PhotoActions> createState() => _PhotoActionsState();
}

class _PhotoActionsState extends State<_PhotoActions> {
  Future<Json> rights() => widget.s.exportRights({
    'chat_id': widget.file['sourceChat'],
    'message_id': widget.file['sourceMessage'],
  });
  late final initial = rights();
  bool busy = false;
  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await savePhotoFile(context, widget.s, widget.file, rights);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Bild konnte nicht exportiert werden',
                'Photo export failed',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: initial,
    builder: (c, snap) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (snap.data?['can_be_saved'] == true)
          Glass(
            IconButton(
              icon: const Icon(Icons.save_alt),
              onPressed: busy ? null : save,
            ),
          ),
        if (snap.data?['can_be_forwarded'] == true)
          Glass(
            IconButton(
              icon: const Icon(Icons.forward),
              onPressed: busy
                  ? null
                  : () => widget.forward(widget.file['sourceMessage']),
            ),
          ),
      ],
    ),
  );
}

class _ProtectedClip extends StatefulWidget {
  final Session session;
  final Json video;
  const _ProtectedClip(this.session, this.video, {super.key});
  @override
  State<_ProtectedClip> createState() => _ProtectedClipState();
}

class _ProtectedClipState extends State<_ProtectedClip> {
  VideoTransfer? transfer;
  void load(){
    transfer?.dispose();
    final task=transfer=VideoTransfer(widget.session.api,widget.video['video']['id']);
    unawaited(task.start());
    setState(()=>path=task.file);
  }
  Future<String>? path;
  ValueNotifier<bool>? loop;

  @override
  void initState() {
    super.initState();
    if (widget.video['loopGif'] == true) {
      loop = ValueNotifier(true);
      path = widget.session.download(widget.video['video']);
    }
  }

  @override
  void dispose() {
    transfer?.dispose();
    loop?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = widget.video['width'] ?? 0,
        height = widget.video['height'] ?? 0;
    final thumb = widget.video['thumbnail']?['file'];
    return AspectRatio(
      aspectRatio: width > 0 && height > 0 ? width / height : 16 / 9,
      child: FutureBuilder<String>(
        future: path,
        builder: (c, result) {
          if (result.hasData) {
            return ProtectedStoryMedia(
              gallery: loop == null,
              silentGif:loop!=null,
              playing: loop,
              progress: loop == null ? null : (fraction) {
                if (mounted && fraction >= 1) {
                  loop!.value = false;
                  loop!.value = true;
                }
              },
              video: true,
              path: result.data,
              onReady: () {},
            );
          }
          if (result.connectionState == ConnectionState.waiting) {
            if(transfer!=null)return VideoProgress(transfer!);
            return const Center(child: CircularProgressIndicator());
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              if (thumb is Json) _ProtectedThumbnail(widget.session, thumb),
              if (widget.video['duration'] case final int seconds)
                Positioned(
                  right: 10,
                  bottom: 8,
                  child: ColoredBox(
                    color: Colors.black54,
                    child: Text(
                      stamp(Duration(seconds: seconds)),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              Center(
                child: IconButton.filled(
                  icon: Icon(
                    result.hasError ? Icons.refresh : Icons.play_circle_fill,
                    size: 38,
                  ),
                  onPressed: loop==null?load:() => setState(
                    () => path = widget.session.download(widget.video['video']),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProtectedThumbnail extends StatefulWidget {
  final Session session;
  final Json file;
  const _ProtectedThumbnail(this.session, this.file);
  @override
  State<_ProtectedThumbnail> createState() => _ProtectedThumbnailState();
}

class _ProtectedThumbnailState extends State<_ProtectedThumbnail> {
  late final path = widget.session.download(widget.file);
  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: path,
    builder: (c, result) => result.hasData
        ? ProtectedStoryMedia(
            gallery: true,
            video: false,
            path: result.data,
            onReady: () {},
          )
        : const SizedBox.shrink(),
  );
}

class _Zoom extends StatefulWidget {
  final Session s;
  final Json file;
  final ValueChanged<bool> changed;
  final bool protected;
  const _Zoom(this.s, this.file, this.changed, this.protected);
  @override
  State<_Zoom> createState() => _ZoomState();
}

class _ZoomState extends State<_Zoom> {
  final transform = TransformationController();
  Offset tap = Offset.zero;
  late Future<String> path = widget.s.download(widget.file);
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  void notify() {
    setState(() {});
    widget.changed(transform.value.getMaxScaleOnAxis() > 1.01);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (d) => tap = d.localPosition,
    onDoubleTap: () {
      transform.value = transform.value.getMaxScaleOnAxis() > 1
          ? Matrix4.identity()
          : (Matrix4.identity()
              ..translateByDouble(-tap.dx * 1.5, -tap.dy * 1.5, 0, 1)
              ..scaleByDouble(2.5, 2.5, 1, 1));
      notify();
    },
    child: InteractiveViewer(
      transformationController: transform,
      panEnabled: transform.value.getMaxScaleOnAxis() > 1.01,
      maxScale: 6,
      onInteractionEnd: (_) => notify(),
      child: FutureBuilder<String>(
        future: path,
        builder: (c, v) {
          if (v.hasError) {
            return Center(
              child: IconButton(
                color: Colors.white,
                icon: const Icon(Icons.refresh),
                onPressed: () =>
                    setState(() => path = widget.s.download(widget.file)),
              ),
            );
          }
          if (!v.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (widget.protected) {
            return ProtectedStoryMedia(
              gallery: true,
              path: v.data,
              video: false,
              onReady: () {},
            );
          }
          return Image.file(
            File(v.data!),
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) =>
                const Icon(Icons.broken_image, color: Colors.white),
          );
        },
      ),
    ),
  );
}

// Only a sender-visible TDLib photo can enter this route. Never issue
// openMessageContent, persist a copy, or fall back to the original upload.
class SenderPhoto extends StatelessWidget {
  final Session s;
  final Json message;
  const SenderPhoto(this.s, this.message, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _PrivatePhoto(s, message)),
    ),
    child: timedLabel(context, s, message),
  );
}

class _PrivatePhoto extends StatefulWidget {
  final Session s;
  final Json message;
  const _PrivatePhoto(this.s, this.message);
  @override
  State<_PrivatePhoto> createState() => _PrivateState();
}

class _PrivateState extends State<_PrivatePhoto> with WidgetsBindingObserver {
  StreamSubscription<Json>? events;
  MemoryImage? photo;
  bool failed = false, hidden = false;
  double dy = 0;
  int get id => widget.message['id'];
  int get chat => widget.message['chat_id'];
  Future<Json?> available() async {
    final m = await widget.s.api
        .call('getMessage', {'chat_id': chat, 'message_id': id})
        .timeout(const Duration(seconds: 8));
    if (m['is_outgoing'] != true ||
        m['content']?['@type'] != 'messagePhoto' ||
        m['content']?['is_secret'] != true ||
        (m['self_destruct_in'] ?? 0) > 0) {
      return null;
    }
    return best(m['content']['photo']);
  }

  void close() {
    if (!mounted || hidden) return;
    hidden = true;
    photo?.evict();
    setState(() => photo = null);
    final r = ModalRoute.of(context);
    if (r != null && r.isActive) Navigator.of(context).removeRoute(r);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) close();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    events = widget.s.updates.listen((e) {
      if (e['chat_id'] != chat) return;
      if (e['@type'] == 'updateDeleteMessages' &&
              (e['message_ids'] as List).contains(id) ||
          e['message_id'] == id &&
              const {
                'updateMessageContent',
                'updateMessageContentOpened',
              }.contains(e['@type'])) {
        close();
      }
    });
    load();
  }

  Future<void> load() async {
    try {
      final f = await available();
      if (f == null || !mounted) throw StateError('unavailable');
      final path = await widget.s
          .download(f)
          .timeout(const Duration(seconds: 18));
      final data = await File(path).readAsBytes();
      if (!mounted || hidden || (await available())?['id'] != f['id']) {
        throw StateError('expired');
      }
      if (mounted && !hidden) setState(() => photo = MemoryImage(data));
    } catch (_) {
      if (mounted && !hidden) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    events?.cancel();
    photo?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StoryGuard(media:true, privateViewer(context));
  Widget privateViewer(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: GestureDetector(
      onVerticalDragStart: (_) => dy = 0,
      onVerticalDragUpdate: (d) => dy += d.delta.dy,
      onVerticalDragEnd: (_) {
        if (dy > 50) close();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photo != null)
            InteractiveViewer(
              panEnabled: false,
              child: Platform.isIOS && widget.s.contentProtected(chat)
                  ? ProtectedStoryMedia(
                      gallery: true,
                      bytes: photo!.bytes,
                      video: false,
                      onReady: () {},
                    )
                  : Image(image: photo!, fit: BoxFit.contain),
            )
          else
            Center(
              child: failed
                  ? Text(
                      tr(
                        context,
                        'Telegram stellt dieses Bild nicht mehr bereit.',
                        'This photo is no longer available from Telegram.',
                      ),
                      style: const TextStyle(color: Colors.white),
                    )
                  : const CircularProgressIndicator(),
            ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Glass(
                IconButton(icon: const Icon(Icons.close), onPressed: close),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> savePhotoFile(
  BuildContext c,
  Session s,
  Json file,
  Future<Json> Function() rights,
) async {
  final permissions = await rights();
  if (permissions['can_be_saved'] != true || !c.mounted) return;
  final choice = await showDialog<String>(
    context: c,
    builder: (ctx) => GlassAlert(
      title: const Text('Bild speichern'),
      actions: [
        if (permissions['can_be_forwarded'] == true &&
            file['sourceChat'] != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'space'),
            child: const Text('In mancSpace speichern'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'gallery'),
          child: const Text('In der Galerie speichern'),
        ),
      ],
    ),
  );
  if (choice == 'space') {
    if ((await rights())['can_be_forwarded'] != true) {
      throw StateError('Kopierschutz');
    }
    final id = s.me!['id'];
    await s.api.call('createPrivateChat', {'user_id': id, 'force': false});
    await s.api.forward(file['sourceChat'], id, [
      file['sourceMessage'],
    ], copy: false);
  } else if (choice == 'gallery') {
    await writeGallery(s, file, rights);
  }
}

Future<void> writeGallery(
  Session s,
  Json file,
  Future<Json> Function() rights,
) async {
  final account = s.me?['id'];
  final path = await s.download(file);
  if ((await rights())['can_be_saved'] != true ||
      account == null ||
      s.me?['id'] != account) {
    throw StateError('Kopierschutz');
  }
  await const MethodChannel('com.mancagram.app/document')
      .invokeMethod('gallery', {'path': path, 'name': 'photo.jpg'});
}

Future<void> saveGallery(Session s, Json m) async {
  final file = best(m['content']['photo']);
  if (file == null) throw StateError('Bild nicht verfügbar');
  await writeGallery(
    s,
    file,
    () => s.exportRights({'chat_id': m['chat_id'], 'message_id': m['id']}),
  );
}
