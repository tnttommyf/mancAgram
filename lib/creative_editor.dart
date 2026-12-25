import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_selector/file_selector.dart' show openFile, XTypeGroup;
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'glass.dart';
import 'glass_sheet.dart';
import 'main.dart' show ask;
import 'popover.dart';
import 'creative_codec.dart';
import 'telegram.dart';
import 'session.dart';

typedef Layer35 = ({String label, double x, double y, double size});
typedef Edit35 = ({
  double scale,
  double x,
  double y,
  int turns,
  bool cut,
  bool outline,
  List<Layer35> labels,
});
typedef Creation = ({
  String path,
  int seconds,
  String action,
  Json? pack,
  String? title,
});
Future<Creation?> createMedia35(BuildContext c, Session s, bool gif) async {
  String? path;
  if (gif) {
    final choice = await popover(c, [
      ('back', Icons.arrow_back, 'Zurück'),
      ('video', Icons.video_library, 'Video auswählen'),
      ('gif', Icons.gif, 'GIF-Datei auswählen'),
    ]);
    if (choice == null || choice == 'back') return null;
    path = choice == 'video'
        ? (await ImagePicker().pickVideo(source: ImageSource.gallery))?.path
        : (await openFile(
            acceptedTypeGroups: [
              const XTypeGroup(
                label: 'GIF',
                extensions: ['gif'],
                uniformTypeIdentifiers: ['com.compuserve.gif'],
                mimeTypes: ['image/gif'],
              ),
            ],
          ))?.path;
  } else {
    path = (await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2048,
      maxHeight: 2048,
    ))?.path;
  }
  if (path == null || !c.mounted) return null;
  final input = File(path);
  return Navigator.push<Creation>(
    c,
    MaterialPageRoute(builder: (_) => CreativeEditor(s, input, gif)),
  );
}

Future<Uint8List> pictureBytes(int size, void Function(Canvas) draw) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(size / 512);
  draw(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
        .asUint8List();
  } finally {
    image.dispose();
  }
}

class CreativeEditor extends StatefulWidget {
  final Session session;
  final File input;
  final bool gif;
  const CreativeEditor(this.session, this.input, this.gif, {super.key});
  @override
  State<CreativeEditor> createState() => _CreativeEditorState();
}

