import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'finish.dart';

class ProfileCrest extends StatelessWidget {
  final Widget cover, portrait;
  final bool banner;
  const ProfileCrest(
    this.cover,
    this.portrait, {
    this.banner = false,
    super.key,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, b) {
      final scheme = Theme.of(c).colorScheme;
      final seam = b.maxWidth / 3;
      return Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          if (!banner) SizedBox(height: 100, child: cover) else cover,
          Positioned(
            top: (banner ? math.max(0.0, seam - 45) : 6.0) - 62,
            left: -8,
            right: -8,
            height: 259,
            child: IgnorePointer(
              child: CustomPaint(
                painter: ProfileFilaments(
                  scheme.primary,
                  scheme.outline,
                  Finish.matte(c),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: banner ? math.max(0, seam - 45) : 6),
            child: portrait,
          ),
        ],
      );
    },
  );
}

// Highlights are sampled on the same curves as the metal, never animated.
class ProfileFilaments extends CustomPainter {
  final Color accent, metal;
  final bool matte;
  const ProfileFilaments(this.accent, this.metal, this.matte);
  @override
  void paint(Canvas canvas, Size size) {
    // 359 x 780 reference coordinates; the portrait starts at y=62.
    canvas.save();
    canvas.scale(size.width / 359, 1);
    const area = Rect.fromLTWH(0, 0, 359, 259);
    final dark = accent.computeLuminance() > .28;
    final alloy = Color.lerp(accent, Colors.black, dark ? .62 : .22)!;
    final white = Color.lerp(accent, Colors.white, .87)!;
    void ribbon(Path path, Color tint, double position, double power) {
      final line = path.computeMetrics().first;
      final point = line.getTangentForOffset(line.length * position)!.position;

      for (final (thickness, alpha) in [
        (15.0, .065),
        (5.0, .21),
        (1.35, .98),
        (.52, 1.0),
      ]) {
        final brush = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness;
        if (thickness > 2) {
          brush.maskFilter = MaskFilter.blur(BlurStyle.normal, thickness * .46);
        }
        brush.shader = LinearGradient(
          colors: [tint, white, tint, alloy, tint, white, tint]
              .map(
                (v) => v.withValues(alpha: alpha * power * (matte ? .43 : 1)),
              )
              .toList(),
        ).createShader(area);
        canvas.drawPath(path, brush);
      }
      canvas.save();
      canvas.translate(point.dx, point.dy);
      if (!matte && power > .8) {
        final halo = Rect.fromCircle(center: Offset.zero, radius: 10);
        canvas.drawOval(
          halo,
          Paint()
            ..shader = RadialGradient(
              colors: [
                white,
                tint.withValues(alpha: .55),
                tint.withValues(alpha: 0),
              ],
              stops: const [0, .16, 1],
            ).createShader(halo),
        );
      }
      canvas.rotate(-line.getTangentForOffset(line.length * position)!.angle);
      canvas.scale(1, .078);
      final rect = Rect.fromCircle(center: Offset.zero, radius: 31 * power);
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              white,
              tint.withValues(alpha: matte ? .27 : .84),
              tint.withValues(alpha: 0),
            ],
            stops: const [0, .17, 1],
          ).createShader(rect),
      );
      canvas.restore();
    }

    // Upper glint, twin strands meeting the portrait and the return
    // curves below the status. Keep their anchor points independent of hue.
    for (final d in [-4.0, 0.0, 2.0]) {
      ribbon(
        Path()
          ..moveTo(0, 143 + d)
          ..cubicTo(47, 108 + d, 65, 56 + d, 162, 36 + d)
          ..quadraticBezierTo(190, 29 + d, 221, 31 + d),
        metal,
        .5,
        d == 0 ? 1 : .27,
      );
    }
    for (final d in [-10.0, -5.0, -2.0, 0.0, 3.0, 6.0, 11.0]) {
      ribbon(
        Path()
          ..moveTo(0, 167 + d)
          ..cubicTo(39, 146 + d * .4, 66, 182 + d * .9, 139, 177 + d * .25)
          ..quadraticBezierTo(181, 170, 213, 176)
          ..cubicTo(282, 187 + d * .4, 310, 106 + d, 359, 143 + d),
        d < 0 ? metal : accent,
        d < 0 ? .86 : .082,
        d == 0
            ? 1
            : d.abs() == 3
            ? .7
            : .25,
      );
    }
    canvas.saveLayer(const Rect.fromLTWH(-5, 145, 370, 125), Paint());
    for (final d in [-13.0, -6.0, -2.0, 0.0, 4.0, 11.0]) {
      ribbon(
        Path()
          ..moveTo(0, 192 + d)
          ..cubicTo(14, 242 + d, 85, 251 + d * .4, 164, 252 + d * .14)
          ..cubicTo(264, 254 + d * .1, 327, 246 + d, 359, 171 + d),
        accent,
        d < 0 ? .93 : .17,
        d == 0 ? 1 : .25,
      );
      ribbon(
        Path()
          ..moveTo(0, 239 + d)
          ..cubicTo(35, 222 - d, 74, 249 + d, 128, 250)
          ..cubicTo(244, 254, 309, 207 + d, 359, 210 - d),
        d == 0 ? accent : metal,
        .12,
        d == 0 ? .93 : .13,
      );
    }
    canvas.drawRect(
      area,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          colors: [
            Colors.white,
            Colors.white,
            Colors.white12,
            Colors.white12,
            Colors.white,
            Colors.white,
          ],
          stops: [0, .16, .29, .71, .88, 1],
        ).createShader(area),
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(ProfileFilaments old) =>
      old.accent != accent || old.metal != metal || old.matte != matte;
}
