import 'glass_sheet.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'appearance.dart';
import 'glass.dart';
import 'finish.dart';
import 'emoji_library.dart';
import 'preferences.dart';
import 'images.dart' show DropDownTimer;

const photosBridge = MethodChannel('com.mancagram.app/photos');

class AssetPathEntity {
  final String id, name;
  AssetPathEntity(this.id, this.name);
  Future<List<AssetEntity>> getAssetListPaged({
    required int page,
    required int size,
    required bool images,
    required bool videos,
  }) async => [
    for (final entry in (await photosBridge.invokeListMethod('page', {
      'id': id,
      'offset': page * size,
      'limit': size,
      'images': images,
      'videos': videos,
    }))!)
      AssetEntity(entry['id'], entry['size']),
  ];
}

class AssetEntity {
  final String id;
  final int? bytes;
  bool get video => id.startsWith('video:');
  AssetEntity(this.id, this.bytes);
  late final Future<int> fileSize = bytes != null
      ? Future.value(bytes!)
      : photosBridge.invokeMethod<int>('size', id).then((v) => v ?? 0);
}

typedef Photos = ({
  List<String> files,
  bool original,
  bool album,
  bool spoiler,
  int ttl,
  String caption,
});

Future<Object?> attachmentSheet(
  BuildContext c, {
  required bool photos,
  required bool videos,
  required bool documents,
  required bool polls,
  required bool timer,
}) {
  final drag = DraggableScrollableController();
  return showModalBottomSheet<Object>(
    context: c,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    enableDrag: false,
    builder: (ctx) {
      final inset = MediaQuery.viewInsetsOf(ctx).bottom;
      final typing = inset > 0;
      // Reserve the keyboard once, outside both gallery scaffolds.
      return Padding(
        padding: EdgeInsets.only(bottom: inset),
        child: MediaQuery.removeViewInsets(
          context: ctx,
          removeBottom: true,
          child: DraggableScrollableSheet(
            controller: drag,
            expand: false,
            initialChildSize: typing ? .97 : .56,
            minChildSize: typing ? .97 : .24,
            maxChildSize: .97,
            builder: (sheet, controller) => ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: ColoredBox(
                color: Theme.of(sheet).colorScheme.surface
                    .withValues(alpha: .82),
                child: Glass(
                  Scaffold(
                    backgroundColor: Colors.transparent,
                    body: Column(
                      children: [
                        Offstage(
                          offstage: typing,
                          child: GestureDetector(
                            key: const ValueKey("gallery-handle"),
                            behavior: HitTestBehavior.opaque,
                            onVerticalDragUpdate: (d) {
                              if (!drag.isAttached) return;
                              final state = drag;
                              state.jumpTo(
                                (state.size -
                                        d.delta.dy /
                                            MediaQuery.sizeOf(sheet).height)
                                    .clamp(.24, .97),
                              );
                            },
                            child: Center(
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                width: 42,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Theme.of(sheet).colorScheme.onSurface
                                      .withValues(alpha: .5),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: PhotoGrid(
                            typing: typing,
                            timer,
                            controller: controller,
                            images: photos,
                            videos: videos,
                          ),
                        ),
                        if (!typing)
                          SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(5, 2, 5, 5),
                              child: Glass(
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (final row in [
                                        if (photos || videos)
                                          (
                                            'gallery',
                                            Icons.photo_library_outlined,
                                            tr(ctx, 'Galerie', 'Gallery'),
                                          ),
                                        if (documents)
                                          (
                                            'file',
                                            Icons.insert_drive_file_outlined,
                                            tr(ctx, 'Dateien', 'Files'),
                                          ),
                                        if (polls)
                                          (
                                            'poll',
                                            Icons.poll_outlined,
                                            tr(ctx, 'Umfrage', 'Poll'),
                                          ),
                                        (
                                          'spotify',
                                          Icons.music_note,
                                          'Spotify',
                                        ),
                                      ])
                                        TextButton(
                                          onPressed: () => row.$1 == 'gallery'
                                              ? (controller.hasClients
                                                    ? controller.jumpTo(0)
                                                    : null)
                                              : Navigator.pop(ctx, row.$1),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              MetalIcon(row.$2, size: 19),
                                              Text(
                                                row.$3,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class PhotoGrid extends StatefulWidget {
  final bool timer;
  final bool typing;
  final ScrollController? controller;
  final bool images, videos;
  const PhotoGrid(
    this.timer, {
    this.typing = false,
    super.key,
    this.controller,
    this.images = true,
    this.videos = false,
  });
  @override
  State<PhotoGrid> createState() => _PhotoGrid();
}

class _PhotoGrid extends State<PhotoGrid> {
  final selected = <String, AssetEntity>{};
  final caption = TextEditingController();
  @override
  void dispose() {
    caption.dispose();
    super.dispose();
  }

  Future<void> addEmoji() async {
    final e = await glassSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: EmojiLibrary(
          Preferences((_) async {}, {}),
          (e) => Navigator.pop(ctx, e),
        ),
      ),
    );
    if (!mounted || e == null) return;
    final r = caption.selection;
    final start = r.isValid ? r.start : caption.text.length;
    caption.value = TextEditingValue(
      text: caption.text.replaceRange(start, r.isValid ? r.end : start, e),
      selection: TextSelection.collapsed(offset: start + e.length),
    );
  }

  final photos = <AssetEntity>[];
  List<AssetPathEntity> albums = [];
  int page = 0, ttl = 0;
  AssetPathEntity? folder;
  bool busy = false,
      more = true,
      denied = false,
      error = false,
      album = true,
      original = false,
      spoiler = false,
      sending = false;
  @override
  void initState() {
    super.initState();
    if (widget.images || widget.videos) load();
  }

  String t(String de, String en) => tr(context, de, en);
  Future<void> load() async {
    if (busy || !more) return;
    setState(() {
      busy = true;
      error = denied = false;
    });
    try {
      if (folder == null) {
        if (await photosBridge.invokeMethod<bool>('access') != true) {
          denied = true;
          return;
        }
        albums = [
          for (final entry in (await photosBridge.invokeListMethod('albums', {
            'images': widget.images,
            'videos': widget.videos,
          }))!)
            AssetPathEntity(entry['id'], entry['name']),
        ];
        if (albums.isEmpty) {
          more = false;
          return;
        }
        folder = albums.first;
      }
      final result = await folder!.getAssetListPaged(
        page: page,
        size: 60,
        images: widget.images,
        videos: widget.videos,
      );
      page++;
      photos.addAll(result);
      more = result.length == 60;
    } catch (_) {
      error = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (sending || selected.isEmpty) return;
    setState(() => sending = true);
    try {
      final files = selected.keys.toList();
      if (mounted) {
        Navigator.pop<Photos>(context, (
          files: files,
          original: original,
          album: album && files.length > 1 && files.length <= 10,
          spoiler: spoiler,
          caption: caption.text,
          ttl: files.length == 1 ? ttl : 0,
        ));
      }
    } catch (_) {
      if (mounted) {
        setState(() => sending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('Bild nicht verfügbar', 'Photo unavailable')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    primary: false,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 44,

      title: folder == null ? Text(t('Galerie', 'Gallery')) : null,
      actions: [
        if (folder != null)
          SizedBox(
            width: MediaQuery.sizeOf(context).width * .55,
            child: DropdownButton<AssetPathEntity>(
              isExpanded: true,
              value: folder,
              items: [
                for (final f in albums)
                  DropdownMenuItem(
                    value: f,
                    child: Text(f.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: busy || sending
                  ? null
                  : (f) {
                      if (f == folder) return;
                      folder = f;
                      photos.clear();
                      page = 0;
                      more = true;
                      load();
                    },
            ),
          ),
        IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          if (busy || sending) const LinearProgressIndicator(),
          if (denied)
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  children: [
                    TextButton(
                      onPressed: () => photosBridge.invokeMethod('settings'),
                      child: Text(
                        t('Fotozugriff erlauben', 'Allow photo access'),
                      ),
                    ),
                    TextButton(
                      onPressed: load,
                      child: Text(t('Erneut laden', 'Reload')),
                    ),
                  ],
                ),
              ),
            ),
          if (error)
            TextButton(onPressed: load, child: Text(t('Wiederholen', 'Retry'))),
          if (!more && photos.isEmpty) Text(t('Keine Medien', 'No media')),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 400 && !busy && !error && more) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) load();
                  });
                }
                return false;
              },
              child: GridView.builder(
                controller: widget.controller,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                key: ValueKey(folder?.id),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 3,
                  mainAxisSpacing: 3,
                ),
                itemCount: photos.length,
                itemBuilder: (_, i) {
                  final photo = photos[i],
                      checked = selected.containsKey(photo.id);
                  return GestureDetector(
                    onTap: sending
                        ? null
                        : () => setState(() {
                            if (checked) {
                              selected.remove(photo.id);
                            } else {
                              selected[photo.id] = photo;
                            }
                            if (selected.values.any((e) => e.video)) {
                              original = false;
                              ttl = 0;
                            }
                            if (selected.length != 1) ttl = 0;
                          }),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: PhotoTile(photo, key: ValueKey(photo.id)),
                        ),
                        if (photo.video)
                          const Positioned(
                            left: 5,
                            bottom: 5,
                            child: Icon(
                              Icons.play_circle_fill,
                              color: Colors.white,
                            ),
                          ),
                        if (checked)
                          ColoredBox(
                            color: Theme.of(context).colorScheme.primary
                                .withValues(alpha: .21),
                          ),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Glass(
                            Padding(
                              padding: const EdgeInsets.all(4),
                              child: checked
                                  ? const MetalIcon(
                                      Icons.check_rounded,
                                      size: 22,
                                    )
                                  : const SizedBox.square(dimension: 22),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (selected.isNotEmpty)
            Flexible(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
                  child: Glass(
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 9, 10, 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 52,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final f in selected.values)
                                  GestureDetector(
                                    onTap: sending
                                        ? null
                                        : () => setState(() {
                                            selected.remove(f.id);
                                          }),
                                    child: SizedBox.square(
                                      dimension: 52,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            child: PhotoTile(
                                              f,
                                              key: ValueKey(f.id),
                                            ),
                                          ),
                                          const Align(
                                            alignment: Alignment.topRight,
                                            child: Icon(
                                              Icons.cancel,
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              spacing: 6,
                              children: [
                                if (!selected.values.any((e) => e.video))
                                  FilterChip(
                                    label: Text(
                                      t('Originalqualität', 'Original quality'),
                                    ),
                                    selected: original,
                                    onSelected: (v) => setState(() {
                                      original = v;
                                      if (v) {
                                        ttl = 0;
                                        spoiler = false;
                                      }
                                    }),
                                  ),
                                if (!original)
                                  FilterChip(
                                    label: const Text('Spoiler'),
                                    selected: spoiler,
                                    onSelected: (v) => setState(() {
                                      spoiler = v;
                                      if (v) ttl = 0;
                                    }),
                                  ),
                                if (!original &&
                                    widget.timer &&
                                    !selected.values.any((e) => e.video) &&
                                    selected.length == 1)
                                  DropDownTimer(
                                    ttl,
                                    (v) => setState(() {
                                      ttl = v;
                                      if (v != 0) spoiler = false;
                                    }),
                                  ),
                                if (selected.length > 1 &&
                                    selected.length <= 10)
                                  FilterChip(
                                    label: const Text('Album'),
                                    selected: album,
                                    onSelected: (v) =>
                                        setState(() => album = v),
                                  ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: FutureBuilder<List<int>>(
                                  future: Future.wait(
                                    selected.values.map((e) => e.fileSize),
                                  ),
                                  builder: (_, v) => Text(
                                    v.hasData
                                        ? ' ${(v.data!.fold<int>(0, (n, b) => n + b) / 1048576).toStringAsFixed(2)} MB'
                                        : '',
                                  ),
                                ),
                              ),
                              Text(
                                '${t("Senden", "Send")} · ${selected.length}',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
    bottomNavigationBar: selected.isEmpty
        ? null
        : SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  Expanded(
                    child: Glass(
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: widget.typing ? 76 : 90,
                        ),
                        child: TextField(
                          controller: caption,
                          minLines: 1,
                          maxLines: 3,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: t(
                              'Bildbeschreibung hinzufügen …',
                              'Add a caption …',
                            ),
                            prefixIcon: IconButton(
                              onPressed: addEmoji,
                              icon: const Icon(Icons.emoji_emotions_outlined),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Glass(
                    IconButton(
                      key: const ValueKey('gallery-send'),
                      onPressed: sending ? null : submit,
                      tooltip: '${t("Senden", "Send")} · ${selected.length}',
                      icon: const MetalIcon(Icons.send, size: 24),
                    ),
                    radius: 26,
                  ),
                ],
              ),
            ),
          ),
  );
}

class PhotoTile extends StatefulWidget {
  final AssetEntity asset;
  const PhotoTile(this.asset, {super.key});
  @override
  State<PhotoTile> createState() => _Tile();
}

class _Tile extends State<PhotoTile> {
  late final data = photosBridge.invokeMethod<Uint8List>(
    'thumb',
    widget.asset.id,
  );
  @override
  Widget build(BuildContext c) => FutureBuilder(
    future: data,
    builder: (_, v) => v.data != null
        ? Image.memory(v.data!, fit: BoxFit.cover)
        : v.connectionState == ConnectionState.done
        ? const Icon(Icons.broken_image)
        : const SizedBox.shrink(),
  );
}
