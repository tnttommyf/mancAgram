import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'appearance.dart';

class CropHint extends StatelessWidget {
  const CropHint({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(
      tr(
        context,
        'Bildausschnitt durch Verschieben und Zoomen individuell anpassen.',
        'Adjust the crop by dragging and zooming.',
      ),
      style: const TextStyle(fontWeight: FontWeight.bold),
      textAlign: TextAlign.center,
    ),
  );
}

class PortraitCrop extends StatefulWidget {
  final ui.Image image;
  final bool public;
  const PortraitCrop(this.image, this.public, {super.key});
  @override
  State<PortraitCrop> createState() => _PortraitCropState();
}

class _PortraitCropState extends State<PortraitCrop> {
  late final double w = widget.image.width.toDouble(),
      h = widget.image.height.toDouble();
  late Rect area = Rect.fromCenter(
    center: Offset(w / 2, h / 2),
    width: w < h ? w : h,
    height: w < h ? w : h,
  );
  late Rect initial;
  late Offset anchor;
  bool busy = false;
  Future<void> save() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final recorder = ui.PictureRecorder();
      _Picture(
        widget.image,
        area,
      ).paint(Canvas(recorder), const Size.square(1080));
      final picture = recorder.endRecording();
      final frame = await picture.toImage(1080, 1080);
      picture.dispose();
      final data = await frame.toByteData(format: ui.ImageByteFormat.png);
      frame.dispose();
      if (mounted) Navigator.pop(context, data!.buffer.asUint8List());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      leading: const CloseButton(),
      title: Text(
        widget.public
            ? tr(c, 'Öffentliches Bild', 'Public photo')
            : tr(c, 'Hauptbild', 'Main photo'),
      ),
    ),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (_, box) {
                      final side = box.maxWidth;
                      return GestureDetector(
                        onScaleStart: (d) {
                          initial = area;
                          anchor =
                              initial.topLeft +
                              d.localFocalPoint * (initial.width / side);
                        },
                        onScaleUpdate: (d) {
                          if (busy) return;
                          final size = (initial.width / d.scale).clamp(
                            (w < h ? w : h) / 8,
                            w < h ? w : h,
                          );
                          final start =
                              anchor - d.localFocalPoint * (size / side);
                          setState(
                            () => area = Rect.fromLTWH(
                              start.dx.clamp(0, w - size),
                              start.dy.clamp(0, h - size),
                              size,
                              size,
                            ),
                          );
                        },
                        child: ClipOval(
                          child: CustomPaint(
                            painter: _Picture(widget.image, area),
                            size: Size.square(side),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const CropHint(),
            FilledButton.icon(
              onPressed: busy ? null : save,
              icon: const Icon(Icons.check),
              label: Text(tr(c, 'Speichern', 'Save')),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Picture extends CustomPainter {
  final ui.Image image;
  final Rect rect;
  _Picture(this.image, this.rect);
  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    rect,
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.high,
  );
  @override
  bool shouldRepaint(_Picture old) => old.rect != rect || old.image != image;
}

Future<Uint8List?> cropPortrait(
  BuildContext c,
  Uint8List data,
  bool public,
) async {
  final codec = await ui.instantiateImageCodec(data);
  try {
    final frame = await codec.getNextFrame();
    if (!c.mounted) {
      frame.image.dispose();
      return null;
    }
    final route = MaterialPageRoute<Uint8List>(
      builder: (_) => PortraitCrop(frame.image, public),
    );
    final result = await Navigator.push(c, route);
    await route.completed;
    frame.image.dispose();
    return result;
  } finally {
    codec.dispose();
  }
}
