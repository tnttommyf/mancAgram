import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'finish.dart';

// One continuous seam, in the profile's own color space. Nothing ticks.
class ProfileCrest extends StatelessWidget {
  final Widget cover, portrait;
  const ProfileCrest(this.cover, this.portrait, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, b) {
      final scheme = Theme.of(c).colorScheme;
      final edge = Color.alphaBlend(
        Theme.of(c).scaffoldBackgroundColor,
        scheme.surface,
      );
      final seam = b.maxWidth / 3;
      return Stack(
        alignment: Alignment.topCenter,
        children: [
          cover,
          Positioned(
            top: seam - 36,
            left: 0,
            right: 0,
            height: 84,
            child: IgnorePointer(
              child: CustomPaint(
                painter: ProfileFilaments(
                  scheme.primary,
                  scheme.outline,
                  edge,
                  Finish.matte(c),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: math.max(0, seam - 55)),
            child: portrait,
          ),
        ],
      );
    },
  );
}

class ProfileFilaments extends CustomPainter {
  final Color accent, metal, base;
  final bool matte;
  const ProfileFilaments(this.accent, this.metal, this.base, this.matte);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final white = Color.lerp(accent, Colors.white, .74)!;
    final soft = Color.lerp(metal, white, .52)!;
    Path curve(double d) => Path()
      ..moveTo(0, 39 + d)
      ..cubicTo(.17 * w, 84 - d * .36, .29 * w, 30 + d * .6, .44 * w, 40)
      ..cubicTo(.76 * w, 67 - d * .32, .75 * w, 7 + d * 1.12, w, 34 + d * .42);
    final body = Path.from(curve(0))
      ..lineTo(w, 84)
      ..lineTo(0, 84)
      ..close();
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [base, base, base.withValues(alpha: 0)],
          stops: const [0, .64, 1],
        ).createShader(Offset.zero & size),
    );
    final seam = Offset.zero & size;
    for (final (d, width, color) in [
      (-14.0, .48, metal),
      (-8.0, 1.05, soft),
      (-4.0, .5, white),
      (0.0, 1.45, accent),
      (10.0, .46, metal),
    ]) {
      final a = matte ? .58 : 1.0;
      canvas.drawPath(
        curve(d),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..shader = LinearGradient(
            colors: [
              color.withValues(alpha: .5 * a),
              color,
              white.withValues(alpha: a),
              color,
              metal,
              white.withValues(alpha: a),
              color,
            ],
          ).createShader(seam),
      );
    }
    final rng = math.Random(26);
    final line = curve(-4).computeMetrics().first;
    for (int i = 0; i < 80; i++) {
      final p = line
          .getTangentForOffset(rng.nextDouble() * line.length)!
          .position;
      canvas.drawCircle(
        p.translate(0, -rng.nextDouble() * 21),
        rng.nextDouble() * .73,
        Paint()
          ..color = white.withValues(
            alpha: rng.nextDouble() * (matte ? .36 : .78),
          ),
      );
    }
    for (final (x, y, r) in [
      (.09, 40.0, 10.0),
      (.275, 54.0, 7.0),
      (.74, 42.0, 4.0),
      (.82, 37.0, 7.0),
      (.966, 10.0, 6.0),
    ]) {
      final center = Offset(w * x, y);
      final radius = r * (matte ? .56 : 1);
      final area = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            stops: const [0, .28, 1],
            colors: [
              white,
              accent.withValues(alpha: .48),
              accent.withValues(alpha: 0),
            ],
          ).createShader(area),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      for (int j = 0; j < 4; j++) {
        canvas.drawPath(
          Path()
            ..moveTo(-.8, 0)
            ..lineTo(0, radius)
            ..lineTo(.8, 0)
            ..close(),
          Paint()..color = white,
        );
        canvas.rotate(math.pi / 2);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ProfileFilaments old) =>
      old.accent != accent ||
      old.metal != metal ||
      old.base != base ||
      old.matte != matte;
}