class _CreativeEditorState extends State<CreativeEditor> {
  bool get gif => widget.gif;
  VideoPlayerController? player;
  int duration = 0, start = 0, length = 30, active = -1;
  final frames = <ui.Image>[];
  final times = <int>[];
  Timer? timer;
  int frame = 0;
  ui.Image? photo;
  Uint8List? original;
  bool ready = false, working = false, seeking = false;
  String? error;
  Edit35 edit = (
    scale: 1.0,
    x: .5,
    y: .5,
    turns: 0,
    cut: false,
    outline: false,
    labels: [],
  );
  final history = <Edit35>[];
  void change({
    double? scale,
    double? x,
    double? y,
    int? turns,
    bool? cut,
    bool? outline,
    List<Layer35>? labels,
    bool record = true,
  }) {
    if (record) history.add(edit);
    setState(
      () => edit = (
        scale: scale ?? edit.scale,
        x: x ?? edit.x,
        y: y ?? edit.y,
        turns: turns ?? edit.turns,
        cut: cut ?? edit.cut,
        outline: outline ?? edit.outline,
        labels: labels ?? edit.labels,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    init();
  }

  @override
  void dispose() {
    timer?.cancel();
    player?.dispose();
    photo?.dispose();
    for (final f in frames) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> init() async {
    try {
      if (!gif) {
        final codec = await ui.instantiateImageCodec(
          await widget.input.readAsBytes(),
        );
        final image = (await codec.getNextFrame()).image;
        codec.dispose();
        original = await pictureBytes(512, (c) {
          final src = Size(image.width.toDouble(), image.height.toDouble());
          final dest = applyBoxFit(
            BoxFit.contain,
            src,
            const Size.square(496),
          ).destination;
          c.drawImageRect(
            image,
            Offset.zero & src,
            Alignment.center.inscribe(
              dest,
              const Rect.fromLTWH(0, 0, 512, 512),
            ),
            Paint()..filterQuality = FilterQuality.high,
          );
        });
        image.dispose();
        await refreshPhoto();
      } else if (widget.input.path.toLowerCase().endsWith('.gif')) {
        if (await widget.input.length() > 32 * 1024 * 1024) {
          throw FormatException();
        }
        final bytes = await widget.input.readAsBytes();
        final w = bytes[6] + 256 * bytes[7], h = bytes[8] + 256 * bytes[9];
        if (w * h > 12000000) throw FormatException();
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: w >= h ? 320 : null,
          targetHeight: h > w ? 320 : null,
          allowUpscaling: false,
        );
        try {
          if (codec.frameCount < 2 || codec.frameCount > 240) {
            throw FormatException();
          }
          for (var i = 0; i < codec.frameCount; i++) {
            final item = await codec.getNextFrame();
            if (!mounted) {
              item.image.dispose();
              return;
            }
            frames.add(item.image);
            duration += math.max(20, item.duration.inMilliseconds);
            times.add(duration);
          }
        } finally {
          codec.dispose();
        }
        if (duration < 1000) duration = 1000;
      } else {
        final p = player = VideoPlayerController.file(widget.input);
        await p.initialize();
        if (!mounted) return;
        duration = p.value.duration.inMilliseconds;
        if (duration < 1000) throw FormatException();
        await p.setVolume(0);
        await p.setLooping(true);
        p.addListener(loop);
        await p.play();
      }
      if (gif) {
        length = math.min(30, duration ~/ 100);
        if (frames.isNotEmpty) {
          int tick = 0;
          timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
            final next = indexAt(start + 100 * (tick++ % length));
            if (frame != next) setState(() => frame = next);
          });
        }
      }
      if (mounted) setState(() => ready = true);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = gif
              ? 'Video ab einer Sekunde oder animiertes GIF mit bis zu 240 Bildern auswählen.'
              : 'Das Bild konnte nicht geöffnet werden.',
        );
      }
    }
  }

  int indexAt(int time) => times.indexWhere((v) => v > time % times.last);
  void loop() {
    final p = player;
    if (!mounted || p == null || seeking || working) return;
    final now = p.value.position.inMilliseconds;
    if (now < start || now >= start + length * 100) {
      seeking = true;
      p
          .seekTo(Duration(milliseconds: start))
          .whenComplete(() => seeking = false);
    }
  }

  Future<void> refreshPhoto() async {
    final bytes = await compute(stickerBase, (
      original!,
      edit.cut,
      edit.outline,
    ));
    final codec = await ui.instantiateImageCodec(bytes);
    final next = (await codec.getNextFrame()).image;
    codec.dispose();
    if (!mounted) {
      next.dispose();
      return;
    }
    photo?.dispose();
    setState(() => photo = next);
  }

  Future<void> effect(VoidCallback update) async {
    setState(() => working = true);
    try {
      update();
      await refreshPhoto();
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  void drawLabels(Canvas c) {
    for (final a in edit.labels) {
      final p = TextPainter(
        text: TextSpan(
          text: a.label,
          style: TextStyle(
            color: Colors.white,
            fontSize: a.size,
            fontWeight: FontWeight.bold,
            shadows: const [
              Shadow(color: Colors.black, blurRadius: 4, offset: Offset(1, 1)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: 510);
      p.paint(c, Offset((512 - p.width) * a.x, (512 - p.height) * a.y));
      p.dispose();
    }
  }

  Future<Uint8List> render() async {
    if (!gif) {
      final png = await pictureBytes(512, (c) {
        c.save();
        c.translate(256, 256);
        c.rotate(edit.turns * math.pi / 2);
        c.scale(edit.scale);
        c.translate(-256, -256);
        final shift = 512 * (1 - 1 / edit.scale);
        c.drawImage(
          photo!,
          Offset((.5 - edit.x) * shift, (.5 - edit.y) * shift),
          Paint()..filterQuality = FilterQuality.high,
        );
        c.restore();
        drawLabels(c);
      });
      return compute(stickerWebp, png);
    }
    final tmp = await (await getTemporaryDirectory()).createTemp('mg-clip-');
    try {
      if (frames.isNotEmpty) {
        for (var i = 0; i < length; i++) {
          final f = frames[indexAt(start + i * 100)];
          final bytes = await f.toByteData(format: ui.ImageByteFormat.png);
          await File('${tmp.path}/$i.jpg')
              .writeAsBytes(bytes!.buffer.asUint8List());
        }
      } else {
        await const MethodChannel('com.mancagram.app/clip35')
            .invokeMethod('extract', {
              'path': widget.input.path,
              'directory': tmp.path,
              'frames': length,
              'start': start,
            });
      }
      return await compute(encodeClip, (
        directory: tmp.path,
        frames: length,
        zoom: edit.scale,
        x: edit.x,
        y: edit.y,
        overlay: await pictureBytes(320, drawLabels),
      ));
    } finally {
      await tmp.delete(recursive: true);
    }
  }

  Future<Json?> choosePack() async {
    final sets = <Json>[];
    String cursor = '0';
    final seen = <String>{};
    while (seen.add(cursor)) {
      final data = await widget.session.api.call('getOwnedStickerSets', {
        'offset_sticker_set_id': cursor,
        'limit': 50,
      });
      final rows = List<Json>.from(data['sets']);
      if (rows.isEmpty) break;
      sets.addAll(
        rows.where(
          (r) =>
              r['is_owned'] == true &&
              r['sticker_type']?['@type'] == 'stickerTypeRegular',
        ),
      );
      cursor = rows.last['id'].toString();
      if (rows.length < 50) break;
    }
    if (!mounted) return null;
    return glassSheet<Json>(
      context: context,
      builder: (c) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(
            leading: BackButton(),
            title: Text('Eigene Stickerpakete'),
          ),
          if (sets.isEmpty)
            const ListTile(
              title: Text('Keine eigenen Stickerpakete vorhanden.'),
            ),
          for (final p in sets)
            sheetOption(
              ListTile(
                title: Text(p['title']),
                onTap: () => Navigator.pop(c, p),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> finish() async {
    final action = await popover(context, [
      ('back', Icons.arrow_back, 'Zurück'),
      ('send', Icons.send, 'Direkt senden'),
      ('star', Icons.star_outline, 'Zu Favoriten'),
      if (!gif) ...[
        ('pack', Icons.inventory_2_outlined, 'Eigenes Paket'),
        ('new', Icons.add, 'Neues Paket'),
      ],
    ]);
    if (!mounted || action == null || action == 'back') return;
    setState(() {
      working = true;
      error = null;
    });
    try {
      Json? pack;
      String? title;
      if (action == 'pack') {
        pack = await choosePack();
        if (pack == null) return;
      }
      if (action == 'new' && mounted) {
        title = (await ask(context, 'Name des Stickerpakets'))?.trim();
        if (title == null || title.isEmpty) return;
        if (title.runes.length > 64) throw FormatException();
      }
      final bytes = await render();
      final keep = action == 'star' || (gif && action == 'send');
      final root = keep
          ? await getApplicationSupportDirectory()
          : await getTemporaryDirectory();
      final file = File(
        '${root.path}/creative-${widget.session.me!['id']}-${DateTime.now().microsecondsSinceEpoch}.${gif ? 'gif' : 'webp'}',
      );
      await file.writeAsBytes(bytes, flush: true);
      if (mounted) {
        Navigator.pop<Creation>(context, (
          path: file.path,
          seconds: gif ? (length / 10).ceil() : 0,
          action: action,
          pack: pack,
          title: title,
        ));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Erstellen fehlgeschlagen. Bitte Datei, Paketname und Speicher prüfen.',
        );
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Widget preview() => LayoutBuilder(
    builder: (c, b) {
      final side = b.maxWidth;
      final media = player != null
          ? SizedBox.fromSize(
              size: player!.value.size,
              child: VideoPlayer(player!),
            )
          : RawImage(
              image: gif ? frames[frame] : photo,
              filterQuality: FilterQuality.high,
            );
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RotatedBox(
              quarterTurns: edit.turns,
              child: Transform.scale(
                scale: edit.scale,
                alignment: Alignment(edit.x * 2 - 1, edit.y * 2 - 1),
                child: FittedBox(
                  fit: BoxFit.cover,
                  alignment: Alignment(edit.x * 2 - 1, edit.y * 2 - 1),
                  child: media,
                ),
              ),
            ),
            CustomPaint(
              painter: _Labels35((canvas) {
                canvas.scale(side / 512);
                drawLabels(canvas);
              }),
            ),
          ],
        ),
      );
    },
  );
  Widget slider(
    String name,
    double value,
    ValueChanged<double> onChange, {
    double min = 0,
    double max = 1,
  }) => Row(
    children: [
      SizedBox(width: 96, child: Text(name)),
      Expanded(
        child: Slider(
          min: min,
          max: max,
          value: value.clamp(min, max),
          onChangeStart: (_) => history.add(edit),
          onChanged: onChange,
        ),
      ),
    ],
  );
  void adjust({double? x, double? y, double? size}) {
    final a = edit.labels[active];
    final labels = [...edit.labels];
    labels[active] = (
      label: a.label,
      x: x ?? a.x,
      y: y ?? a.y,
      size: size ?? a.size,
    );
    change(labels: labels, record: false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const BackButton(),
      title: Text(gif ? 'GIF erstellen' : 'Sticker erstellen'),
      actions: [
        IconButton(
          tooltip: 'Rückgängig',
          icon: const Icon(Icons.undo),
          onPressed: working || history.isEmpty
              ? null
              : () {
                  void undo() {
                    setState(() {
                      edit = history.removeLast();
                      active = edit.labels.length - 1;
                    });
                  }

                  if (gif) {
                    undo();
                  } else {
                    effect(undo);
                  }
                },
        ),
      ],
    ),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            if (error != null) Text(error!),
            if (!ready && error == null) const Text('Medium wird geladen …'),
            if (ready) ...[
              Flexible(
                flex: 5,
                child: AspectRatio(aspectRatio: 1, child: preview()),
              ),
              if (working) const Text('Verarbeitung …'),
              Expanded(
                flex: 6,
                child: IgnorePointer(
                  ignoring: working,
                  child: ListView(
                    children: [
                      if (gif) ...[
                        Text(
                          'Start ${(start / 1000).toStringAsFixed(1)} s · Ende ${(start / 1000 + length / 10).toStringAsFixed(1)} s',
                        ),
                        Slider(
                          min: 0,
                          max: math.max(1, duration - length * 100).toDouble(),
                          value: start.toDouble(),
                          onChanged: duration <= length * 100
                              ? null
                              : (v) => setState(() => start = v.round()),
                        ),
                        Text('Dauer ${(length / 10).toStringAsFixed(1)} s'),
                        Slider(
                          min: 10,
                          max: math
                              .max(11, math.min(100, duration ~/ 100))
                              .toDouble(),
                          value: length.toDouble(),
                          onChanged: (v) => setState(() {
                            length = math.min(v.round(), duration ~/ 100);
                            start = math.min(start, duration - length * 100);
                          }),
                        ),
                      ],
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if (!gif) ...[
                            Glass(
                              IconButton(
                                tooltip: 'Drehen',
                                icon: const Icon(Icons.rotate_right),
                                onPressed: () =>
                                    change(turns: (edit.turns + 1) % 4),
                              ),
                            ),
                            Glass(
                              TextButton(
                                onPressed: () =>
                                    effect(() => change(cut: !edit.cut)),
                                child: Text(
                                  edit.cut
                                      ? 'Originalhintergrund'
                                      : 'Hintergrund entfernen',
                                ),
                              ),
                            ),
                            Glass(
                              TextButton(
                                onPressed: () => effect(
                                  () => change(outline: !edit.outline),
                                ),
                                child: Text(
                                  edit.outline ? 'Ohne Kontur' : 'Kontur',
                                ),
                              ),
                            ),
                          ],
                          Glass(
                            TextButton.icon(
                              onPressed: () async {
                                final text = await ask(
                                  context,
                                  'Text oder Emoji',
                                );
                                if (!mounted ||
                                    text == null ||
                                    text.trim().isEmpty) {
                                  return;
                                }
                                active = edit.labels.length;
                                change(
                                  labels: [
                                    ...edit.labels,
                                    (label: text, x: .5, y: .5, size: 56.0),
                                  ],
                                );
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Text / Emoji'),
                            ),
                          ),
                        ],
                      ),
                      slider(
                        'Zuschnitt',
                        edit.scale,
                        (v) => change(scale: v, record: false),
                        min: 1,
                        max: 4,
                      ),
                      slider(
                        'Horizontal',
                        edit.x,
                        (v) => change(x: v, record: false),
                      ),
                      slider(
                        'Vertikal',
                        edit.y,
                        (v) => change(y: v, record: false),
                      ),
                      if (active >= 0) ...[
                        Wrap(
                          children: [
                            for (var i = 0; i < edit.labels.length; i++)
                              ChoiceChip(
                                label: Text(edit.labels[i].label),
                                selected: active == i,
                                onSelected: (_) => setState(() => active = i),
                              ),
                          ],
                        ),
                        slider(
                          'Position X',
                          edit.labels[active].x,
                          (v) => adjust(x: v),
                        ),
                        slider(
                          'Position Y',
                          edit.labels[active].y,
                          (v) => adjust(y: v),
                        ),
                        slider(
                          'Größe',
                          edit.labels[active].size,
                          (v) => adjust(size: v),
                          min: 18,
                          max: 160,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Glass(
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: working ? null : finish,
                    child: const Text('Fertig'),
                  ),
                ),
                metal: true,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _Labels35 extends CustomPainter {
  final void Function(Canvas) draw;
  _Labels35(this.draw);
  @override
  void paint(Canvas canvas, Size size) => draw(canvas);
  @override
  bool shouldRepaint(_Labels35 old) => true;
}
