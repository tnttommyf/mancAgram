import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

export 'builtin_contours.dart' show builtinContours;
import 'builtin_contours.dart';
import 'finish.dart';

// Only geometry from the validated SVG subset is transported by the catalog.
class MessageContour extends CustomClipper<Path> {
  final String data;
  const MessageContour(this.data);
  static bool valid(Object? d) =>
      d is String &&
      d.length <= 4096 &&
      RegExp(
        r'^M (?:[0-9]{1,3} ){2}(?:(?:L (?:[0-9]{1,3} ){2}|Q (?:[0-9]{1,3} ){4}|C (?:[0-9]{1,3} ){6}))+Z$',
      ).hasMatch(d);

  @override
  Path getClip(Size size) {
    if (builtinContours.containsKey(data)) return builtinPath(data, size);
    // Preserve corner proportions. Only the central spans grow with text.
    final scale = math.min(.58, size.shortestSide / 100);
    final tokens = data.split(' ');
    int i = 0;
    double point(double length) {
      final n = int.parse(tokens[i++]).clamp(0, 100);
      if (n <= 20) return n * scale;
      if (n >= 80) return length - (100 - n) * scale;
      return 20 * scale + (n - 20) * (length - 40 * scale) / 60;
    }

    double x() => point(size.width);
    double y() => point(size.height);
    final path = Path();
    while (i < tokens.length) {
      switch (tokens[i++]) {
        case 'M':
          path.moveTo(x(), y());
        case 'L':
          path.lineTo(x(), y());
        case 'Q':
          path.quadraticBezierTo(x(), y(), x(), y());
        case 'C':
          path.cubicTo(x(), y(), x(), y(), x(), y());
        case 'Z':
          path.close();
      }
    }
    return path;
  }

  @override
  bool shouldReclip(MessageContour old) => old.data != data;
}

class ContourFinish extends CustomPainter {
  final MessageContour clip;
  final SurfaceValues v;
  const ContourFinish(this.clip, this.v);
  @override
  void paint(Canvas canvas, Size size) {
    final path = clip.getClip(size);
    final rect = Offset.zero & size;
    if (v.gloss > 0 || v.frost > 0) {
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: .42 * v.gloss),
              Colors.white.withValues(alpha: .12 * v.frost),
              Colors.transparent,
              Colors.black.withValues(alpha: .19 * v.gloss),
            ],
          ).createShader(rect),
      );
    }
    if (v.trim.enabled) {
      final color = v.trim.color!;
      final light = v.trim.light;
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = v.trim.width * 2
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              color,
              Color.lerp(color, Colors.white, .72 * light)!,
              color,
              Color.lerp(color, Colors.black, .4 * light)!,
              color,
            ],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(ContourFinish old) =>
      clip.shouldReclip(old.clip) || old.v != v;
}

class ContourIcon extends StatelessWidget {
  final String path;
  const ContourIcon(this.path, {super.key});
  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: MessageContour(path),
    child: ColoredBox(
      color: Theme.of(context).colorScheme.primary,
      child: const SizedBox(width: 50, height: 38),
    ),
  );
}
