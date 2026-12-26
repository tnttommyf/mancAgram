import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'dart:io';

import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import 'creative_library.dart';
import 'glass.dart';
import 'session.dart';
import 'telegram.dart';
import 'timeline.dart' show StickerTile;

typedef _Mark = ({
  String text,
  Uint8List? sticker,
  Color color,
  Offset point,
  double scale,
  double angle,
  List<Offset> line,
});
typedef _Frame = ({Rect crop, List<_Mark> marks});

class PhotoEdit39 extends StatefulWidget {
  final Session session;
  final Uint8List bytes;
  const PhotoEdit39(this.session, this.bytes, {super.key});
  @override
  State<PhotoEdit39> createState() => _PhotoEditor();
}

class _PhotoEditor extends State<PhotoEdit39> {
  final stickerPixels = <Uint8List, ui.Image>{};
  ui.Image? image;
  final undo = <_Frame>[], redo = <_Frame>[];
  late _Frame frame;
  final text = TextEditingController();
  final focus = FocusNode();
  int tool = 0, active = -1;
  double weight = 10;
  Color color = Colors.black;
  bool saving = false, failed = false;
  late Offset origin;
  late _Frame start;
  int handle = -1;
  @override
  void initState() {
    super.initState();
    decode();
  }

  Future<void> decode() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.bytes);
      try {
        final im = (await codec.getNextFrame()).image;
        if (!mounted) {
          im.dispose();
          return;
        }
        image = im;
        frame = (crop: bounds, marks: <_Mark>[]);
        setState(() {});
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Rect get bounds =>
      Rect.fromLTWH(0, 0, image!.width.toDouble(), image!.height.toDouble());
  @override
  void dispose() {
    for (final im in stickerPixels.values) {
      im.dispose();
    }
    image?.dispose();
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  void record() {
    undo.add(frame);
    redo.clear();
  }

  void restore(List<_Frame> from, List<_Frame> to) {
    focus.unfocus();
    setState(() {
      to.add(frame);
      frame = from.removeLast();
      tool = 0;
      active = -1;
    });
  }

  void add({Uint8List? sticker}) {
    record();
    final mark = (
      text: '',
      sticker: sticker,
      color: color,
      point: frame.crop.center,
      scale: frame.crop.shortestSide * (sticker == null ? .08 : .3),
      angle: 0.0,
      line: const <Offset>[],
    );
    setState(() {
      active = frame.marks.length;
      frame = (crop: frame.crop, marks: [...frame.marks, mark]);
      tool = sticker == null ? 2 : 3;
    });
    if (sticker == null) {
      text.clear();
      focus.requestFocus();
    }
  }

  void replace(_Mark mark) {
    setState(
      () =>
          frame = (crop: frame.crop, marks: [...frame.marks]..[active] = mark),
    );
  }

  void label(String t) {
    if (active < 0 || tool != 2) return;
    final m = frame.marks[active];
    replace((
      text: t,
      sticker: null,
      point: m.point,
      scale: m.scale,
      angle: m.angle,
      color: color,
      line: m.line,
    ));
  }

  Future<void> save() async {
    if (saving || image == null) return;
    setState(() => saving = true);
    try {
      final pic = ui.PictureRecorder();
      final c = Canvas(pic);
      final area = frame.crop;
      _PhotoCanvas(
        image!,
        frame,
        area,
        1,
        false,
        stickerPixels,
      ).paint(c, area.size);
      final picture = pic.endRecording();
      try {
        final im = await picture.toImage(
          area.width.floor(),
          area.height.floor(),
        );
        try {
          final bytes = await im.toByteData(format: ui.ImageByteFormat.png);
          if (mounted) Navigator.pop(context, bytes!.buffer.asUint8List());
        } finally {
          im.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bild konnte nicht gerendert werden.')),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void begin(ScaleStartDetails d, double ratio, Rect view) {
    origin = d.localFocalPoint / ratio + view.topLeft;
    start = frame;
    if (tool == 4) {
      final rect = frame.crop;
      handle = [
        rect.topLeft,
        rect.topRight,
        rect.bottomRight,
        rect.bottomLeft,
      ].indexWhere((p) => (p - origin).distance * ratio < 34);
    } else if (tool == 1) {
      active = frame.marks.length;
      frame = (
        crop: frame.crop,
        marks: [
          ...frame.marks,
          (
            text: '',
            sticker: null,
            color: color,
            point: origin,
            scale: weight / ratio,
            angle: 0.0,
            line: [origin],
          ),
        ],
      );
    } else {
      final i = frame.marks.lastIndexWhere(
        (m) =>
            m.line.isEmpty &&
            (origin - m.point).distance < math.max(m.scale * .7, 32 / ratio),
      );
      if (i >= 0 && i != active) {
        active = i;
        final m = frame.marks[i];
        tool = m.sticker == null ? 2 : 3;
        text.text = m.text;
        color = m.color;
      }
    }
    undo.add(start);
    redo.clear();
    setState(() {});
  }

  void drag(ScaleUpdateDetails d, double ratio, Rect view) {
    final point = d.localFocalPoint / ratio + view.topLeft;
    if (tool == 4) {
      final r = start.crop;
      final delta = point - origin;
      final w = bounds.width, h = bounds.height;
      Rect area;
      if (handle >= 0 && d.pointerCount == 1) {
        final l = handle == 0 || handle == 3, t = handle < 2;
        area = Rect.fromLTRB(
          l ? (r.left + delta.dx).clamp(0, r.right - 1) : r.left,
          t ? (r.top + delta.dy).clamp(0, r.bottom - 1) : r.top,
          l ? r.right : (r.right + delta.dx).clamp(r.left + 1, w),
          t ? r.bottom : (r.bottom + delta.dy).clamp(r.top + 1, h),
        );
      } else {
        final k = (1 / d.scale).clamp(
          math.max(1 / r.width, 1 / r.height),
          math.min(w / r.width, h / r.height),
        );
        final center = origin + (r.center - origin) * k.toDouble() + delta;
        final width = (r.width * k).clamp(1.0, w),
            height = (r.height * k).clamp(1.0, h);
        area = Rect.fromLTWH(
          (center.dx - width / 2).clamp(0, w - width),
          (center.dy - height / 2).clamp(0, h - height),
          width,
          height,
        );
      }
      setState(() => frame = (crop: area, marks: frame.marks));
    } else if (active >= 0) {
      final m = tool == 1 ? frame.marks[active] : start.marks[active];
      replace((
        text: m.text,
        sticker: m.sticker,
        color: m.color,
        point: m.point + (point - origin),
        scale: tool == 1
            ? m.scale
            : (m.scale * d.scale).clamp(1.0, bounds.longestSide * 4),
        angle: m.angle + d.rotation,
        line: tool == 1 ? [...m.line, point] : m.line,
      ));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Bearbeiten'),
      actions: [
        IconButton(
          onPressed: undo.isEmpty || saving ? null : () => restore(undo, redo),
          icon: const Icon(Icons.undo),
        ),
        IconButton(
          onPressed: redo.isEmpty || saving ? null : () => restore(redo, undo),
          icon: const Icon(Icons.redo),
        ),
        IconButton(
          onPressed: saving || image == null ? null : save,
          icon: const Icon(Icons.check),
        ),
      ],
    ),
    body: image == null
        ? Center(
            child: failed
                ? const Text('Foto nicht verfügbar')
                : const CircularProgressIndicator(),
          )
        : SafeArea(
            child: AbsorbPointer(
              absorbing: saving,
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (c, b) {
                        final view = tool == 4 ? bounds : frame.crop;
                        final scale = math.min(
                          b.maxWidth / view.width,
                          b.maxHeight / view.height,
                        );
                        return Center(
                          child: SizedBox(
                            width: view.width * scale,
                            height: view.height * scale,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onScaleStart: (d) => begin(d, scale, view),
                              onScaleUpdate: (d) => drag(d, scale, view),
                              child: CustomPaint(
                                painter: _PhotoCanvas(
                                  image!,
                                  frame,
                                  view,
                                  scale,
                                  tool == 4,
                                  stickerPixels,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (tool == 2)
                    TextField(
                      controller: text,
                      focusNode: focus,
                      onChanged: label,
                      decoration: const InputDecoration(hintText: 'Text'),
                    ),
                  if (tool == 1 || tool == 2)
                    Row(
                      children: [
                        for (final col in [
                          Colors.black,
                          Colors.white,
                          Colors.red,
                          Colors.green,
                          Colors.blue,
                          Colors.amber,
                        ])
                          Expanded(
                            child: IconButton(
                              onPressed: () {
                                setState(() => color = col);
                                if (tool == 2) {
                                  record();
                                  label(text.text);
                                }
                              },
                              icon: Icon(
                                col == color
                                    ? Icons.check_circle
                                    : Icons.circle,
                                color: col,
                              ),
                            ),
                          ),
                      ],
                    ),
                  if (tool == 1)
                    Slider(
                      value: weight,
                      min: 1,
                      max: 70,
                      onChanged: (v) => setState(() => weight = v),
                    ),
                  Glass(
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (final pair in [
                          (1, Icons.brush, 'Stift'),
                          (2, Icons.text_fields, 'Text'),
                          (3, Icons.emoji_emotions_outlined, 'Sticker'),
                          (4, Icons.crop, 'Zuschneiden'),
                        ])
                          IconButton(
                            tooltip: pair.$3,
                            icon: Icon(
                              pair.$2,
                              color: tool == pair.$1
                                  ? Theme.of(context).colorScheme.primary
                                  : null,
                            ),
                            onPressed: () async {
                              focus.unfocus();
                              if (pair.$1 == 2) {
                                add();
                                return;
                              }
                              if (pair.$1 == 3) {
                                final v = await Navigator.push<Uint8List>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        _PhotoStickers(widget.session),
                                  ),
                                );
                                if (v != null && mounted) {
                                  final codec = await ui.instantiateImageCodec(
                                    v,
                                  );
                                  final im = (await codec.getNextFrame()).image;
                                  codec.dispose();
                                  if (!mounted) {
                                    im.dispose();
                                    return;
                                  }
                                  stickerPixels[v] = im;
                                  add(sticker: v);
                                }
                                return;
                              }
                              setState(() {
                                active = -1;
                                tool = tool == pair.$1 ? 0 : pair.$1;
                              });
                            },
                          ),
                        if (active >= 0 && tool != 1)
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () {
                              record();
                              setState(() {
                                frame = (
                                  crop: frame.crop,
                                  marks: [...frame.marks]..removeAt(active),
                                );
                                active = -1;
                                tool = 0;
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
  );
}

void _paintMark(Canvas c, _Mark m) {
  if (m.line.isNotEmpty) {
    final paint = Paint()
      ..color = m.color
      ..strokeWidth = m.scale
      ..strokeCap = StrokeCap.round;
    c.drawCircle(m.line.first, m.scale / 2, paint);
    for (int i = 1; i < m.line.length; i++) {
      c.drawLine(m.line[i - 1], m.line[i], paint);
    }
    return;
  }
  c.save();
  c.translate(m.point.dx, m.point.dy);
  c.rotate(m.angle);
  final tp = TextPainter(
    text: TextSpan(
      text: m.text,
      style: TextStyle(color: m.color, fontSize: m.scale),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
  tp.dispose();
  c.restore();
}

class _PhotoCanvas extends CustomPainter {
  final ui.Image image;
  final _Frame frame;
  final Rect view;
  final double scale;
  final bool crop;
  final Map<Uint8List, ui.Image> stickerPixels;
  _PhotoCanvas(
    this.image,
    this.frame,
    this.view,
    this.scale,
    this.crop,
    this.stickerPixels,
  );
  @override
  void paint(Canvas c, Size size) {
    c.clipRect(Offset.zero & size);
    c.scale(scale);
    c.translate(-view.left, -view.top);
    c.drawImage(
      image,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.medium,
    );
    for (final m in frame.marks) {
      if (m.sticker == null) {
        _paintMark(c, m);
      } else {
        final im = stickerPixels[m.sticker];
        if (im != null) {
          c.save();
          c.translate(m.point.dx, m.point.dy);
          c.rotate(m.angle);
          c.drawImageRect(
            im,
            Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
            Rect.fromCenter(
              center: Offset.zero,
              width: m.scale,
              height: m.scale,
            ),
            Paint()..filterQuality = FilterQuality.high,
          );
          c.restore();
        }
      }
    }
    if (crop) {
      final r = frame.crop;
      c.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(view),
          Path()..addRect(r),
        ),
        Paint()..color = Colors.black54,
      );
      c.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale
          ..color = Colors.white,
      );
      for (final p in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
        c.drawCircle(p, 9 / scale, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_PhotoCanvas old) =>
      frame != old.frame || crop != old.crop || scale != old.scale;
}

class _PhotoStickers extends StatefulWidget {
  final Session s;
  const _PhotoStickers(this.s);
  @override
  State<_PhotoStickers> createState() => _PhotoStickerState();
}

class _PhotoStickerState extends State<_PhotoStickers> {
  late final s = widget.s;
  late final data = load();
  Future<List<Json>> load() async {
    final favorites = await s.api.call('getFavoriteStickers');
    final recent = await s.api.call('getRecentStickers', {
      'is_attached': false,
    });
    final sets = await s.api.call('getInstalledStickerSets', {
      'sticker_type': {'@type': 'stickerTypeRegular'},
    });
    final local = <Json>[];
    for (final e in storedMedia(s, savedKey(false)).entries) {
      final item = await resolveMedia(s, e.key, e.value, false);
      if (item != null) local.add(item);
    }
    return [
      {
        'title': 'Lieblingssticker',
        'stickers': [...local, ...favorites['stickers'], ...recent['stickers']],
      },
      ...(sets['sets'] as List).cast<Json>(),
    ];
  }

  bool selecting = false;
  Future<void> choose(Json item) async {
    if (selecting) return;
    selecting = true;
    try {
      final format = item['format']['@type'];
      final file = format == 'stickerFormatWebm'
          ? (item['thumbnail']?['file'])
          : item['sticker'];
      if (file is! Json) throw StateError('Sticker');
      final bytes = await File(await s.download(file)).readAsBytes();
      if (!mounted) return;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const dest = Rect.fromLTWH(0, 0, 512, 512);
      if (format == 'stickerFormatTgs') {
        final drawable = LottieDrawable(
          await LottieComposition.fromBytes(
            Uint8List.fromList(gzip.decode(bytes)),
          ),
        );
        drawable.setProgress(.3);
        drawable.draw(canvas, dest, fit: BoxFit.contain);
      } else {
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          final image = (await codec.getNextFrame()).image;
          try {
            paintImage(
              canvas: canvas,
              rect: dest,
              image: image,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            );
          } finally {
            image.dispose();
          }
        } finally {
          codec.dispose();
        }
      }
      final picture = recorder.endRecording();
      try {
        final im = await picture.toImage(512, 512);
        try {
          final png = await im.toByteData(format: ui.ImageByteFormat.png);
          if (mounted && png != null) {
            Navigator.pop(context, png.buffer.asUint8List());
          }
        } finally {
          im.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sticker ist für dieses Foto nicht verfügbar.'),
          ),
        );
      }
    } finally {
      selecting = false;
    }
  }

  int index = 0;
  Future<Json>? pack;
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Sticker')),
    body: FutureBuilder<List<Json>>(
      future: data,
      builder: (c, snap) {
        if (!snap.hasData) {
          return Center(
            child: snap.hasError
                ? const Text('Sticker nicht verfügbar')
                : const CircularProgressIndicator(),
          );
        }
        final list = snap.requireData;
        return Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final (i, row) in list.indexed)
                    ChoiceChip(
                      label: Text(row['title']),
                      selected: i == index,
                      onSelected: (_) => setState(() {
                        index = i;
                        pack = i == 0
                            ? null
                            : s.api.call('getStickerSet', {
                                'set_id': row['id'],
                              });
                      }),
                    ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<Json>(
                future: pack,
                builder: (c, result) {
                  if (index != 0 &&
                      result.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (result.hasError) {
                    return const Center(
                      child: Text('Stickerpaket nicht verfügbar'),
                    );
                  }
                  final items =
                      (index == 0 ? list.first : result.requireData)['stickers']
                          as List;
                  return GridView.builder(
                    itemCount: items.length,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 100,
                        ),
                    itemBuilder: (c, i) {
                      return GestureDetector(
                        onTap: () => choose(items[i]),
                        child: StickerTile(s, items[i]),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}
