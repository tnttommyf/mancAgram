import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'appearance.dart';
import 'glass.dart';
import 'finish.dart';
import 'images.dart' show DropDownTimer;

const photosBridge = MethodChannel('com.mancagram.app/photos');

class AssetPathEntity {
  final String id, name;
  AssetPathEntity(this.id, this.name);
  Future<List<AssetEntity>> getAssetListPaged({
    required int page,
    required int size,
  }) async => [
    for (final entry in (await photosBridge.invokeListMethod('page', {
      'id': id,
      'offset': page * size,
      'limit': size,
    }))!)
      AssetEntity(entry['id'], entry['size']),
  ];
}

class AssetEntity {
  final String id;
  final int? bytes;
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
});

class PhotoGrid extends StatefulWidget {
  final bool timer;
  const PhotoGrid(this.timer, {super.key});
  @override
  State<PhotoGrid> createState() => _PhotoGrid();
}

class _PhotoGrid extends State<PhotoGrid> {
  final selected = <String, AssetEntity>{};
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
    load();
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
          for (final entry in (await photosBridge.invokeListMethod('albums'))!)
            AssetPathEntity(entry['id'], entry['name']),
        ];
        if (albums.isEmpty) {
          more = false;
          return;
        }
        folder = albums.first;
      }
      final result = await folder!.getAssetListPaged(page: page, size: 60);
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
    appBar: AppBar(
      title: Text(t('Fotos', 'Photos')),
      actions: [
        if (folder != null)
          SizedBox(
            width: 170,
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
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          if (busy || sending) const LinearProgressIndicator(),
          if (denied)
            Wrap(
              children: [
                TextButton(
                  onPressed: () => photosBridge.invokeMethod('settings'),
                  child: Text(t('Fotozugriff erlauben', 'Allow photo access')),
                ),
                TextButton(
                  onPressed: load,
                  child: Text(t('Erneut laden', 'Reload')),
                ),
              ],
            ),
          if (error)
            TextButton(onPressed: load, child: Text(t('Wiederholen', 'Retry'))),
          if (!more && photos.isEmpty) Text(t('Keine Fotos', 'No photos')),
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
                            if (selected.length != 1) ttl = 0;
                          }),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: PhotoTile(photo, key: ValueKey(photo.id)),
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
            Padding(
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
                                        borderRadius: BorderRadius.circular(10),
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
                                selected.length == 1)
                              DropDownTimer(
                                ttl,
                                (v) => setState(() {
                                  ttl = v;
                                  if (v != 0) spoiler = false;
                                }),
                              ),
                            if (selected.length > 1 && selected.length <= 10)
                              FilterChip(
                                label: const Text('Album'),
                                selected: album,
                                onSelected: (v) => setState(() => album = v),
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
                          FilledButton.icon(
                            onPressed: sending ? null : submit,
                            icon: const Icon(Icons.send),
                            label: Text(
                              '${t("Senden", "Send")} · ${selected.length}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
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
