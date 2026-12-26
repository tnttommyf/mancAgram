import 'sticker_canvas.dart';
import 'effects.dart' show palette37;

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

typedef Layer35 = ({
  String label,
  double x,
  double y,
  double size,
  double rotation,
  Color color,
  String font,
  bool bold,
  bool italic,
  bool shadow,
  bool stroke,
});
typedef Edit35 = ({
  double scale,
  double x,
  double y,
  int turns,
  double angle,
  Rect bounds,
  List<BrushStroke> strokes,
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
    angle: 0,
    bounds: fullSticker,
    strokes: [],
    cut: false,
    outline: false,
    labels: [],
  );
  final history = <Edit35>[];
  final redo = <Edit35>[];
  ui.Image? sourcePhoto;
  Uint8List? subject;
  int tool = 0;
  double brush = 36;
  void remember() {
    redo.clear();
    history.add(edit);
    if (history.length > 100) history.removeAt(0);
  }

  StickerPose pose(Edit35 e) => StickerPose(
    Offset(e.x, e.y) * 512,
    e.scale,
    e.angle + e.turns * math.pi / 2,
    e.bounds,
  );
  void change({
    double? scale,
    double? x,
    double? y,
    int? turns,
    double? angle,
    Rect? bounds,
    List<BrushStroke>? strokes,
    bool? cut,
    bool? outline,
    List<Layer35>? labels,
    bool record = true,
  }) {
    if (record) remember();
    setState(
      () => edit = (
        scale: scale ?? edit.scale,
        x: x ?? edit.x,
        y: y ?? edit.y,
        turns: turns ?? edit.turns,
        angle: angle ?? edit.angle,
        bounds: bounds ?? edit.bounds,
        strokes: strokes ?? edit.strokes,
        cut: cut ?? edit.cut,
        outline: outline ?? edit.outline,
        labels: labels ?? edit.labels,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    focus.addListener(() {
      if (mounted) setState(() {});
    });
    init();
  }

  @override
  void dispose() {
    input.dispose();
    focus.dispose();
    timer?.cancel();
    player?.dispose();
    sourcePhoto?.dispose();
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
        original = await pictureBytes(1024, (c) {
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
        final raw = await ui.instantiateImageCodec(original!);
        final loaded = (await raw.getNextFrame()).image;
        raw.dispose();
        if (!mounted) {
          loaded.dispose();
          return;
        }
        sourcePhoto = loaded;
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
    error = null;
    if (edit.cut && subject == null) {
      try {
        subject = await const MethodChannel('com.mancagram.app/matte37')
            .invokeMethod<Uint8List>('subject', original)
            .timeout(const Duration(seconds: 35));
      } catch (_) {
        subject = null;
      }
    }
    if (edit.cut && subject == null) {
      error = 'Motiverkennung nicht verfügbar. Einfache Randfreistellung aktiv. Bitte mit dem Pinsel nacharbeiten.';
    }
    final base = edit.cut ? (subject ?? original!) : original!;
    final bytes = (edit.outline || edit.cut && subject == null)
        ? await compute(stickerBase, (
            base,
            edit.cut && subject == null,
            edit.outline,
          ))
        : base;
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
    final previous = edit;
    setState(() => working = true);
    try {
      update();
      await refreshPhoto();
    } catch (_) {
      if (mounted) {
        setState(() {
          edit = previous;
          error = 'Freistellung konnte nicht geladen werden.';
        });
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  final input = TextEditingController();
  final focus = FocusNode();
  late Edit35 initial;
  Offset origin = Offset.zero;
  int moving = -1;
  TextStyle style(Layer35 a, {bool stroke = false}) => TextStyle(
    fontFamily: a.font,
    fontSize: a.size,
    fontWeight: a.bold ? FontWeight.bold : FontWeight.normal,
    fontStyle: a.italic ? FontStyle.italic : FontStyle.normal,
    color: stroke ? null : a.color,
    foreground: stroke
        ? (Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = a.size * .08
            ..color = Colors.black)
        : null,
    shadows: a.shadow && !stroke
        ? const [
            Shadow(color: Colors.black, blurRadius: 4, offset: Offset(1, 1)),
          ]
        : null,
  );
  TextPainter painter(Layer35 a, {bool stroke = false}) => TextPainter(
    text: TextSpan(
      text: a.label,
      style: style(a, stroke: stroke),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: 510);
  void drawLabels(Canvas c) {
    for (final a in edit.labels) {
      c.save();
      c.translate(a.x * 512, a.y * 512);
      c.rotate(a.rotation);
      for (final stroke in [if (a.stroke) true, false]) {
        final p = painter(a, stroke: stroke);
        p.paint(c, Offset(-p.width / 2, -p.height / 2));
        p.dispose();
      }
      c.restore();
    }
  }

  int hit(Offset pos, double side) {
    for (var i = edit.labels.length - 1; i >= 0; i--) {
      final a = edit.labels[i], p = painter(a);
      final v = pos * (512 / side) - Offset(a.x * 512, a.y * 512);
      final x = v.dx * math.cos(a.rotation) + v.dy * math.sin(a.rotation),
          y = v.dy * math.cos(a.rotation) - v.dx * math.sin(a.rotation);
      final yes =
          x.abs() <= math.max(32, p.width / 2 + 12) &&
          y.abs() <= math.max(32, p.height / 2 + 12);
      p.dispose();
      if (yes) return i;
    }
    return -1;
  }

  void select(int i) {
    setState(() => active = i);
    if (i < 0) {
      focus.unfocus();
      return;
    }
    input.value = TextEditingValue(
      text: edit.labels[i].label,
      selection: TextSelection.collapsed(offset: edit.labels[i].label.length),
    );
    focus.requestFocus();
  }

  void adjust({
    String? label,
    double? x,
    double? y,
    double? size,
    double? rotation,
    Color? color,
    String? font,
    bool? bold,
    bool? italic,
    bool? stroke,
    bool? shadow,
    bool record = true,
  }) {
    if (active < 0) return;
    final a = edit.labels[active];
    final labels = [...edit.labels];
    labels[active] = (
      label: label ?? a.label,
      x: x ?? a.x,
      y: y ?? a.y,
      size: size ?? a.size,
      rotation: rotation ?? a.rotation,
      color: color ?? a.color,
      font: font ?? a.font,
      bold: bold ?? a.bold,
      italic: italic ?? a.italic,
      stroke: stroke ?? a.stroke,
      shadow: shadow ?? a.shadow,
    );
    change(labels: labels, record: record);
  }

  void transform(ScaleUpdateDetails d, double side) {
    final delta = (d.localFocalPoint - origin) / side;
    if (moving >= 0) {
      final a = initial.labels[moving];
      adjust(
        x: (a.x + delta.dx).clamp(0, 1),
        y: (a.y + delta.dy).clamp(0, 1),
        size: (a.size * d.scale).clamp(14, 230),
        rotation: a.rotation + d.rotation,
        record: false,
      );
      return;
    }
    if (!gif) {
      final zoom = (initial.scale * d.scale).clamp(.08, 10.0);
      final pos =
          pose(initial).drag(
            origin * (512 / side),
            d.localFocalPoint * (512 / side),
            zoom / initial.scale,
            d.rotation,
          ) /
          512;
      change(
        x: pos.dx,
        y: pos.dy,
        angle: initial.angle + d.rotation,
        scale: zoom,
        record: false,
      );
      return;
    }
    final zoom = (initial.scale * d.scale).clamp(1.0, 4.0);
    Offset inverse(Offset p) {
      for (var t = 0; t < initial.turns; t++) {
        p = Offset(p.dy, 1 - p.dx);
      }
      return p;
    }

    final z = inverse(origin / side), q = inverse(d.localFocalPoint / side);
    final aspect =
        player?.value.aspectRatio ??
        (gif ? frames[frame].width / frames[frame].height : 1.0);
    double anchor(double v, double start, double end, double span) {
      final old = initial.scale * span, next = zoom * span;
      if (next <= 1.00001) return .5;
      return (((start + (old - 1) * v) * next / old - end) / (next - 1)).clamp(
        0,
        1,
      );
    }

    change(
      scale: zoom,
      x: anchor(initial.x, z.dx, q.dx, math.max(1, aspect)),
      y: anchor(initial.y, z.dy, q.dy, math.max(1, 1 / aspect)),
      record: false,
    );
  }

  Future<Uint8List> render() async {
    if (!gif) {
      final png = await pictureBytes(512, (c) {
        pose(edit).paint(c, photo!, sourcePhoto!, edit.strokes);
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
    final listed = <String>{};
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
              listed.add(r['id'].toString()) &&
              r['is_owned'] == true &&
              r['sticker_type']?['@type'] == 'stickerTypeRegular',
        ),
      );
      cursor = rows.last['id'].toString();
      if (data['total_count'] is int && listed.length >= data['total_count']) {
        break;
      }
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

  bool framing = false;
  Widget frameEditor(double side) {
    final r = edit.bounds;
    final color = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: (d) {
        origin = d.localFocalPoint;
        initial = edit;
        remember();
      },
      onScaleUpdate: (d) {
        change(
          bounds: stickerCrop(
            initial.bounds,
            origin * (512 / side),
            (d.localFocalPoint - origin) * (512 / side),
            d.scale,
            d.pointerCount == 1
                ? math.min(24 * 512 / side, initial.bounds.shortestSide * .45)
                : 0,
          ),
          record: false,
        );
      },
      child: CustomPaint(
        painter: _Labels35((canvas) {
          canvas.scale(side / 512);
          transparencyGrid(canvas);
          const StickerPose(
            Offset(256, 256),
            1,
            0,
            fullSticker,
          ).paint(canvas, photo!, sourcePhoto!, edit.strokes);
          canvas.drawPath(
            Path()
              ..fillType = PathFillType.evenOdd
              ..addRect(fullSticker)
              ..addRect(r),
            Paint()..color = Colors.black54,
          );
          canvas.drawRect(
            r.deflate(1),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
          for (final v in [
            r.topLeft,
            r.topRight,
            r.bottomLeft,
            r.bottomRight,
            r.centerLeft,
            r.centerRight,
            r.topCenter,
            r.bottomCenter,
          ]) {
            canvas.drawCircle(v, 8, Paint()..color = color);
          }
        }),
      ),
    );
  }

  void brushAt(Offset pos, double side, bool start) {
    final transform = pose(edit);
    final point = transform.original(pos * (512 / side));
    if (start) {
      change(
        strokes: [
          ...edit.strokes,
          (
            points: [point],
            width: brush / transform.factor,
            restore: tool == 2,
          ),
        ],
      );
    } else if (edit.strokes.isNotEmpty) {
      final last = edit.strokes.last;
      if ((point - last.points.last).distance < .5) return;
      setState(() => last.points.add(point));
    }
  }

  Widget stickerView(double side) => CustomPaint(
    painter: _Labels35((canvas) {
      canvas.scale(side / 512);
      transparencyGrid(canvas);
      pose(edit).paint(canvas, photo!, sourcePhoto!, edit.strokes);
      drawLabels(canvas);
    }),
  );
  Widget preview() => LayoutBuilder(
    builder: (c, b) {
      final side = b.maxWidth;
      if (framing) return frameEditor(side);
      if (!gif && tool != 0) {
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (d) => brushAt(d.localPosition, side, true),
          onPointerMove: (d) => brushAt(d.localPosition, side, false),
          child: ClipRect(child: stickerView(side)),
        );
      }
      final media = player != null
          ? SizedBox.fromSize(
              size: player!.value.size,
              child: VideoPlayer(player!),
            )
          : RawImage(
              image: gif ? frames[frame] : photo,
              filterQuality: FilterQuality.high,
            );
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => select(hit(d.localPosition, side)),
        onScaleStart: (d) {
          focus.unfocus();
          initial = edit;
          remember();
          origin = d.localFocalPoint;
          moving = hit(origin, side);
          setState(() => active = moving);
        },
        onScaleUpdate: (d) => transform(d, side),
        child: !gif
            ? ClipRect(child: stickerView(side))
            : ClipRect(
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

                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(c).colorScheme.primary,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      );
    },
  );
  Widget properties(Layer35 a) => Column(
    children: [
      Wrap(
        children: [
          for (final pair in [
            ('Modern', 'Roboto'),
            ('Elegant', Platform.isIOS ? 'Georgia' : 'serif'),
            ('Handschrift', Platform.isIOS ? 'Noteworthy' : 'cursive'),
            ('Verspielt', Platform.isIOS ? 'Chalkboard SE' : 'casual'),
          ])
            ChoiceChip(
              label: Text(pair.$1),
              selected: a.font == pair.$2,
              onSelected: (_) => adjust(font: pair.$2),
            ),
          FilterChip(
            label: const Text('Fett'),
            selected: a.bold,
            onSelected: (v) => adjust(bold: v),
          ),
          FilterChip(
            label: const Text('Kursiv'),
            selected: a.italic,
            onSelected: (v) => adjust(italic: v),
          ),
          FilterChip(
            label: const Text('Textkontur'),
            selected: a.stroke,
            onSelected: (v) => adjust(stroke: v),
          ),
          FilterChip(
            label: const Text('Schatten'),
            selected: a.shadow,
            onSelected: (v) => adjust(shadow: v),
          ),
          IconButton(
            tooltip: 'Text löschen',
            onPressed: () {
              final labels = [...edit.labels]..removeAt(active);
              select(-1);
              change(labels: labels);
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      palette37('Schriftfarbe', a.color, (color) => adjust(color: color)),
    ],
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const BackButton(),
      title: Text(gif ? 'GIF erstellen' : 'Sticker erstellen'),
      actions: [
        if (!gif)
          IconButton(
            tooltip: 'Originalzustand wiederherstellen',
            icon: const Icon(Icons.restore),
            onPressed: !ready || working || history.isEmpty
                ? null
                : () => effect(() {
                    select(-1);
                    framing = false;
                    tool = 0;
                    change(
                      scale: 1,
                      x: .5,
                      y: .5,
                      cut: false,
                      outline: false,
                      turns: 0,
                      angle: 0,
                      bounds: fullSticker,
                      strokes: [],
                      labels: [],
                    );
                  }),
          ),
        IconButton(
          tooltip: 'Rückgängig',
          icon: const Icon(Icons.undo),
          onPressed: working || history.isEmpty
              ? null
              : () {
                  void undo() {
                    setState(() {
                      focus.unfocus();
                      if (!gif) redo.add(edit);
                      edit = history.removeLast();
                      active = -1;
                    });
                  }

                  if (gif) {
                    undo();
                  } else {
                    effect(undo);
                  }
                },
        ),
        if (!gif)
          IconButton(
            tooltip: 'Wiederholen',
            icon: const Icon(Icons.redo),
            onPressed: working || redo.isEmpty
                ? null
                : () => effect(() {
                    select(-1);
                    history.add(edit);
                    edit = redo.removeLast();
                  }),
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
                flex: gif ? 5 : 8,
                child: IgnorePointer(
                  ignoring: working,
                  child: AspectRatio(aspectRatio: 1, child: preview()),
                ),
              ),
              SizedBox(
                height: active >= 0 && focus.hasFocus ? 42 : 1,
                child: Opacity(
                  opacity: focus.hasFocus ? 1 : 0,
                  child: TextField(
                    controller: input,
                    focusNode: focus,
                    onChanged: (v) => adjust(label: v),
                    onEditingComplete: () {
                      focus.unfocus();
                      setState(() {});
                    },
                    decoration: const InputDecoration(hintText: 'Text / Emoji'),
                  ),
                ),
              ),
              if (working) const Text('Verarbeitung …'),
              Expanded(
                flex: gif ? 6 : 5,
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
                      if (!gif && !framing) ...[
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 5,
                          runSpacing: 5,
                          children: [
                            for (final entry in [
                              'Bewegen',
                              'Radieren',
                              'Zurückmalen',
                            ].indexed)
                              SizedBox(
                                width: 96,
                                height: 44,
                                child: Glass(
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                    ),
                                    onPressed: () {
                                      select(-1);
                                      setState(() => tool = entry.$1);
                                    },
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${tool == entry.$1 ? "✓ " : ""}${entry.$2}',
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (tool != 0)
                          Slider(
                            min: 5,
                            max: 120,
                            value: brush,
                            label: 'Pinsel',
                            onChanged: (v) => setState(() => brush = v),
                          ),
                      ],
                      if (framing)
                        const Text(
                          'Rahmen ziehen oder an den Kanten und Ecken anpassen.',
                        )
                      else
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            if (!gif) ...[
                              Glass(
                                IconButton(
                                  tooltip: 'Zuschneiden',
                                  icon: const Icon(Icons.crop),
                                  onPressed: () {
                                    select(-1);
                                    setState(() {
                                      framing = true;
                                      tool = 0;
                                    });
                                  },
                                ),
                              ),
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
                                onPressed: () {
                                  tool = 0;
                                  change(
                                    labels: [
                                      ...edit.labels,
                                      (
                                        label: '',
                                        x: .5,
                                        y: .5,
                                        size: 56.0,
                                        rotation: 0.0,
                                        color: Colors.white,
                                        font: 'Roboto',
                                        bold: true,
                                        italic: false,
                                        stroke: false,
                                        shadow: true,
                                      ),
                                    ],
                                  );
                                  select(edit.labels.length - 1);
                                },
                                icon: const Icon(Icons.add),
                                label: const Text('Text / Emoji'),
                              ),
                            ),
                          ],
                        ),
                      if (active >= 0) properties(edit.labels[active]),
                    ],
                  ),
                ),
              ),
              Glass(
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: working
                        ? null
                        : framing
                        ? () => setState(() => framing = false)
                        : finish,
                    child: Text(framing ? 'Ausschnitt übernehmen' : 'Fertig'),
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
