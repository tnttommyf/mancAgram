import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

typedef BrushStroke = ({List<Offset> points, double width, bool restore});
const fullSticker = Rect.fromLTWH(0, 0, 512, 512);

Offset turnSticker(Offset point, double angle) {
  final c = math.cos(angle), s = math.sin(angle);
  return Offset(point.dx * c - point.dy * s, point.dx * s + point.dy * c);
}

// Brush coordinates stay in the original image, even after later crops.
class StickerPose {
  final Offset center;
  final double scale, angle;
  final Rect crop;
  const StickerPose(this.center, this.scale, this.angle, this.crop);
  double get factor => scale * 512 / crop.longestSide;
  Offset original(Offset point) =>
      crop.center + turnSticker(point - center, -angle) / factor;
  Offset drag(Offset origin, Offset target, double zoom, double rotation) =>
      target - turnSticker(origin - center, rotation) * zoom;

  void paint(
    Canvas canvas,
    ui.Image subject,
    ui.Image source,
    List<BrushStroke> edits,
  ) {
    canvas.save();
    canvas.clipRect(fullSticker);
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(factor);
    canvas.translate(-crop.center.dx, -crop.center.dy);
    canvas.clipRect(crop);
    if (edits.isNotEmpty) canvas.saveLayer(crop, Paint());
    void draw(ui.Image img, Paint p) => canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      fullSticker,
      p..filterQuality = FilterQuality.high,
    );
    draw(subject, Paint());
    for (final edit in edits) {
      if (edit.points.isEmpty) continue;
      final path = Path();
      var prev = edit.points.first;
      path.addOval(Rect.fromCircle(center: prev, radius: edit.width / 2));
      for (final point in edit.points.skip(1)) {
        final delta = point - prev;
        if (delta.distance == 0) continue;
        final normal =
            Offset(-delta.dy, delta.dx) * (edit.width / 2 / delta.distance);
        path.addPolygon([
          prev + normal,
          prev - normal,
          point - normal,
          point + normal,
        ], true);
        path.addOval(Rect.fromCircle(center: point, radius: edit.width / 2));
        prev = point;
      }
      if (edit.restore) {
        canvas.save();
        canvas.clipPath(path);
        draw(source, Paint()..blendMode = BlendMode.src);
        canvas.restore();
      } else {
        canvas.drawPath(path, Paint()..blendMode = BlendMode.clear);
      }
    }
    if (edits.isNotEmpty) canvas.restore();
    canvas.restore();
  }
}

Rect stickerCrop(
  Rect base,
  Offset start,
  Offset delta,
  double pinch,
  double handle,
) {
  final left = (start.dx - base.left).abs() < handle,
      right = (start.dx - base.right).abs() < handle;
  final top = (start.dy - base.top).abs() < handle,
      bottom = (start.dy - base.bottom).abs() < handle;
  if (handle > 0 && (left || right || top || bottom)) {
    return Rect.fromLTRB(
      left ? (base.left + delta.dx).clamp(0, base.right - 40) : base.left,
      top ? (base.top + delta.dy).clamp(0, base.bottom - 40) : base.top,
      right && !left
          ? (base.right + delta.dx).clamp(base.left + 40, 512)
          : base.right,
      bottom && !top
          ? (base.bottom + delta.dy).clamp(base.top + 40, 512)
          : base.bottom,
    );
  }
  final w = (base.width * pinch).clamp(40.0, 512.0),
      h = (base.height * pinch).clamp(40.0, 512.0);
  return Rect.fromLTWH(
    (base.center.dx + delta.dx - w / 2).clamp(0, 512 - w),
    (base.center.dy + delta.dy - h / 2).clamp(0, 512 - h),
    w,
    h,
  );
}

void transparencyGrid(Canvas canvas) {
  canvas.drawRect(fullSticker, Paint()..color = const Color(0xff656565));
  final p = Paint()..color = const Color(0xff777777);
  for (int y = 0; y < 32; y++) {
    for (int x = y % 2; x < 32; x += 2) {
      canvas.drawRect(Rect.fromLTWH(x * 16, y * 16, 16, 16), p);
    }
  }
}
